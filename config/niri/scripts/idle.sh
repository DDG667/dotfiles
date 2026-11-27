#!/usr/bin/env bash
# niri idle management: 5 min lock, 10 min DPMS off, 90 min poweroff
set -u

LOCK="$HOME/.local/bin/swaylock.sh"
# Start the locker detached so swayidle keeps processing subsequent timers
ASYNCLOCK="/usr/bin/setsid -f $HOME/.local/bin/swaylock.sh"

exec /usr/bin/swayidle -w \
    timeout 300 "$ASYNCLOCK" \
    timeout 600 '/usr/bin/niri msg action power-off-monitors' resume '/usr/bin/niri msg action power-on-monitors' \
    timeout 5400 '/usr/bin/systemctl poweroff' \
    before-sleep "$ASYNCLOCK" \
    lock "$ASYNCLOCK"
