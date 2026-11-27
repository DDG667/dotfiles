#include <algorithm>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <dlfcn.h>
#include <fstream>
#include <sstream>
#include <string>
#include <thread>

namespace {

volatile std::sig_atomic_t g_stop = 0;
volatile std::sig_atomic_t g_reload = 0;

void handle_stop(int) { g_stop = 1; }
void handle_reload(int) { g_reload = 1; }

std::string pref_file_path() {
    const char *home = std::getenv("HOME");
    return std::string(home ? home : "") + "/.config/niri/waybar/gpu-vendor";
}

bool read_string(const std::string &path, std::string &out) {
    std::ifstream f(path);
    if (!f.is_open()) return false;
    std::getline(f, out);
    while (!out.empty() && (out.back() == '\n' || out.back() == '\r' || out.back() == ' ')) out.pop_back();
    return true;
}

bool read_ll(const std::string &path, long long &out) {
    std::ifstream f(path);
    if (!f.is_open()) return false;
    f >> out;
    return !f.fail();
}

std::string read_vendor() {
    std::string v;
    if (read_string(pref_file_path(), v)) {
        for (char &c : v) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
        if (v == "amd" || v == "nvidia") return v;
    }
    return "nvidia";
}

std::string find_amd_hwmon() {
    const std::string base = "/sys/devices/pci0000:00/0000:00:08.1/0000:05:00.0/hwmon";
    if (DIR *d = opendir(base.c_str())) {
        struct dirent *ent;
        while ((ent = readdir(d)) != nullptr) {
            if (std::strncmp(ent->d_name, "hwmon", 5) == 0) {
                std::string cand = base + "/" + ent->d_name;
                closedir(d);
                return cand;
            }
        }
        closedir(d);
    }
    return "";
}

std::string json_escape(const std::string &s) {
    std::string out;
    out.reserve(s.size() + 16);
    for (char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n"; break;
            case '\t': out += "\\t"; break;
            default: out += c; break;
        }
    }
    return out;
}

const char *temp_icon(int temp) {
    if (temp >= 85) return "";
    if (temp >= 70) return "";
    if (temp >= 55) return "";
    if (temp >= 40) return "";
    return "";
}

struct NvmlUtil {
    unsigned int gpu;
    unsigned int memory;
};

struct NvmlMem {
    unsigned long long total;
    unsigned long long free;
    unsigned long long used;
};

struct NvmlApi {
    void *lib = nullptr;
    int (*init)() = nullptr;
    int (*shutdown)() = nullptr;
    int (*get_handle)(unsigned int, void **) = nullptr;
    int (*get_name)(void *, char *, unsigned int) = nullptr;
    int (*get_temp)(void *, unsigned int, unsigned int *) = nullptr;
    int (*get_util)(void *, NvmlUtil *) = nullptr;
    int (*get_clock)(void *, unsigned int, unsigned int *) = nullptr;
    int (*get_max_clock)(void *, unsigned int, unsigned int *) = nullptr;
    int (*get_power)(void *, unsigned int *) = nullptr;
    int (*get_power_limit)(void *, unsigned int *) = nullptr;
    int (*get_power_constraints)(void *, unsigned int *, unsigned int *) = nullptr;
    int (*get_mem)(void *, NvmlMem *) = nullptr;
    bool ready = false;

