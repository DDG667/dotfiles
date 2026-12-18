# Tokyo Night × Arch Linux + Niri Dotfiles

Sanitized desktop environment configuration for **Arch Linux** running the **Niri** Wayland scrollable-tiling compositor, themed with **Tokyo Night**.

## Quick Install

```bash
git clone https://github.com/DDG667/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
./install.sh
```

The interactive installer (`install.sh`) lets you choose everything at runtime:

- **Dotfile Modules (`1–9`)**: Toggle individual stacks (`niri`, `waybar`, `alacritty`, `zsh`, `fastfetch`, `rofi-notify`, `desktop-env`, `lock-idle`, `eda-themes`).
- **Optional Components & Actions**:
  - Compile & install C++ zero-fork Waybar telemetry (`cpuinfo-stream`, `gpuinfo-stream`, `gpuinfo-ctl`)
  - Install the Clipboard Image Toolkit (`cliphist-menu`, `rofi-clipimg`, `cliphist-image-gc`, `cliphist` + GC systemd units)
  - Bootstrap `ZDOTDIR="$HOME/.config/zsh"` in `~/.zshenv`
  - Check & install missing Arch / AUR packages (`pacman` / `paru` or `yay`)
  - Enable & start selected `systemd --user` services and/or rebuild `fc-cache -f`
- **Safe Defaults**: Automatically expands `$HOME` placeholders where programs do not shell-expand them (`config/niri/config.kdl`, `config/niri/waybar/config.jsonc`, `config/niri/waybar/style.css`) and saves overwritten files into `~/.dotfiles-backup-<timestamp>/`.

### Useful Installer Flags

| Flag | Description |
| :--- | :--- |
| `-n`, `--dry-run` | Preview all operations without modifying files or services |
| `-a`, `--all` | Non-interactive preset: all dotfile modules + C++ telemetry + clipboard toolkit |
| `--minimal` | Non-interactive preset: core dotfile modules only |
| `--target <dir>` | Deploy into `<dir>` instead of `$HOME` (useful for testing) |
| `--no-backup` | Skip automatic backup of overwritten files |
| `--with-packages` | Allow package installation in non-interactive mode |
| `--with-services` | Allow enabling user systemd units in non-interactive mode |
| `-y`, `--yes` | Skip the final confirmation prompt |

## Components

| Area | Stack | Location |
| :--- | :--- | :--- |
| Compositor | Niri (Wayland, VRR, Layer & Window Rules, Workspace Cycling) | `config/niri/config.kdl`, `config/niri/scripts/` (`cycle-workspace.sh`, etc.) |
| Status Bar | Waybar + Zero-Fork C++ Streaming Telemetry | `config/niri/waybar/`, `config/waybar/theme.css`, `local/bin/power-mode-ctl` (refresh-rate / EPP power-mode menu via `hyde-rofi-menu.rasi`) |
| Telemetry Daemons | Custom C++ (`cpuinfo-stream`, `gpuinfo-stream`) | `local/src/`, `local/bin/gpuinfo-ctl` |
| Terminal | Alacritty (`tokyo-night-storm` + `Hack Nerd Font Mono`) | `config/alacritty/` |
| Shell & Prompt | Zsh + Starship + Zoxide / Bat / Atuin | `config/zsh/`, `config/starship/starship.toml` |
| System Fetch | Fastfetch (Arch × Tokyo Night ANSI art) | `config/fastfetch/` |
| Launcher & Locker | Rofi + `swaylock-effects` + `swayidle` (5m lock / 10m DPMS / 90m poweroff) | `config/rofi/`, `local/bin/swaylock.sh`, `config/systemd/user/` |
| Clipboard Toolkit *(optional)* | Two-column Rofi live image/text preview (`Alt+P` `swayimg`, `Alt+E` `satty`), lazy thumbnails & retention/cache GC | `local/bin/cliphist-menu`, `local/bin/rofi-clipimg`, `local/bin/cliphist-image-gc`, `config/systemd/user/cliphist*` |
| Notifications & Theme | Custom GTK4 Layer-Shell notification center, GTK3, Fontconfig (CJK SC), Wayland Electron flags | `local/bin/notify-center`, `config/notify-center/`, `local/share/dbus-1/services/`, `config/gtk-3.0/`, `config/fontconfig/`, `config/*-flags.conf` |
| EDA Themes *(optional)* | KiCad `onedark-pro-darker`, `sync-eda-themes` (LCEDA-Pro & Qucs-S sync), Qt6 `QucsTokyoNight` style plugin | `config/kicad/`, `config/qucs/`, `local/bin/sync-eda-themes`, `local/bin/qucs-s`, `local/src/qucs-tokyonight-style.*`, `local/share/applications/qucs-s.desktop` |

## Manual Notes

- Paths that require literal user home directories (Waybar module commands/CSS imports and Niri startup flags) use `$HOME` placeholders in the repository, or systemd `%h` in unit files. If deploying manually without `install.sh`, expand `$HOME` in `config/niri/config.kdl`, `config/niri/waybar/config.jsonc`, and `config/niri/waybar/style.css`.
- To compile the zero-fork Waybar telemetry collectors manually into `~/.local/bin`:

```bash
g++ -O2 -std=c++17 local/src/waybar-cpuinfo.cpp -o ~/.local/bin/cpuinfo-stream
g++ -O2 -std=c++17 local/src/gpuinfo-stream.cpp -ldl -o ~/.local/bin/gpuinfo-stream
```
