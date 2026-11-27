#include <algorithm>
#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <fstream>
#include <sstream>
#include <string>
#include <thread>
#include <vector>

namespace {

volatile std::sig_atomic_t g_stop = 0;

void handle_signal(int) {
    g_stop = 1;
}

bool read_string(const std::string &path, std::string &out) {
    std::ifstream f(path);
    if (!f.is_open()) return false;
    std::getline(f, out);
    while (!out.empty() && (out.back() == '\n' || out.back() == '\r')) out.pop_back();
    return true;
}

bool read_ll(const std::string &path, long long &out) {
    std::ifstream f(path);
    if (!f.is_open()) return false;
    f >> out;
    return !f.fail();
}

std::string find_k10temp_hwmon() {
    const std::string pci_hwmon = "/sys/devices/pci0000:00/0000:00:18.3/hwmon";
    if (DIR *d = opendir(pci_hwmon.c_str())) {
        struct dirent *ent;
        while ((ent = readdir(d)) != nullptr) {
            if (std::strncmp(ent->d_name, "hwmon", 5) == 0) {
                std::string cand = pci_hwmon + "/" + ent->d_name;
                std::string name;
                if (read_string(cand + "/name", name) && name == "k10temp") {
                    closedir(d);
                    return cand;
                }
            }
        }
        closedir(d);
    }

    if (DIR *d = opendir("/sys/class/hwmon")) {
        struct dirent *ent;
        while ((ent = readdir(d)) != nullptr) {
            if (std::strncmp(ent->d_name, "hwmon", 5) == 0) {
                std::string cand = std::string("/sys/class/hwmon/") + ent->d_name;
                std::string name;
                if (read_string(cand + "/name", name) && name == "k10temp") {
                    closedir(d);
                    return cand;
                }
            }
        }
        closedir(d);
    }
    return "";
}

std::string read_cpu_model() {
    std::ifstream f("/proc/cpuinfo");
    std::string line;
    while (std::getline(f, line)) {
        if (line.rfind("model name", 0) == 0) {
            auto pos = line.find(':');
            if (pos != std::string::npos) {
                std::string model = line.substr(pos + 1);
                size_t b = model.find_first_not_of(" \t");
                size_t e = model.find_last_not_of(" \t\r\n");
                if (b != std::string::npos) return model.substr(b, e - b + 1);
            }
        }
    }
    return "AMD Ryzen CPU";
}

bool read_proc_stat(unsigned long long &active, unsigned long long &total) {
    std::ifstream f("/proc/stat");
    std::string line;
    if (!std::getline(f, line)) return false;
    std::istringstream iss(line);
    std::string cpu;
    unsigned long long user = 0, nice = 0, sys = 0, idle = 0, iowait = 0, irq = 0, softirq = 0, steal = 0;
    iss >> cpu >> user >> nice >> sys >> idle >> iowait >> irq >> softirq >> steal;
    if (cpu != "cpu") return false;
    unsigned long long idle_all = idle + iowait;
    unsigned long long non_idle = user + nice + sys + irq + softirq + steal;
    active = non_idle;
    total = idle_all + non_idle;
    return true;
}

double avg_cur_freq_mhz() {
    double sum_khz = 0.0;
    int count = 0;
    if (DIR *d = opendir("/sys/devices/system/cpu")) {
        struct dirent *ent;
        while ((ent = readdir(d)) != nullptr) {
            if (std::strncmp(ent->d_name, "cpu", 3) == 0 && ent->d_name[3] >= '0' && ent->d_name[3] <= '9') {
                long long khz = 0;
                std::string p = std::string("/sys/devices/system/cpu/") + ent->d_name + "/cpufreq/scaling_cur_freq";
                if (read_ll(p, khz) && khz > 0) {
                    sum_khz += static_cast<double>(khz);
                    count++;
                }
            }
        }
        closedir(d);
    }
    return count > 0 ? (sum_khz / count / 1000.0) : 0.0;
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

const char *temp_icon(int tctl) {
    if (tctl >= 85) return "";
    if (tctl >= 70) return "";
    if (tctl >= 55) return "";
    if (tctl >= 40) return "";
    return "";
}

} // namespace

int main() {
    std::setvbuf(stdout, nullptr, _IOLBF, 0);
    std::signal(SIGTERM, handle_signal);
    std::signal(SIGINT, handle_signal);
    std::signal(SIGPIPE, handle_signal);

    const std::string hwmon = find_k10temp_hwmon();
    const std::string model = read_cpu_model();
    long long max_freq_khz = 0;
    read_ll("/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq", max_freq_khz);
    const int max_freq_mhz = max_freq_khz > 0 ? static_cast<int>(max_freq_khz / 1000) : 0;

    const std::string rapl_energy = "/sys/class/powercap/intel-rapl:0/energy_uj";
    const std::string rapl_max_path = "/sys/class/powercap/intel-rapl:0/max_energy_range_uj";
    long long rapl_max = 0;
    read_ll(rapl_max_path, rapl_max);

    unsigned long long prev_act = 0, prev_tot = 0;
    read_proc_stat(prev_act, prev_tot);

    long long prev_uj = -1;
    read_ll(rapl_energy, prev_uj);
    auto prev_time = std::chrono::steady_clock::now();

    std::this_thread::sleep_for(std::chrono::milliseconds(250));

    while (!g_stop) {
        auto now = std::chrono::steady_clock::now();
        double dt = std::chrono::duration<double>(now - prev_time).count();
        prev_time = now;

        long long cur_uj = -1;
        double power_w = -1.0;
        if (read_ll(rapl_energy, cur_uj) && prev_uj >= 0 && dt > 0.05) {
            long long diff_uj = cur_uj - prev_uj;
            if (diff_uj < 0 && rapl_max > 0) diff_uj += rapl_max;
            if (diff_uj >= 0) power_w = (static_cast<double>(diff_uj) / 1e6) / dt;
        }
        prev_uj = cur_uj;

        unsigned long long cur_act = 0, cur_tot = 0;
        double util_pct = 0.0;
        if (read_proc_stat(cur_act, cur_tot) && cur_tot > prev_tot) {
            util_pct = 100.0 * static_cast<double>(cur_act - prev_act) / static_cast<double>(cur_tot - prev_tot);
        }
        prev_act = cur_act;
        prev_tot = cur_tot;

        long long t1 = 0, t3 = 0, t4 = 0;
        bool has_t1 = !hwmon.empty() && read_ll(hwmon + "/temp1_input", t1);
        bool has_t3 = !hwmon.empty() && read_ll(hwmon + "/temp3_input", t3);
        bool has_t4 = !hwmon.empty() && read_ll(hwmon + "/temp4_input", t4);

        int tctl = has_t1 ? static_cast<int>(t1 / 1000) : 0;
        int tccd1 = has_t3 ? static_cast<int>(t3 / 1000) : 0;
        int tccd2 = has_t4 ? static_cast<int>(t4 / 1000) : 0;

        int temp_val = std::clamp(tctl, 0, 999);
        int temp_bucket = std::min((temp_val / 5) * 5, 100);
        int util_val = std::clamp(static_cast<int>(util_pct), 0, 100);
        int util_bucket = (util_val / 10) * 10;
        int temp_pct = std::min(temp_val, 100);

        double cur_mhz = avg_cur_freq_mhz();

        std::ostringstream tt;
        tt << model << "\nTemperature:\n";
        if (has_t1) tt << "\tTctl: " << tctl << "°C\n";
        if (has_t3) tt << "\tTccd1: " << tccd1 << "°C\n";
        if (has_t4) tt << "\tTccd2: " << tccd2 << "°C\n";
        if (power_w >= 0.0) {
            char pbuf[32];
            std::snprintf(pbuf, sizeof(pbuf), "%.1f W", power_w);
            tt << "Power: " << pbuf << "\n";
        }
        {
            char ubuf[64];
            std::snprintf(ubuf, sizeof(ubuf), "%.1f%%", util_pct);
            tt << "Utilization: " << ubuf << "\n";
            if (max_freq_mhz > 0) {
                std::snprintf(ubuf, sizeof(ubuf), "%.0f/%d MHz", cur_mhz, max_freq_mhz);
            } else {
                std::snprintf(ubuf, sizeof(ubuf), "%.0f MHz", cur_mhz);
            }
            tt << "Clock Speed: " << ubuf;
        }

        std::string text = std::string(temp_icon(tctl)) + " " + std::to_string(tctl) + "°C";

        std::printf(
            "{\"text\":\"%s\",\"tooltip\":\"%s\",\"class\":[\"temp-%d\",\"util-%d\"],\"percentage\":%d}\n",
            json_escape(text).c_str(),
            json_escape(tt.str()).c_str(),
            temp_bucket,
            util_bucket,
            temp_pct
        );

        for (int i = 0; i < 50 && !g_stop; ++i) {
            std::this_thread::sleep_for(std::chrono::milliseconds(100));
        }
    }
    return 0;
}
