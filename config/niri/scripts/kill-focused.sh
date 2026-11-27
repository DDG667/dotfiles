#!/usr/bin/env bash
# 强杀当前焦点窗口(对应 HyDE 的 Super+Alt+F4)
set -u

pid="$(niri msg --json focused-window 2>/dev/null | jq -r '.pid // empty')"
if [[ -n "$pid" && "$pid" != "null" ]]; then
    kill -9 "$pid" 2>/dev/null || true
fi
