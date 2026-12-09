#!/usr/bin/env bash
# 在当前显示器的可见工作区之间上下切换(跳过隐藏的 r/d/x 及末尾空未命名工作区)
# 用法: cycle-workspace.sh up|down
set -euo pipefail

dir="${1:-}"
if [[ "$dir" != "up" && "$dir" != "down" ]]; then
    echo "usage: cycle-workspace.sh up|down" >&2
    exit 1
fi

target=$(niri msg --json workspaces | jq -r --arg dir "$dir" '
    (map(select(.is_focused == true)) | first) as $cur
    | if $cur == null then empty else
        [ .[]
          | select(.output == $cur.output)
          | select(.name != "r" and .name != "d" and .name != "x")
          | select(.name != null or .active_window_id != null)
        ]
        | sort_by(.idx)
        | if $dir == "up" then
            (map(select(.idx < $cur.idx)) | last)
          else
            (map(select(.idx > $cur.idx)) | first)
          end
        | if . == null then empty else (.name // (.idx | tostring)) end
      end
')

if [[ -n "$target" ]]; then
    niri msg action focus-workspace "$target"
fi
