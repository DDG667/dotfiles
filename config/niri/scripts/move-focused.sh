#!/usr/bin/env bash
# 移动当前窗口(对应 HyDE 的 Super+Ctrl+Shift+方向键)
#   浮动窗口:每次按方向平移 30px
#   平铺窗口:左右移动整列,上下在列内移动
set -u

dir="${1:-}"
[[ -n "$dir" ]] || exit 1

floating="$(niri msg --json focused-window 2>/dev/null | jq -r '.is_floating // false')"

if [[ "$floating" == "true" ]]; then
    case "$dir" in
        left)  niri msg action move-floating-window --x=-30 --y=+0 ;;
        right) niri msg action move-floating-window --x=+30 --y=+0 ;;
        up)    niri msg action move-floating-window --x=+0 --y=-30 ;;
        down)  niri msg action move-floating-window --x=+0 --y=+30 ;;
        *) exit 1 ;;
    esac
else
    case "$dir" in
        left)  niri msg action move-column-left ;;
        right) niri msg action move-column-right ;;
        up)    niri msg action move-window-up ;;
        down)  niri msg action move-window-down ;;
        *) exit 1 ;;
    esac
fi
