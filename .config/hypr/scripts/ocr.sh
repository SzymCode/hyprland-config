#!/usr/bin/env bash
# Select a screen area and copy its text.
set -euo pipefail

for tool in grim slurp magick tesseract wl-copy; do
    if ! command -v "$tool" >/dev/null; then
        notify-send -a OCR -i dialog-error "OCR" "Missing command: $tool"
        exit 1
    fi
done

langs=""
installed="$(tesseract --list-langs 2>/dev/null)"
for lang in pol eng; do
    if grep -qx "$lang" <<<"$installed"; then
        langs="${langs:+$langs+}$lang"
    fi
done

# Freeze the screen while selecting, so videos and menus stay readable.
freeze=""
if command -v hyprpicker >/dev/null; then
    hyprpicker -r -z >/dev/null 2>&1 &
    freeze=$!
    sleep 0.2
fi
trap '[ -z "$freeze" ] || kill "$freeze" 2>/dev/null || true' EXIT

area="${1:-$(slurp -b "#00000080" -c "#888888ff" -w 1)}" || exit 0
[ -n "$area" ] || exit 0

text="$(grim -g "$area" - |
    magick - -colorspace Gray -normalize -resize 200% png:- |
    tesseract - stdout -l "${langs:-eng}" --psm 6 2>/dev/null | sed -e 's/[[:space:]]*$//' -e '/./,$!d')"

if [ -z "$text" ]; then
    notify-send -a OCR -i dialog-warning "OCR" "No text found"
    exit 0
fi
printf '%s' "$text" | wl-copy
notify-send -a OCR "Text copied" "$(printf '%s' "$text" | head -c 200)"