    bool load() {
        if (ready) return true;
        lib = dlopen("libnvidia-ml.so.1", RTLD_LAZY);
        if (!lib) return false;
        init = reinterpret_cast<int (*)()>(dlsym(lib, "nvmlInit_v2"));
        shutdown = reinterpret_cast<int (*)()>(dlsym(lib, "nvmlShutdown"));
        get_handle = reinterpret_cast<int (*)(unsigned int, void **)>(dlsym(lib, "nvmlDeviceGetHandleByIndex_v2"));
        get_name = reinterpret_cast<int (*)(void *, char *, unsigned int)>(dlsym(lib, "nvmlDeviceGetName"));
        get_temp = reinterpret_cast<int (*)(void *, unsigned int, unsigned int *)>(dlsym(lib, "nvmlDeviceGetTemperature"));
        get_util = reinterpret_cast<int (*)(void *, NvmlUtil *)>(dlsym(lib, "nvmlDeviceGetUtilizationRates"));
        get_clock = reinterpret_cast<int (*)(void *, unsigned int, unsigned int *)>(dlsym(lib, "nvmlDeviceGetClockInfo"));
        get_max_clock = reinterpret_cast<int (*)(void *, unsigned int, unsigned int *)>(dlsym(lib, "nvmlDeviceGetMaxClockInfo"));
        get_power = reinterpret_cast<int (*)(void *, unsigned int *)>(dlsym(lib, "nvmlDeviceGetPowerUsage"));
        get_power_limit = reinterpret_cast<int (*)(void *, unsigned int *)>(dlsym(lib, "nvmlDeviceGetEnforcedPowerLimit"));
        get_power_constraints = reinterpret_cast<int (*)(void *, unsigned int *, unsigned int *)>(dlsym(lib, "nvmlDeviceGetPowerManagementLimitConstraints"));
        get_mem = reinterpret_cast<int (*)(void *, NvmlMem *)>(dlsym(lib, "nvmlDeviceGetMemoryInfo"));
        if (!init || !shutdown || !get_handle || !get_temp || !get_util) {
            dlclose(lib);
            lib = nullptr;
            return false;
        }
        if (init() != 0) {
            dlclose(lib);
            lib = nullptr;
            return false;
        }
        ready = true;
        return true;
    }

    ~NvmlApi() {
        if (ready && shutdown) shutdown();
        if (lib) dlclose(lib);
    }
};

void emit_json(const std::string &text, const std::string &tooltip, int temp, int util) {
    int t_val = std::clamp(temp, 0, 999);
    int t_bucket = std::min((t_val / 5) * 5, 100);
    int u_val = std::clamp(util, 0, 100);
    int u_bucket = (u_val / 10) * 10;
    int t_pct = std::min(t_val, 100);

    std::printf(
        "{\"text\":\"%s\",\"tooltip\":\"%s\",\"class\":[\"temp-%d\",\"util-%d\"],\"percentage\":%d}\n",
        json_escape(text).c_str(),
        json_escape(tooltip).c_str(),
        t_bucket,
        u_bucket,
        t_pct
    );
}

bool emit_nvidia(NvmlApi &nvml) {
    if (!nvml.load()) return false;
    void *dev = nullptr;
    if (nvml.get_handle(0, &dev) != 0 || !dev) return false;

    char name[96] = "NVIDIA GPU";
    if (nvml.get_name) nvml.get_name(dev, name, sizeof(name));

    unsigned int temp = 0;
    if (nvml.get_temp(dev, 0, &temp) != 0) return false;

    NvmlUtil util{0, 0};
    nvml.get_util(dev, &util);

    unsigned int clk = 0, max_clk = 0, pwr_mw = 0, pwr_lim_mw = 0, min_lim_mw = 0, max_lim_mw = 0;
    bool has_clk = nvml.get_clock && nvml.get_clock(dev, 0, &clk) == 0;
    bool has_max_clk = nvml.get_max_clock && nvml.get_max_clock(dev, 0, &max_clk) == 0;
    bool has_pwr = nvml.get_power && nvml.get_power(dev, &pwr_mw) == 0;
    bool has_lim = nvml.get_power_constraints && nvml.get_power_constraints(dev, &min_lim_mw, &max_lim_mw) == 0 && max_lim_mw > 0;
    if (has_lim) {
        pwr_lim_mw = max_lim_mw;
    } else {
        has_lim = nvml.get_power_limit && nvml.get_power_limit(dev, &pwr_lim_mw) == 0;
    }

    NvmlMem mem{0, 0, 0};
    bool has_mem = nvml.get_mem && nvml.get_mem(dev, &mem) == 0 && mem.total > 0;

    const char *icon = temp_icon(static_cast<int>(temp));
    std::ostringstream tt;
    if (std::strncmp(name, "NVIDIA ", 7) == 0) {
        tt << name << "\n";
    } else {
        tt << "NVIDIA " << name << "\n";
    }
    tt << icon << " Temperature: " << temp << "°C\n"
       << "󰾆 Utilization: " << util.gpu << "%\n";
    if (has_mem) {
        char mbuf[64];
        std::snprintf(
            mbuf, sizeof(mbuf), "%.2f/%.2f GiB",
            static_cast<double>(mem.used) / (1024.0 * 1024.0 * 1024.0),
            static_cast<double>(mem.total) / (1024.0 * 1024.0 * 1024.0)
        );
        tt << " VRAM: " << mbuf << "\n";
    }
    if (has_pwr) {
        char pbuf[64];
        if (has_lim && pwr_lim_mw > 0) {
            std::snprintf(pbuf, sizeof(pbuf), "%.1f/%.0f W", pwr_mw / 1000.0, pwr_lim_mw / 1000.0);
        } else {
            std::snprintf(pbuf, sizeof(pbuf), "%.1f W", pwr_mw / 1000.0);
        }
        tt << "󱪉 Power: " << pbuf << "\n";
    }
    if (has_clk) {
        tt << " Clock: " << clk;
        if (has_max_clk && max_clk > 0) tt << "/" << max_clk;
        tt << " MHz";
    }

    std::string text = std::string(icon) + " " + std::to_string(temp) + "°C";
    emit_json(text, tt.str(), static_cast<int>(temp), static_cast<int>(util.gpu));
    return true;
}

