#!/usr/bin/env bash
# niri:切换命名工作区(再按一次回到原来的工作区)
# 用法: toggle-workspace.sh <工作区名>    例如 d / x / r
set -u

name="${1:-}"
if [[ -z "$name" ]]; then
    echo "usage: toggle-workspace.sh <workspace-name>" >&2
    exit 1
fi

current=$(niri msg --json workspaces | jq -r '.[] | select(.is_focused == true) | .name // empty')

if [[ "$current" == "$name" ]]; then
    # 已经在该工作区 → 回上一个工作区
    niri msg action focus-workspace-previous
else
    # 切到(必要时创建)该命名工作区
    niri msg action focus-workspace "$name"
fi
