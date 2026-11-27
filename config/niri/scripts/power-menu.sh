#!/usr/bin/env bash
# niri 版电源菜单:基于 HyDE 的 wlogout 配置
# 与 logoutlaunch.sh 的区别:
#   1. 显示器信息改从 niri 读取(原脚本依赖 hyprctl)
#   2. wlogout 的 logout 动作换成 `niri msg action quit`
#      (HyDE 的 hyde-shell logout 只支持 uwsm / Hyprland)
set -u

if pgrep -x wlogout >/dev/null; then
    pkill -x wlogout
    exit 0
fi

confDir="${XDG_CONFIG_HOME:-$HOME/.config}"
cacheDir="${HYDE_CACHE_HOME:-$HOME/.cache/hyde}"

wlogoutStyle="${WLOGOUT_STYLE:-1}"
wLayout="$confDir/wlogout/layout_$wlogoutStyle"
wlTmplt="$confDir/wlogout/style_$wlogoutStyle.css"
if [[ ! -f "$wLayout" || ! -f "$wlTmplt" ]]; then
    wlogoutStyle=1
    wLayout="$confDir/wlogout/layout_1"
    wlTmplt="$confDir/wlogout/style_1.css"
fi
[[ -f "$wLayout" && -f "$wlTmplt" ]] || exit 1

x_mon=2560; y_mon=1600
while IFS=$'\t' read -r x_log y_log scale; do
    read -r x_mon y_mon < <(awk -v w="$x_log" -v h="$y_log" -v s="$scale" 'BEGIN { printf "%d %d", w*s, h*s }')
    hypr_scale="${scale/./}"
done < <(niri msg --json focused-output 2>/dev/null | jq -r '[.logical.width, .logical.height, .scale] | @tsv' 2>/dev/null)
hypr_scale="${hypr_scale:-16}"

wlColms=6
export mgn=$(( y_mon * 28 / hypr_scale ))
export hvr=$(( y_mon * 23 / hypr_scale ))
export fntSize=$(( y_mon * 2 / 100 ))

dcol_mode="${dcol_mode:-dark}"
[[ -f "$cacheDir/wall.dcol" ]] && source "$cacheDir/wall.dcol"
if [[ "$dcol_mode" == "dark" ]]; then
    export BtnCol="white"
else
    export BtnCol="black"
fi

hypr_border="${hypr_border:-10}"
export active_rad=$(( hypr_border * 5 ))
export button_rad=$(( hypr_border * 8 ))

# 生成临时 layout:把 HyDE/Hyprland 专用的 logout 动作换成 niri 原生
tmpLayout="$(mktemp --suffix=.json)"
trap 'rm -f "$tmpLayout"' EXIT
sed 's/"action": "hyde-shell logout"/"action": "niri msg action quit"/' "$wLayout" > "$tmpLayout"

wlStyle="$(envsubst < "$wlTmplt")"
wlogout -b "$wlColms" -c 0 -r 0 -m 0 \
    --layout "$tmpLayout" \
    --css <(echo "$wlStyle") \
    --protocol layer-shell
