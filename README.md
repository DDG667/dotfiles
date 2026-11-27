# Tokyo Night × Arch Linux + Niri Dotfiles

Sanitized desktop environment configuration for **Arch Linux** running the **Niri** Wayland scrollable-tiling compositor, themed with **Tokyo Night**.

## Components

| Area | Stack | Location |
| :--- | :--- | :--- |
| Compositor | Niri (Wayland, VRR, Layer & Window Rules) | `config/niri/config.kdl`, `config/niri/scripts/` |
| Status Bar | Waybar + Zero-Fork C++ Streaming Telemetry | `config/niri/waybar/`, `config/waybar/theme.css` |
| Telemetry Daemons | Custom C++ (`cpuinfo-stream`, `gpuinfo-stream`) | `local/src/`, `local/bin/gpuinfo-ctl` |
| Terminal | Alacritty (`tokyo-night-storm` + `Hack Nerd Font Mono`) | `config/alacritty/` |
| Shell & Prompt | Zsh + Starship + Zoxide / Bat / Atuin | `config/zsh/`, `config/starship/starship.toml` |
| System Fetch | Fastfetch (Arch × Tokyo Night ANSI art) | `config/fastfetch/` |
| Launcher & Locker | Rofi + `swaylock-effects` + `swayidle` (5m lock / 10m DPMS / 90m poweroff) | `config/rofi/`, `local/bin/swaylock.sh`, `config/systemd/user/` |
| Notifications & Theme | Dunst, GTK3, Fontconfig (CJK SC), Wayland Electron flags | `config/dunst/`, `config/gtk-3.0/`, `config/fontconfig/`, `config/*-flags.conf` |

## Notes

- Paths that require expansion or literal user home directories (such as Waybar module commands and Niri startup flags) use `$HOME` or systemd `%h` placeholders. Adjust them if deploying with GNU Stow or plain `cp` where `$HOME` is not shell-expanded (e.g. `waybar/config.jsonc`, `waybar/style.css`, `niri/config.kdl`).
- Compile the zero-fork Waybar collectors into `~/.local/bin`:

```bash
g++ -O2 -std=c++17 local/src/waybar-cpuinfo.cpp -o ~/.local/bin/cpuinfo-stream
g++ -O2 -std=c++17 local/src/gpuinfo-stream.cpp -ldl -o ~/.local/bin/gpuinfo-stream
```
