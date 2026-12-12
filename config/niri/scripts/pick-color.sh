#!/usr/bin/env bash
# 屏幕取色(对应 HyDE 的 Super+Shift+P / hyprpicker)
# niri 自带取色器:niri msg pick-color
set -u

color="$(niri msg pick-color 2>/dev/null)" || exit 0
[[ -n "$color" ]] || exit 0

printf '%s' "$color" | wl-copy
notify-send -a "niri" -i "color-picker" -t 3000 "Color Picked" "$color"
