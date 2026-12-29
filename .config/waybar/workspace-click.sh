#!/usr/bin/env bash
# Switch Hyprland workspaces from Waybar on the Lua config channel.
set -euo pipefail
ws="${1:-}"
if [[ -z "$ws" ]]; then
    exit 1
fi
if [[ "$ws" =~ ^[0-9]+$ ]]; then
    arg="$ws"
else
    arg="'$ws'"
fi
hyprctl dispatch "hl.dsp.focus({ workspace = ${arg} })"
