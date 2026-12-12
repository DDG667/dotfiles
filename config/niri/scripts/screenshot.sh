#!/usr/bin/env bash
# niri 截图/OCR 工作流(替代依赖 hyprctl/grimblast 的 HyDE 截图)
# 用法: screenshot.sh [area|full|window|ocr|qr|last]
#   area   选区截图 -> satty 标注(复制+保存)
#   full   全屏截图 -> satty 标注
#   window 当前窗口截图(niri 原生) -> satty 标注
#   ocr    选区 -> tesseract 识别 -> 剪贴板
#   qr     选区 -> zbar 识别二维码 -> 剪贴板
#   last   标注 ~/Pictures/Screenshots 里最新的一张
set -uo pipefail

save_dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
mkdir -p "$save_dir"
mode="${1:-area}"
stamp="$(date '+Screenshot from %Y-%m-%d %H-%M-%S')"
tmp="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/niri-shot-XXXXXX.png")"

notify() { notify-send -a "niri" -i "camera-photo" "$1" "${2:-}" 2>/dev/null || true; }
fail() { notify "Screenshot Failed" "$1"; exit 1; }

need() {
    command -v "$1" >/dev/null 2>&1 || fail "Missing dependency: $1"
}

grab_area() {
    need slurp
    need grim
    local geom
    geom="$(slurp -w 0)" || exit 0
    [[ -n "$geom" ]] || exit 0
    grim -g "$geom" "$1" || fail "grim capture failed"
}

grab_full() {
    need grim
    grim "$1" || fail "grim capture failed"
}

# 用 niri 原生动作截当前窗口,然后找出新生成的文件
grab_window() {
    local before newest waited=0
    before="$(mktemp)"
    find "$save_dir" -maxdepth 1 -type f -name '*.png' -printf '%f\n' | sort >"$before"
    niri msg action screenshot-window >/dev/null 2>&1 || fail "niri window capture failed"
    while (( waited < 20 )); do
        newest="$(find "$save_dir" -maxdepth 1 -type f -name '*.png' -newer "$before" -printf '%T@ %p\n' 2>/dev/null | sort -nr | head -n1 | cut -d' ' -f2-)"
        if [[ -z "$newest" ]]; then
            newest="$(comm -13 "$before" <(find "$save_dir" -maxdepth 1 -type f -name '*.png' -printf '%f\n' | sort) | tail -n1)"
            [[ -n "$newest" ]] && newest="$save_dir/$newest"
        fi
        [[ -n "$newest" && -f "$newest" ]] && break
        sleep 0.1
        (( waited++ ))
    done
    rm -f "$before"
    [[ -n "${newest:-}" && -f "$newest" ]] || fail "Window screenshot file not found"
    cp -f "$newest" "$1" || fail "Failed to read window screenshot"
    printf '%s' "$newest"
}

annotate() {
    local input="$1" output="$2"
    need satty
    need wl-copy
    satty --filename "$input" \
        --output-filename "$output" \
        --copy-command wl-copy \
        --save-after-copy \
        --early-exit copy \
        --actions-on-enter save-to-clipboard \
        --actions-on-escape exit \
        --disable-notifications >/dev/null 2>&1
}

do_ocr() {
    need tesseract
    grab_area "$tmp"
    local langs="chi_sim+eng"
    tesseract --list-langs 2>/dev/null | grep -qx 'chi_sim' || langs="eng"
    local text
    text="$(tesseract "$tmp" stdout -l "$langs" --psm 6 2>/dev/null)"
    if [[ -z "${text//[[:space:]]/}" ]]; then
        notify "OCR" "No text recognized"
        exit 0
    fi
    printf '%s' "$text" | wl-copy
    notify "OCR" "Copied ${#text} chars ($langs)"
}

do_qr() {
    need zbarimg
    grab_area "$tmp"
    local text
    text="$(zbarimg --quiet --raw "$tmp" 2>/dev/null | head -n1)"
    if [[ -z "$text" ]]; then
        notify "QR Code" "No QR code detected"
        exit 0
    fi
    printf '%s' "$text" | wl-copy
    notify "QR Code" "Copied QR result"
}

do_last() {
    local newest
    newest="$(find "$save_dir" -maxdepth 1 -type f -name '*.png' -printf '%T@ %p\n' | sort -nr | head -n1 | cut -d' ' -f2-)"
    [[ -n "$newest" ]] || fail "No screenshots found in directory"
    annotate "$newest" "$newest"
}

trap 'rm -f "$tmp"' EXIT

case "$mode" in
    area)
        grab_area "$tmp"
        annotate "$tmp" "$save_dir/$stamp.png"
        ;;
    full)
        grab_full "$tmp"
        annotate "$tmp" "$save_dir/$stamp.png"
        ;;
    window)
        if ! orig="$(grab_window "$tmp")"; then
            exit 1
        fi
        [[ -n "$orig" ]] || fail "Window screenshot file not found"
        annotate "$tmp" "$orig"
        ;;
    ocr)  do_ocr ;;
    qr)   do_qr ;;
    last) do_last ;;
    *)
        echo "usage: $0 [area|full|window|ocr|qr|last]" >&2
        exit 1
        ;;
esac