void emit_amd(const std::string &amd_hwmon) {
    const std::string pci_dev = "/sys/devices/pci0000:00/0000:00:08.1/0000:05:00.0";
    long long t_mc = 0, busy = 0, pwr_uw = -1, freq_hz = -1;
    bool has_t = !amd_hwmon.empty() && read_ll(amd_hwmon + "/temp1_input", t_mc);
    read_ll(pci_dev + "/gpu_busy_percent", busy);
    if (!amd_hwmon.empty()) {
        read_ll(amd_hwmon + "/power1_input", pwr_uw);
        read_ll(amd_hwmon + "/freq1_input", freq_hz);
    }

    int temp = has_t ? static_cast<int>(t_mc / 1000) : 0;
    const char *icon = temp_icon(temp);
    std::ostringstream tt;
    tt << "AMD Integrated GPU\n"
       << icon << " Temperature: " << temp << "°C\n"
       << "󰾆 Utilization: " << busy << "%\n";
    if (pwr_uw >= 0) {
        char pbuf[32];
        std::snprintf(pbuf, sizeof(pbuf), "%.1f W", pwr_uw / 1e6);
        tt << "󱪉 Power: " << pbuf << "\n";
    }
    if (freq_hz >= 0) {
        tt << " Clock: " << (freq_hz / 1000000) << " MHz";
    }

    std::string text = std::string(icon) + " " + std::to_string(temp) + "°C";
    emit_json(text, tt.str(), temp, static_cast<int>(busy));
}

} // namespace

int main() {
    std::setvbuf(stdout, nullptr, _IOLBF, 0);
    std::signal(SIGTERM, handle_stop);
    std::signal(SIGINT, handle_stop);
    std::signal(SIGPIPE, handle_stop);
    std::signal(SIGUSR1, handle_reload);

    NvmlApi nvml;
    std::string amd_hwmon = find_amd_hwmon();

    while (!g_stop) {
        g_reload = 0;
        std::string vendor = read_vendor();
        if (vendor == "amd") {
            if (amd_hwmon.empty()) amd_hwmon = find_amd_hwmon();
            emit_amd(amd_hwmon);
        } else {
            if (!emit_nvidia(nvml)) {
                if (amd_hwmon.empty()) amd_hwmon = find_amd_hwmon();
                emit_amd(amd_hwmon);
            }
        }

        for (int i = 0; i < 50 && !g_stop && !g_reload; ++i) {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
        }
    }
    return 0;
}
