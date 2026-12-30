#!/usr/bin/env bash
# Waybar module: a red dot while the screen is being recorded. "stop" ends the recording.
if [ "${1:-}" = stop ]; then
    pkill -INT -x wf-recorder
    exit 0
fi
pid="$(pgrep -o -x wf-recorder)" || { echo '{"text": ""}'; exit 0; }
seconds="$(ps -o etimes= -p "$pid" | tr -d ' ')"
printf '{"text": " <span color=\\"#ff5555\\"> %d:%02d</span> ", "tooltip": "Recording the screen. Click to stop."}\n' \
    $((${seconds:-0} / 60)) $((${seconds:-0} % 60))
