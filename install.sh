#!/usr/bin/env bash
# Interactive one-click installer for Tokyo Night x Arch Linux + Niri dotfiles.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

DRY_RUN=false
PRESET=""
NO_BACKUP=false
TARGET_HOME="$HOME"
WITH_PACKAGES=false
WITH_SERVICES=false
ASSUME_YES=false
INTERACTIVE=true

# Color setup (Tokyo Night palette, disabled when not a TTY or NO_COLOR is set)
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[38;2;86;95;137m'
    C_BLUE=$'\033[38;2;122;162;247m'
    C_CYAN=$'\033[38;2;125;207;255m'
    C_PURPLE=$'\033[38;2;187;154;247m'
    C_GREEN=$'\033[38;2;158;206;106m'
    C_YELLOW=$'\033[38;2;224;175;104m'
    C_RED=$'\033[38;2;247;118;142m'
    C_TEXT=$'\033[38;2;192;202;245m'
else
    C_RESET=""
    C_BOLD=""
    C_DIM=""
    C_BLUE=""
    C_CYAN=""
    C_PURPLE=""
    C_GREEN=""
    C_YELLOW=""
    C_RED=""
    C_TEXT=""
fi

info()    { printf '%s[INFO]%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok()      { printf '%s[OK]%s   %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()    { printf '%s[WARN]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
err()     { printf '%s[ERR]%s  %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
section() { printf '\n%s%s==> %s%s\n' "$C_BOLD" "$C_PURPLE" "$*" "$C_RESET"; }

usage() {
    cat <<'EOF'
Tokyo Night x Arch Linux + Niri Dotfiles Installer

Usage:
  ./install.sh [OPTIONS]

Options:
  -h, --help            Show this help message and exit
  -n, --dry-run         Preview actions without modifying any files or services
  -a, --all             Non-interactive: install all dotfile modules + telemetry + clipboard toolkit
      --minimal         Non-interactive: install core dotfile modules only (no optional extras)
      --no-backup       Do not back up existing files before overwriting
      --target <dir>    Deploy into <dir> instead of $HOME (skips pacman/systemctl/fc-cache)
      --with-packages   Install missing Arch/AUR packages in non-interactive mode (when target=$HOME)
      --with-services   Enable/start selected user systemd units in non-interactive mode (when target=$HOME)
  -y, --yes             Skip the final confirmation prompt

Interactive controls:
  - Module selector: enter space/comma-separated numbers (e.g. "1 4 7") to toggle,
    "a" to select all, "n" to clear all, or press Enter to confirm.
  - Optional features: answer y/n (brackets show the default when pressing Enter).
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -n|--dry-run)
            DRY_RUN=true
            shift
            ;;
        -a|--all)
            PRESET="all"
            INTERACTIVE=false
            shift
            ;;
        --minimal)
            PRESET="minimal"
            INTERACTIVE=false
            shift
            ;;
        --no-backup)
            NO_BACKUP=true
            shift
            ;;
        --target)
            [[ $# -ge 2 && -n "$2" ]] || { err "--target requires a directory argument"; exit 1; }
            TARGET_HOME="$2"
            shift 2
            ;;
        --target=*)
            TARGET_HOME="${1#*=}"
            [[ -n "$TARGET_HOME" ]] || { err "--target requires a directory argument"; exit 1; }
            shift
            ;;
        --with-packages)
            WITH_PACKAGES=true
            shift
            ;;
        --with-services)
            WITH_SERVICES=true
            shift
            ;;
        -y|--yes)
            ASSUME_YES=true
            shift
            ;;
        *)
            err "Unknown option: $1"
            usage
            exit 1
            ;;
    esac
done

