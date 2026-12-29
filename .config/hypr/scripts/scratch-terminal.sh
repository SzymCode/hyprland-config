#!/usr/bin/env bash
# Open the ML4W terminal as the scratchpad window class.
set -euo pipefail
term_file="${HOME}/.config/ml4w/settings/terminal.sh"
term="kitty"
if [ -f "$term_file" ]; then
    term="$(tr -d '[:space:]' < "$term_file")"
fi
[ -n "$term" ] || term="kitty"

case "$term" in
    kitty) exec kitty --class desk-scratch ;;
    alacritty) exec alacritty --class desk-scratch,desk-scratch ;;
    foot) exec foot --app-id desk-scratch ;;
    wezterm) exec wezterm start --class desk-scratch ;;
    *) exec "$term" ;;
esac
