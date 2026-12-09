#!/usr/bin/env bash
# niri idle management: 5 min lock, 10 min DPMS off, 90 min poweroff
set -u

# Use swaylock -f (--daemonize) so swayidle -w waits until the lock surface
# is actually active before continuing timers or letting manual sleep proceed.
# No automatic suspend/hibernate timers are configured.
LOCK_DAEMON="pgrep -x swaylock >/dev/null || \"${HOME}/.local/bin/swaylock.sh\" -f"

exec /usr/bin/swayidle -w \
    timeout 300 "$LOCK_DAEMON" \
    timeout 600 '/usr/bin/niri msg action power-off-monitors' resume '/usr/bin/niri msg action power-on-monitors' \
    timeout 5400 '/usr/bin/systemctl poweroff' \
    before-sleep "$LOCK_DAEMON" \
    lock "$LOCK_DAEMON"
