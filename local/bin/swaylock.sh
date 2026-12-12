#!/usr/bin/env bash
# HyDE 风格的 swaylock-effects 封装
# 供 hyde-shell lock-session / $LOCKSCREEN 使用(niri 环境里 LOCKSCREEN=swaylock)
# 配色取自当前 wallbash 主题:ring=pry4 #959DC7,inside=pry2 #24283B

locker=""
for candidate in swaylock-effects swaylock; do
    if command -v "$candidate" >/dev/null 2>&1; then
        locker="$candidate"
        break
    fi
done
if [[ -z "$locker" ]]; then
    notify-send -u critical "Lock Screen" "swaylock-effects / swaylock not found"
    exit 1
fi

exec "$locker" \
    --screenshots \
    --effect-blur 7x5 \
    --effect-vignette 0.5:0.5 \
    --clock \
    --timestr "%H:%M" \
    --datestr "%A, %d %B %Y" \
    --font "JetBrainsMono Nerd Font" \
    --font-size 56 \
    --indicator \
    --indicator-radius 100 \
    --indicator-thickness 6 \
    --inside-color 24283BF2 \
    --ring-color 959DC7F2 \
    --key-hl-color CCD8FF \
    --separator-color 00000000 \
    --inside-ver-color 959DC7F2 \
    --ring-ver-color CCD8FF \
    --inside-wrong-color 2E1B1FF2 \
    --ring-wrong-color FF0000F2 \
    --text-color FFFFFFE6 \
    --text-ver-color FFFFFFE6 \
    --text-wrong-color FFFFFFE6 \
    --line-color 00000000 \
    --line-ver-color 00000000 \
    --line-wrong-color 00000000 \
    --caps-lock-key-hl-color CCD8FF \
    --fade-in 0.2 "$@"
