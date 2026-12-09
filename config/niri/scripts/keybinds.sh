#!/usr/bin/env bash
# niri 键位列表(rofi 三列:快捷键 / 英文说明 / 中文说明)
# 用法: keybinds.sh [--print]
set -u

conf="${NIRI_CONFIG:-$HOME/.config/niri/config.kdl}"

trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

declare -A EN_KEY=(
    [Super+T]="Terminal (Alacritty)"
    [Super+E]="File manager"
    [Super+B]="Browser"
    [Super+C]="Editor"
    [Ctrl+Shift+Escape]="System monitor"
    [Super+Alt+F4]="Force kill window"
    [Ctrl+Alt+Delete]="Power menu"
    [Super+L]="Lock screen"
    [Super+A]="Application launcher"
    [Super+Shift+E]="File search"
    [Super+comma]="Emoji picker"
    [Super+period]="Glyph picker"
    [Super+V]="Clipboard history"
    [Super+Shift+V]="Clipboard manager"
    [Super+Shift+A]="Launcher selector"
    [Super+Shift+K]="Calculator"
    [Super+Shift+slash]="Web search"
    [Super+slash]="Keybind list"
    [Super+S]="Area screenshot (annotate)"
    [Super+Shift+P]="Color picker"
    [Super+Ctrl+S]="OCR (area)"
    [Super+Ctrl+Shift+S]="Annotate latest screenshot"
    [Super+Ctrl+Shift+Left]="Move window left"
    [Super+Ctrl+Shift+Right]="Move window right"
    [Super+Ctrl+Shift+Up]="Move window up"
    [Super+Ctrl+Shift+Down]="Move window down"
    [Super+D]="Toggle workspace d"
    [Super+X]="Toggle workspace x"
    [Super+R]="Toggle workspace r"
    [Super+Ctrl+Left]="Focus previous workspace"
    [Super+Ctrl+Right]="Focus next workspace"
    [Super+WheelScrollUp]="Focus previous workspace"
    [Super+WheelScrollDown]="Focus next workspace"
    [XF86AudioMute]="Mute output"
    [XF86AudioMicMute]="Mute microphone"
    [XF86AudioLowerVolume]="Volume down"
    [XF86AudioRaiseVolume]="Volume up"
    [XF86AudioPlay]="Play / pause"
    [XF86AudioPause]="Pause"
    [XF86AudioNext]="Next track"
    [XF86AudioPrev]="Previous track"
    [XF86MonBrightnessUp]="Brightness up"
    [XF86MonBrightnessDown]="Brightness down"
    [Super+XF86AudioRaiseVolume]="Brightness up (knob)"
    [Super+XF86AudioLowerVolume]="Brightness down (knob)"
    [Super+Shift+W]="Wallpaper picker"
    [Super+Shift+R]="Toggle wallbash"
    [Super+Shift+T]="Theme picker"
    [Ctrl+Alt_R]="Toggle waybar"
)

