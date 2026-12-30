#!/usr/bin/env bash
# Start or stop a screen recording: record.sh [area]
set -euo pipefail

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
STATE="$RUNTIME/hypr-recording"
say() { notify-send -a Recording -r 42772 "$@"; }

if [ -f "$STATE" ]; then
    read -r pid file < "$STATE"
    if [ "$(cat "/proc/$pid/comm" 2>/dev/null || true)" = wf-recorder ]; then
        # SIGINT lets wf-recorder finish the file.
        kill -INT "$pid"
        exit 0
    fi
    rm -f "$STATE"
fi

if ! command -v wf-recorder >/dev/null; then
    say -i dialog-error "Recording" "Install wf-recorder: sudo pacman -S wf-recorder"
    exit 1
fi

args=(-r 30 -c libx264 -x yuv420p -p preset=veryfast -p crf=26)
if [ "${1:-}" = area ]; then
    area="$(slurp)" || exit 0
    args+=(-g "$area")
else
    output="$(hyprctl monitors -j | jq -r '.[] | select(.focused) | .name')"
    args+=(-o "$output")
fi

dir="$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")/Recordings"
mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).mp4"

say -t 2000 "Recording started" "Press the same shortcut to stop"
wf-recorder "${args[@]}" -f "$file" >/dev/null 2>&1 &
pid=$!
printf '%s %s\n' "$pid" "$file" > "$STATE"
bar() { pkill -RTMIN+9 -x waybar || true; }
bar
code=0
wait "$pid" || code=$?
rm -f "$STATE"
bar
if [ -s "$file" ]; then
    say "Recording saved" "$file"
else
    say -i dialog-error "Recording failed" "wf-recorder exited with $code"
fi