# Normalize TARGET_HOME (convert relative path if needed; strip trailing slash except /)
if [[ "$TARGET_HOME" != /* ]]; then
    mkdir -p "$TARGET_HOME"
    TARGET_HOME="$(cd -- "$TARGET_HOME" && pwd -P)"
fi
TARGET_HOME="${TARGET_HOME%/}"
[[ -n "$TARGET_HOME" ]] || TARGET_HOME="/"

IS_LIVE_HOME=false
REAL_HOME="${HOME%/}"
[[ -n "$REAL_HOME" ]] || REAL_HOME="/"
if [[ "$TARGET_HOME" == "$REAL_HOME" ]]; then
    IS_LIVE_HOME=true
fi

# Ordered dotfile module definitions
MODULE_IDS=(
    "niri"
    "waybar"
    "alacritty"
    "zsh"
    "fastfetch"
    "rofi-notify"
    "desktop-env"
    "lock-idle"
    "eda-themes"
)

declare -A MOD_LABEL=(
    [niri]="Niri compositor config & helper scripts"
    [waybar]="Waybar bar config, Tokyo Night CSS & menus"
    [alacritty]="Alacritty config & tokyo-night-storm theme"
    [zsh]="Zsh (.zshrc/.zshenv/user.zsh) & Starship prompt"
    [fastfetch]="Fastfetch Tokyo Night x Arch config & logo"
    [rofi-notify]="Rofi theme & GTK4 notification center"
    [desktop-env]="GTK3, CJK SC fontconfig, Code/Electron Wayland flags"
    [lock-idle]="swaylock-effects wrapper & swayidle user service"
    [eda-themes]="KiCad One Dark theme + LCEDA-Pro & Qucs-S sync/style"
)

declare -A MOD_ENABLED
for id in "${MODULE_IDS[@]}"; do
    MOD_ENABLED[$id]=1
done

# Optional feature toggles
OPT_TELEMETRY=1
OPT_CLIPBOARD=0
OPT_ZSH_ENV=1
OPT_PACKAGES=0
OPT_SERVICES=0
OPT_FCCACHE=0

if [[ "$PRESET" == "all" ]]; then
    OPT_TELEMETRY=1
    OPT_CLIPBOARD=1
    OPT_ZSH_ENV=1
    [[ "$IS_LIVE_HOME" == true && "$WITH_PACKAGES" == true ]] && OPT_PACKAGES=1
    [[ "$IS_LIVE_HOME" == true && "$WITH_SERVICES" == true ]] && OPT_SERVICES=1
elif [[ "$PRESET" == "minimal" ]]; then
    OPT_TELEMETRY=0
    OPT_CLIPBOARD=0
    OPT_ZSH_ENV=1
    [[ "$IS_LIVE_HOME" == true && "$WITH_PACKAGES" == true ]] && OPT_PACKAGES=1
    [[ "$IS_LIVE_HOME" == true && "$WITH_SERVICES" == true ]] && OPT_SERVICES=1
fi

prompt_line() {
    local prompt="$1"
    local reply=""
    printf '%s' "$prompt"
    if ! IFS= read -r reply; then
        printf '\n'
        reply=""
    fi
    PROMPT_REPLY="$reply"
}

ask_yn() {
    local question="$1"
    local default="${2:-n}"
    local hint="[y/N]"
    [[ "$default" == "y" ]] && hint="[Y/n]"

    while true; do
        prompt_line "${C_CYAN}?${C_RESET} ${question} ${C_DIM}${hint}${C_RESET}: "
        local ans="${PROMPT_REPLY,,}"
        ans="${ans//[[:space:]]/}"
        if [[ -z "$ans" ]]; then
            [[ "$default" == "y" ]] && return 0 || return 1
        fi
        case "$ans" in
            y|yes) return 0 ;;
            n|no)  return 1 ;;
            *) warn "Please answer y or n." ;;
        esac
    done
}

select_modules_interactive() {
    section "Step 1/3: Select Dotfile Modules"
    printf '%sToggle modules by number (e.g. "1 4 6"), "a" = all, "n" = none, Enter = continue.%s\n' "$C_DIM" "$C_RESET"

    while true; do
        printf '\n'
        local i=1
        for id in "${MODULE_IDS[@]}"; do
            local mark="[ ]"
            local color="$C_DIM"
            if [[ "${MOD_ENABLED[$id]}" == "1" ]]; then
                mark="[x]"
                color="$C_GREEN"
            fi
            printf '  %s%d)%s %s%s%s %-13s %s%s%s\n' \
                "$C_CYAN" "$i" "$C_RESET" \
                "$color" "$mark" "$C_RESET" \
                "$id" \
                "$C_DIM" "${MOD_LABEL[$id]}" "$C_RESET"
            i=$((i + 1))
        done
        printf '\n'

        prompt_line "${C_CYAN}?${C_RESET} Toggle [1-${#MODULE_IDS[@]}/a/n] or Enter to confirm: "
        local input="${PROMPT_REPLY//,/ }"
        input="${input#"${input%%[![:space:]]*}"}"
        input="${input%"${input##*[![:space:]]}"}"

        if [[ -z "$input" ]]; then
            break
        fi

        local token
        local invalid=false
        for token in $input; do
            case "${token,,}" in
                a|all)
                    for id in "${MODULE_IDS[@]}"; do MOD_ENABLED[$id]=1; done
                    ;;
                n|none)
                    for id in "${MODULE_IDS[@]}"; do MOD_ENABLED[$id]=0; done
                    ;;
                [1-9])
                    if [[ "$token" -ge 1 && "$token" -le "${#MODULE_IDS[@]}" ]]; then
                        local target_id="${MODULE_IDS[$((token - 1))]}"
                        if [[ "${MOD_ENABLED[$target_id]}" == "1" ]]; then
                            MOD_ENABLED[$target_id]=0
                        else
                            MOD_ENABLED[$target_id]=1
                        fi
                    else
                        invalid=true
                    fi
                    ;;
                *)
                    invalid=true
                    ;;
            esac
        done
        if [[ "$invalid" == true ]]; then
            warn "Ignored invalid token(s). Use numbers 1-${#MODULE_IDS[@]}, 'a', or 'n'."
        fi
    done
}

# Collect package dependencies based on selected modules & optional features
compute_missing_packages() {
    OFFICIAL_MISSING=()
    AUR_MISSING=()

    command -v pacman >/dev/null 2>&1 || return 0

    local -a official=()
    local -a aur=()

    [[ "${MOD_ENABLED[niri]}" == "1" ]] && official+=(niri jq grim wl-clipboard libnotify tesseract)
    [[ "${MOD_ENABLED[waybar]}" == "1" ]] && official+=(waybar)
    [[ "${MOD_ENABLED[alacritty]}" == "1" ]] && official+=(alacritty ttf-hack-nerd)
    [[ "${MOD_ENABLED[zsh]}" == "1" ]] && official+=(zsh starship zoxide bat atuin)
    [[ "${MOD_ENABLED[fastfetch]}" == "1" ]] && official+=(fastfetch)
    [[ "${MOD_ENABLED[rofi-notify]}" == "1" ]] && official+=(rofi-wayland gtk4 gtk4-layer-shell python-gobject)
    [[ "${MOD_ENABLED[desktop-env]}" == "1" ]] && official+=(noto-fonts-cjk fontconfig)
    [[ "${MOD_ENABLED[lock-idle]}" == "1" ]] && { official+=(swayidle libnotify); aur+=(swaylock-effects); }
    [[ "$OPT_TELEMETRY" == "1" ]] && official+=(gcc)
    [[ "$OPT_CLIPBOARD" == "1" ]] && official+=(cliphist rofi-wayland wl-clipboard python-pillow python-cairo python-gobject swayimg satty)

    # Deduplicate and filter already-installed packages
    declare -A seen=()
    local pkg
    for pkg in "${official[@]}"; do
        [[ -n "${seen[$pkg]:-}" ]] && continue
        seen[$pkg]=1
        if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
            OFFICIAL_MISSING+=("$pkg")
        fi
    done

    seen=()
    for pkg in "${aur[@]}"; do
        [[ -n "${seen[$pkg]:-}" ]] && continue
        seen[$pkg]=1
        if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
            AUR_MISSING+=("$pkg")
        fi
    done
}

select_options_interactive() {
    section "Step 2/3: Optional Components & System Actions"

    local telem_default="n"
    [[ "${MOD_ENABLED[waybar]}" == "1" ]] && telem_default="y"
    if ask_yn "Compile & install C++ zero-fork Waybar telemetry (cpuinfo-stream, gpuinfo-stream, gpuinfo-ctl)?" "$telem_default"; then
        OPT_TELEMETRY=1
    else
        OPT_TELEMETRY=0
    fi

    if ask_yn "Install optional Clipboard Image Toolkit (rofi-clipimg, cliphist-menu, cliphist-image-gc, systemd units)?" "n"; then
        OPT_CLIPBOARD=1
    else
        OPT_CLIPBOARD=0
    fi

    if [[ "${MOD_ENABLED[zsh]}" == "1" ]]; then
        local live_zshenv="$TARGET_HOME/.zshenv"
        if [[ -f "$live_zshenv" ]] && grep -q 'ZDOTDIR' "$live_zshenv" 2>/dev/null; then
            OPT_ZSH_ENV=0
        else
            if ask_yn "Add ZDOTDIR=\"\$HOME/.config/zsh\" bootstrap to ${live_zshenv}?" "y"; then
                OPT_ZSH_ENV=1
            else
                OPT_ZSH_ENV=0
            fi
        fi
    else
        OPT_ZSH_ENV=0
    fi

    if [[ "$IS_LIVE_HOME" == true ]]; then
        if command -v pacman >/dev/null 2>&1; then
            if ask_yn "Check and install missing Arch / AUR packages for selected modules?" "n"; then
                OPT_PACKAGES=1
            else
                OPT_PACKAGES=0
            fi
        fi

        if [[ "${MOD_ENABLED[lock-idle]}" == "1" || "$OPT_CLIPBOARD" == "1" ]]; then
            if command -v systemctl >/dev/null 2>&1; then
                if ask_yn "Enable & start user systemd units now (systemctl --user enable --now)?" "n"; then
                    OPT_SERVICES=1
                else
                    OPT_SERVICES=0
                fi
            fi
        fi

        if [[ "${MOD_ENABLED[desktop-env]}" == "1" ]] && command -v fc-cache >/dev/null 2>&1; then
            if ask_yn "Rebuild fontconfig cache (fc-cache -f) after deploying fonts config?" "n"; then
                OPT_FCCACHE=1
            else
                OPT_FCCACHE=0
            fi
        fi
    else
        info "Custom target ($TARGET_HOME): skipping pacman, systemctl, and fc-cache prompts."
    fi
}

print_banner() {
    printf '%s%s' "$C_BOLD" "$C_CYAN"
    printf '╔══════════════════════════════════════════════════════════════╗\n'
    printf '║   Tokyo Night × Arch Linux + Niri Dotfiles Installer         ║\n'
    printf '╚══════════════════════════════════════════════════════════════╝\n'
    printf '%s' "$C_RESET"
}

BACKUP_DIR="$TARGET_HOME/.dotfiles-backup-$(date +%Y%m%d-%H%M%S)"
BACKUP_CREATED=false
FILES_COPIED=0
FILES_BACKED_UP=0

backup_if_needed() {
    local dest="$1"
    local rel="$2"
    [[ "$NO_BACKUP" == true ]] && return 0
    [[ -e "$dest" || -L "$dest" ]] || return 0

    local backup_dest="$BACKUP_DIR/$rel"
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] backup: $dest -> $backup_dest"
        FILES_BACKED_UP=$((FILES_BACKED_UP + 1))
        return 0
    fi

    if [[ "$BACKUP_CREATED" == false ]]; then
        mkdir -p "$BACKUP_DIR"
        BACKUP_CREATED=true
    fi
    mkdir -p "$(dirname -- "$backup_dest")"
    cp -a -- "$dest" "$backup_dest"
    FILES_BACKED_UP=$((FILES_BACKED_UP + 1))
}

deploy_file() {
    local src_rel="$1"
    local dest_rel="$2"
    local mode="${3:-0644}"
    local expand_home="${4:-false}"

    local src="$SCRIPT_DIR/$src_rel"
    local dest="$TARGET_HOME/$dest_rel"

    if [[ ! -f "$src" ]]; then
        warn "Missing source file in repo: $src_rel"
        return 0
    fi

    backup_if_needed "$dest" "$dest_rel"

    if [[ "$DRY_RUN" == true ]]; then
        if [[ "$expand_home" == "true" ]]; then
            info "[dry-run] install (expand \$HOME -> $TARGET_HOME): $dest"
        else
            info "[dry-run] install ($mode): $dest"
        fi
        FILES_COPIED=$((FILES_COPIED + 1))
        return 0
    fi

    mkdir -p "$(dirname -- "$dest")"
    if [[ "$expand_home" == "true" ]]; then
        # Safely replace literal "$HOME" without sed/regex meta-character hazards
        TARGET_HOME_EXP="$TARGET_HOME" awk '
            BEGIN { tgt = ENVIRON["TARGET_HOME_EXP"] }
            {
                out = ""
                line = $0
                while ((idx = index(line, "$HOME")) > 0) {
                    out = out substr(line, 1, idx - 1) tgt
                    line = substr(line, idx + 5)
                }
                print out line
            }
        ' "$src" > "$dest"
        chmod "$mode" "$dest"
    else
        install -m "$mode" "$src" "$dest"
    fi
    FILES_COPIED=$((FILES_COPIED + 1))
}

compile_telemetry() {
    local bin_dir="$TARGET_HOME/.local/bin"
    deploy_file "local/bin/gpuinfo-ctl" ".local/bin/gpuinfo-ctl" "0755" "false"
    deploy_file "local/src/waybar-cpuinfo.cpp" ".local/src/waybar-cpuinfo.cpp" "0644" "false"
    deploy_file "local/src/gpuinfo-stream.cpp" ".local/src/gpuinfo-stream.cpp" "0644" "false"

    if ! command -v g++ >/dev/null 2>&1; then
        warn "g++ not found — skipped compiling cpuinfo-stream & gpuinfo-stream."
        warn "Install gcc (pacman -S gcc) and re-run or compile manually from ~/.local/src/."
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] g++ -O2 -std=c++17 $TARGET_HOME/.local/src/waybar-cpuinfo.cpp -o $bin_dir/cpuinfo-stream"
        info "[dry-run] g++ -O2 -std=c++17 $TARGET_HOME/.local/src/gpuinfo-stream.cpp -ldl -o $bin_dir/gpuinfo-stream"
        return 0
    fi

    mkdir -p "$bin_dir"
    info "Compiling cpuinfo-stream..."
    g++ -O2 -std=c++17 "$TARGET_HOME/.local/src/waybar-cpuinfo.cpp" -o "$bin_dir/cpuinfo-stream"
    info "Compiling gpuinfo-stream..."
    g++ -O2 -std=c++17 "$TARGET_HOME/.local/src/gpuinfo-stream.cpp" -ldl -o "$bin_dir/gpuinfo-stream"
    ok "Compiled C++ Waybar telemetry binaries into $bin_dir"
}

compile_qucs_style() {
    local src_dir="$TARGET_HOME/.local/src"
    local plugin_dir="$TARGET_HOME/.local/lib/qt6/plugins/styles"
    local out_so="$plugin_dir/libqucstokyonight.so"
    local moc_bin="/usr/lib/qt6/moc"
    [[ -x "$moc_bin" ]] || moc_bin="$(command -v moc 2>/dev/null || true)"

    if ! command -v g++ >/dev/null 2>&1 || ! command -v pkg-config >/dev/null 2>&1 || [[ -z "$moc_bin" ]] || ! pkg-config --exists Qt6Widgets 2>/dev/null; then
        warn "Qt6 development toolchain (g++, moc, pkg-config Qt6Widgets) not found — skipped building QucsTokyoNight style plugin."
        return 0
    fi

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] compile $src_dir/qucs-tokyonight-style.cpp -> $out_so"
        return 0
    fi

    local tmp_dir
    tmp_dir="$(mktemp -d)"
    "$moc_bin" -I"$src_dir" "$src_dir/qucs-tokyonight-style.cpp" -o "$tmp_dir/qucs-tokyonight-style.moc"
    mkdir -p "$plugin_dir"
    # shellcheck disable=SC2046
    g++ -O2 -std=c++17 -shared -fPIC \
        -I"$tmp_dir" -I"$src_dir" \
        $(pkg-config --cflags Qt6Widgets) \
        "$src_dir/qucs-tokyonight-style.cpp" \
        $(pkg-config --libs Qt6Widgets) \
        -o "$out_so"
    rm -rf -- "$tmp_dir"
    ok "Compiled Qt6 QucsTokyoNight style plugin into $plugin_dir"
}

ensure_zshenv_zdotdir() {
    local zshenv="$TARGET_HOME/.zshenv"
    if [[ -f "$zshenv" ]] && grep -q 'ZDOTDIR' "$zshenv" 2>/dev/null; then
        info "$zshenv already configures ZDOTDIR; skipping."
        return 0
    fi

    backup_if_needed "$zshenv" ".zshenv"

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] write/append ZDOTDIR bootstrap in $zshenv"
        return 0
    fi

    mkdir -p "$(dirname -- "$zshenv")"
    if [[ -f "$zshenv" ]]; then
        printf '\n# Added by dotfiles installer\nexport ZDOTDIR="$HOME/.config/zsh"\n' >> "$zshenv"
    else
        cat > "$zshenv" <<'EOF'
# ~/.zshenv - point Zsh configuration directory to XDG config
export ZDOTDIR="$HOME/.config/zsh"
EOF
    fi
    ok "Configured ZDOTDIR in $zshenv"
}

install_missing_packages() {
    compute_missing_packages
    if [[ "${#OFFICIAL_MISSING[@]}" -eq 0 && "${#AUR_MISSING[@]}" -eq 0 ]]; then
        ok "All packages for selected modules are already installed."
        return 0
    fi

    printf '\n'
    [[ "${#OFFICIAL_MISSING[@]}" -gt 0 ]] && info "Missing official packages: ${OFFICIAL_MISSING[*]}"
    [[ "${#AUR_MISSING[@]}" -gt 0 ]] && info "Missing AUR packages:      ${AUR_MISSING[*]}"

    if [[ "$DRY_RUN" == true ]]; then
        [[ "${#OFFICIAL_MISSING[@]}" -gt 0 ]] && info "[dry-run] sudo pacman -S --needed ${OFFICIAL_MISSING[*]}"
        [[ "${#AUR_MISSING[@]}" -gt 0 ]] && info "[dry-run] install AUR packages: ${AUR_MISSING[*]}"
        return 0
    fi

    if [[ "${#OFFICIAL_MISSING[@]}" -gt 0 ]]; then
        sudo pacman -S --needed "${OFFICIAL_MISSING[@]}"
    fi

    if [[ "${#AUR_MISSING[@]}" -gt 0 ]]; then
        local helper=""
        for cand in paru yay; do
            if command -v "$cand" >/dev/null 2>&1; then
                helper="$cand"
                break
            fi
        done
        if [[ -n "$helper" ]]; then
            "$helper" -S --needed "${AUR_MISSING[@]}"
        else
            warn "No AUR helper (paru/yay) found. Please install manually: ${AUR_MISSING[*]}"
        fi
    fi
}

enable_user_services() {
    local -a units=()
    [[ "${MOD_ENABLED[lock-idle]}" == "1" ]] && units+=(swayidle.service)
    [[ "$OPT_CLIPBOARD" == "1" ]] && units+=(cliphist.service cliphist-image-gc.timer)

    [[ "${#units[@]}" -eq 0 ]] && return 0

    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] systemctl --user daemon-reload"
        info "[dry-run] systemctl --user enable --now ${units[*]}"
        return 0
    fi

    if systemctl --user daemon-reload >/dev/null 2>&1; then
        for u in "${units[@]}"; do
            if systemctl --user enable --now "$u"; then
                ok "Enabled & started $u"
            else
                warn "Failed to enable/start $u (no active user systemd session?)"
            fi
        done
    else
        warn "User systemd D-Bus session is unavailable; enable units later with:"
        warn "  systemctl --user daemon-reload && systemctl --user enable --now ${units[*]}"
    fi
}

# --- Main flow ---
print_banner
[[ "$DRY_RUN" == true ]] && warn "DRY-RUN MODE enabled — no changes will be written."

if [[ "$INTERACTIVE" == true ]]; then
    if [[ ! -t 0 ]]; then
        info "Reading selections from stdin."
    fi
    select_modules_interactive
    select_options_interactive
fi

# Summary before applying
section "Step 3/3: Summary"
printf '  Target home : %s\n' "$TARGET_HOME"
if [[ "$NO_BACKUP" == true ]]; then
    printf '  Backup      : disabled (--no-backup)\n'
else
    printf '  Backup dir  : %s\n' "$BACKUP_DIR"
fi

selected_list=()
for id in "${MODULE_IDS[@]}"; do
    [[ "${MOD_ENABLED[$id]}" == "1" ]] && selected_list+=("$id")
done
printf '  Modules     : %s\n' "${selected_list[*]:-(none)}"
printf '  C++ telemetry : %s\n' "$([[ "$OPT_TELEMETRY" == "1" ]] && echo yes || echo no)"
printf '  Clip toolkit  : %s\n' "$([[ "$OPT_CLIPBOARD" == "1" ]] && echo yes || echo no)"
printf '  ZDOTDIR env   : %s\n' "$([[ "$OPT_ZSH_ENV" == "1" ]] && echo yes || echo no)"
printf '  Packages      : %s\n' "$([[ "$OPT_PACKAGES" == "1" ]] && echo yes || echo no)"
printf '  Systemd units : %s\n' "$([[ "$OPT_SERVICES" == "1" ]] && echo yes || echo no)"
printf '  Font cache    : %s\n' "$([[ "$OPT_FCCACHE" == "1" ]] && echo yes || echo no)"
printf '\n'

if [[ "$ASSUME_YES" != true ]]; then
    if ! ask_yn "Proceed with installation?" "y"; then
        info "Aborted by user."
        exit 0
    fi
fi

# 1. Packages (optional, before compiling/services)
if [[ "$IS_LIVE_HOME" == true && "$OPT_PACKAGES" == "1" ]]; then
    install_missing_packages
fi

# 2. Deploy selected dotfile modules
if [[ "${MOD_ENABLED[niri]}" == "1" ]]; then
    deploy_file "config/niri/config.kdl" ".config/niri/config.kdl" "0644" "true"
    for f in "$SCRIPT_DIR"/config/niri/scripts/*.sh; do
        [[ -f "$f" ]] || continue
        base="$(basename -- "$f")"
        deploy_file "config/niri/scripts/$base" ".config/niri/scripts/$base" "0755" "false"
    done
    ok "Deployed Niri config & scripts"
fi

if [[ "${MOD_ENABLED[waybar]}" == "1" ]]; then
    deploy_file "config/niri/waybar/config.jsonc" ".config/niri/waybar/config.jsonc" "0644" "true"
    deploy_file "config/niri/waybar/style.css" ".config/niri/waybar/style.css" "0644" "true"
    deploy_file "config/niri/waybar/hyde-rofi-menu.rasi" ".config/niri/waybar/hyde-rofi-menu.rasi" "0644" "false"
    deploy_file "local/bin/power-mode-ctl" ".local/bin/power-mode-ctl" "0755" "false"
    for f in "$SCRIPT_DIR"/config/niri/waybar/*.xml; do
        [[ -f "$f" ]] || continue
        base="$(basename -- "$f")"
        deploy_file "config/niri/waybar/$base" ".config/niri/waybar/$base" "0644" "false"
    done
    deploy_file "config/waybar/theme.css" ".config/waybar/theme.css" "0644" "false"
    ok "Deployed Waybar config, Tokyo Night theme & menus"
fi

if [[ "${MOD_ENABLED[alacritty]}" == "1" ]]; then
    deploy_file "config/alacritty/alacritty.toml" ".config/alacritty/alacritty.toml" "0644" "false"
    deploy_file "config/alacritty/themes/themes/tokyo-night-storm.toml" ".config/alacritty/themes/themes/tokyo-night-storm.toml" "0644" "false"
    ok "Deployed Alacritty config & theme"
fi

if [[ "${MOD_ENABLED[zsh]}" == "1" ]]; then
    deploy_file "config/zsh/.zshrc" ".config/zsh/.zshrc" "0644" "false"
    deploy_file "config/zsh/.zshenv" ".config/zsh/.zshenv" "0644" "false"
    deploy_file "config/zsh/user.zsh" ".config/zsh/user.zsh" "0644" "false"
    deploy_file "config/starship/starship.toml" ".config/starship/starship.toml" "0644" "false"
    [[ "$OPT_ZSH_ENV" == "1" ]] && ensure_zshenv_zdotdir
    ok "Deployed Zsh & Starship configuration"
fi

if [[ "${MOD_ENABLED[fastfetch]}" == "1" ]]; then
    deploy_file "config/fastfetch/config.jsonc" ".config/fastfetch/config.jsonc" "0644" "false"
    deploy_file "config/fastfetch/logo/arch-tokyo.ansi" ".config/fastfetch/logo/arch-tokyo.ansi" "0644" "false"
    ok "Deployed Fastfetch config & Tokyo Night logo"
fi

if [[ "${MOD_ENABLED[rofi-notify]}" == "1" ]]; then
    deploy_file "config/rofi/theme.rasi" ".config/rofi/theme.rasi" "0644" "false"
    deploy_file "local/bin/notify-center" ".local/bin/notify-center" "0755" "false"
    deploy_file "config/notify-center/style.css" ".config/notify-center/style.css" "0644" "false"
    deploy_file "local/share/dbus-1/services/org.freedesktop.Notifications.service" ".local/share/dbus-1/services/org.freedesktop.Notifications.service" "0644" "true"
    ok "Deployed Rofi & GTK4 notification center"
fi

if [[ "${MOD_ENABLED[desktop-env]}" == "1" ]]; then
    deploy_file "config/gtk-3.0/settings.ini" ".config/gtk-3.0/settings.ini" "0644" "false"
    deploy_file "config/fontconfig/conf.d/50-cjk-sc.conf" ".config/fontconfig/conf.d/50-cjk-sc.conf" "0644" "false"
    deploy_file "config/code-flags.conf" ".config/code-flags.conf" "0644" "false"
    deploy_file "config/electron-flags.conf" ".config/electron-flags.conf" "0644" "false"
    if [[ "$IS_LIVE_HOME" == true && "$OPT_FCCACHE" == "1" ]] && command -v fc-cache >/dev/null 2>&1; then
        if [[ "$DRY_RUN" == true ]]; then
            info "[dry-run] fc-cache -f"
        else
            fc-cache -f
            ok "Rebuilt fontconfig cache"
        fi
    fi
    ok "Deployed GTK3, Fontconfig & Wayland Electron flags"
fi

if [[ "${MOD_ENABLED[lock-idle]}" == "1" ]]; then
    deploy_file "local/bin/swaylock.sh" ".local/bin/swaylock.sh" "0755" "false"
    deploy_file "config/systemd/user/swayidle.service" ".config/systemd/user/swayidle.service" "0644" "false"
    ok "Deployed swaylock wrapper & swayidle user service"
fi

if [[ "${MOD_ENABLED[eda-themes]}" == "1" ]]; then
    deploy_file "config/kicad/10.0/colors/onedark-pro-darker.json" ".config/kicad/10.0/colors/onedark-pro-darker.json" "0644" "false"
    deploy_file "config/qucs/kicad-tokyonight.qss" ".config/qucs/kicad-tokyonight.qss" "0644" "false"
    deploy_file "local/bin/sync-eda-themes" ".local/bin/sync-eda-themes" "0755" "false"
    deploy_file "local/bin/qucs-s" ".local/bin/qucs-s" "0755" "false"
    deploy_file "local/src/qucs-tokyonight-style.cpp" ".local/src/qucs-tokyonight-style.cpp" "0644" "false"
    deploy_file "local/src/qucs-tokyonight-style.json" ".local/src/qucs-tokyonight-style.json" "0644" "false"
    deploy_file "local/share/applications/qucs-s.desktop" ".local/share/applications/qucs-s.desktop" "0644" "true"
    compile_qucs_style
    ok "Deployed KiCad/LCEDA/Qucs-S theme sync & QucsTokyoNight style"
fi

# 3. Optional C++ Waybar Telemetry
if [[ "$OPT_TELEMETRY" == "1" ]]; then
    compile_telemetry
fi

# 4. Optional Clipboard Image Toolkit
if [[ "$OPT_CLIPBOARD" == "1" ]]; then
    deploy_file "local/bin/rofi-clipimg" ".local/bin/rofi-clipimg" "0755" "false"
    deploy_file "local/bin/cliphist-menu" ".local/bin/cliphist-menu" "0755" "false"
    deploy_file "local/bin/cliphist-image-gc" ".local/bin/cliphist-image-gc" "0755" "false"
    deploy_file "config/systemd/user/cliphist.service" ".config/systemd/user/cliphist.service" "0644" "false"
    deploy_file "config/systemd/user/cliphist-image-gc.service" ".config/systemd/user/cliphist-image-gc.service" "0644" "false"
    deploy_file "config/systemd/user/cliphist-image-gc.timer" ".config/systemd/user/cliphist-image-gc.timer" "0644" "false"
    ok "Deployed Clipboard Image Toolkit (cliphist-menu + rofi-clipimg + cliphist GC)"
fi

# 5. Optional systemd activation
if [[ "$IS_LIVE_HOME" == true && "$OPT_SERVICES" == "1" ]]; then
    enable_user_services
fi

printf '\n'
section "Done"
ok "Installed/updated $FILES_COPIED file(s) into $TARGET_HOME."
if [[ "$FILES_BACKED_UP" -gt 0 ]]; then
    info "Backed up $FILES_BACKED_UP existing file(s) to $BACKUP_DIR"
fi
if [[ "$IS_LIVE_HOME" == true && "$OPT_SERVICES" == "0" ]]; then
    if [[ "${MOD_ENABLED[lock-idle]}" == "1" || "$OPT_CLIPBOARD" == "1" ]]; then
        info "Tip: enable user services later with: systemctl --user daemon-reload && systemctl --user enable --now swayidle.service"
    fi
fi