declare -A ZH_KEY=(
    [Super+T]="终端 (Alacritty)"
    [Super+E]="文件管理器"
    [Super+B]="浏览器"
    [Super+C]="编辑器"
    [Ctrl+Shift+Escape]="系统监视器"
    [Super+Alt+F4]="强杀窗口"
    [Ctrl+Alt+Delete]="电源菜单"
    [Super+L]="锁屏"
    [Super+A]="应用菜单"
    [Super+Shift+E]="文件搜索"
    [Super+comma]="Emoji 选择"
    [Super+period]="符号选择"
    [Super+V]="剪贴板历史"
    [Super+Shift+V]="剪贴板管理"
    [Super+Shift+A]="选择启动器"
    [Super+Shift+K]="计算器"
    [Super+Shift+slash]="网页搜索"
    [Super+slash]="键位列表"
    [Super+S]="区域截图并标注"
    [Super+Shift+P]="屏幕取色"
    [Super+Ctrl+S]="选区 OCR"
    [Super+Ctrl+Shift+S]="标注最新截图"
    [Super+Ctrl+Shift+Left]="窗口左移"
    [Super+Ctrl+Shift+Right]="窗口右移"
    [Super+Ctrl+Shift+Up]="窗口上移"
    [Super+Ctrl+Shift+Down]="窗口下移"
    [Super+D]="切到 d 工作区"
    [Super+X]="切到 x 工作区"
    [Super+R]="切到 r 工作区"
    [Super+Ctrl+Left]="上一个工作区"
    [Super+Ctrl+Right]="下一个工作区"
    [Super+WheelScrollUp]="上一个工作区"
    [Super+WheelScrollDown]="下一个工作区"
    [XF86AudioMute]="静音"
    [XF86AudioMicMute]="麦克风静音"
    [XF86AudioLowerVolume]="音量减小"
    [XF86AudioRaiseVolume]="音量增大"
    [XF86AudioPlay]="播放/暂停"
    [XF86AudioPause]="暂停"
    [XF86AudioNext]="下一首"
    [XF86AudioPrev]="上一首"
    [XF86MonBrightnessUp]="亮度增加"
    [XF86MonBrightnessDown]="亮度降低"
    [Super+XF86AudioRaiseVolume]="亮度增加 (旋钮)"
    [Super+XF86AudioLowerVolume]="亮度降低 (旋钮)"
    [Super+Shift+W]="选择壁纸"
    [Super+Shift+R]="Wallbash 模式"
    [Super+Shift+T]="选择主题"
    [Ctrl+Alt_R]="显示/隐藏 waybar"
)

declare -A EN_ACT=(
    [close-window]="Close window"
    [quit]="Quit niri"
    [toggle-window-floating]="Toggle floating"
    [toggle-column-tabbed-display]="Toggle tabbed column"
    [fullscreen-window]="Toggle fullscreen"
    [maximize-column]="Maximize column"
    [maximize-window-to-edges]="Maximize to edges"
    [focus-column-left]="Focus left column"
    [focus-column-right]="Focus right column"
    [focus-window-up]="Focus window up"
    [focus-window-down]="Focus window down"
    [focus-column-first]="Focus first column"
    [focus-column-last]="Focus last column"
    [toggle-overview]="Toggle overview"
    [focus-window-previous]="Focus previous window"
    [set-column-width]="Set column width"
    [set-window-height]="Set window height"
    [consume-or-expel-window-left]="Consume/expel to left"
    [consume-or-expel-window-right]="Consume/expel to right"
    [focus-workspace-up]="Focus previous workspace"
    [focus-workspace-down]="Focus next workspace"
    [move-window-to-workspace-up]="Move window to previous workspace"
    [move-window-to-workspace-down]="Move window to next workspace"
    [screenshot-window]="Screenshot window"
    [screenshot-screen]="Screenshot screen"
    [switch-layout]="Switch keyboard layout"
)

declare -A ZH_ACT=(
    [close-window]="关闭窗口"
    [quit]="退出 niri"
    [toggle-window-floating]="浮动/平铺切换"
    [toggle-column-tabbed-display]="标签式列显示"
    [fullscreen-window]="切换全屏"
    [maximize-column]="最大化列"
    [maximize-window-to-edges]="最大化到边缘"
    [focus-column-left]="焦点移到左列"
    [focus-column-right]="焦点移到右列"
    [focus-window-up]="焦点移到上方窗口"
    [focus-window-down]="焦点移到下方窗口"
    [focus-column-first]="焦点移到首列"
    [focus-column-last]="焦点移到末列"
    [toggle-overview]="打开/关闭总览"
    [focus-window-previous]="切到上一个窗口"
    [set-column-width]="设置列宽"
    [set-window-height]="设置窗口高度"
    [consume-or-expel-window-left]="并入/弹出左侧窗口"
    [consume-or-expel-window-right]="并入/弹出右侧窗口"
    [focus-workspace-up]="上一个工作区"
    [focus-workspace-down]="下一个工作区"
    [move-window-to-workspace-up]="移到上一个工作区"
    [move-window-to-workspace-down]="移到下一个工作区"
    [screenshot-window]="窗口截图"
    [screenshot-screen]="当前屏幕截图"
    [switch-layout]="切换键盘布局"
)

humanize() { printf '%s' "$1" | tr '-' ' '; }

rows=()
in_binds=0

while IFS= read -r line; do
    if [[ $line == "binds {" ]]; then
        in_binds=1
        continue
    fi
    if (( in_binds )) && [[ $line == "}" ]]; then
        in_binds=0
        continue
    fi
    (( in_binds )) || continue

    [[ $line =~ ^[[:space:]]{4}([^[:space:]]+)([^{]*)\{([^}]*)\}[[:space:]]*(//[[:space:]]*(.*))?$ ]] || continue
    key="${BASH_REMATCH[1]}"
    props="${BASH_REMATCH[2]}"
    action="$(trim "${BASH_REMATCH[3]}")"
    action="${action%;}"
    action="$(trim "$action")"
    comment="${BASH_REMATCH[6]:-}"

    [[ $props == *hotkey-overlay-title=null* ]] && continue

    base="${action%% *}"
    args=""
    [[ $action == *" "* ]] && args="$(trim "${action#* }")"
    args="${args//focus=false/}"
    args="${args//\"/}"
    args="$(trim "$args")"

    en="${EN_KEY[$key]:-}"
    zh="${ZH_KEY[$key]:-}"

    if [[ -z $en ]]; then
        case "$base" in
            focus-workspace)
                en="Focus workspace $args"
                zh="切到工作区 $args"
                ;;
            move-window-to-workspace)
                en="Move window to workspace $args"
                zh="移到工作区 $args"
                ;;
            set-column-width)
                en="Set column width $args"
                zh="列宽 $args"
                ;;
            set-window-height)
                en="Set window height $args"
                zh="窗口高度 $args"
                ;;
            *)
                en="${EN_ACT[$base]:-$(humanize "$base")}"
                [[ -z $zh ]] && zh="${ZH_ACT[$base]:-}"
                ;;
        esac
    fi

    # 标准动作优先用映射;映射没有时再用绑定的标题/注释
    if [[ -z $zh ]]; then
        cand="$(trim "$comment")"
        if [[ -z $cand ]]; then
            cand="$(trim "$(sed -n 's/.*hotkey-overlay-title="\([^"]*\)".*/\1/p' <<< "$props")")"
        fi
        cand="$(sed -E 's/^\[[^]]*\] *//; s/^HyDE: *//' <<< "$cand")"
        printf '%s' "$cand" | grep -q '[^ -~]' && zh="$cand"
    fi

    [[ -z $en ]] && en="$base"
    [[ -z $zh ]] && zh="-"

    printf -v row '%-28s  %-36s  %s' "$key" "$en" "$zh"
    rows+=("$row")
done <"$conf"

if [[ ${1:-} == --print ]]; then
    printf '%s\n' "${rows[@]}"
    exit 0
fi

if ! command -v rofi >/dev/null 2>&1; then
    printf '%s\n' "${rows[@]}"
    exit 0
fi

printf '%s\n' "${rows[@]}" | rofi -dmenu -i -no-custom \
    -p "niri Keybinds" \
    -scroll-method 1 \
    -theme "${ROFI_KEYBIND_HINT_STYLE:-clipboard}" \
    -theme-str 'window {width: 66%; border: 2px; border-radius: 14px; border-color: @main-br;}' \
    -theme-str 'listview {lines: 18; scrollbar: true; scrollbar-width: 8px; cycle: false;}' \
    -theme-str 'scrollbar {handle-width: 6px; handle-color: @main-fg; background-color: transparent; border-color: transparent; handle-rounded-corners: true;}' \
    -theme-str 'element {border-radius: 8px;}' \
    -theme-str '* {font: "JetBrainsMono Nerd Font 11";}' >/dev/null
