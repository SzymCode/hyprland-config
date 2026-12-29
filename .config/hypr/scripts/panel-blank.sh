#!/bin/sh
# Blank or restore the laptop panel with brightness, keeping DPMS on so screenshots still work.
set -eu

STATE="${XDG_RUNTIME_DIR:-/tmp}/hypr-panel-brightness"
mode="${1:-}"

dpms_on() {
  hyprctl dispatch 'hl.dsp.dpms("on")' >/dev/null
}

brightness_now() {
  brightnessctl -m | awk -F, 'NF >= 3 { print $3; exit }'
}

case "$mode" in
  off)
    dpms_on
    current="$(brightness_now || true)"
    if [ -n "${current:-}" ] && [ "$current" -gt 0 ]; then
      printf '%s\n' "$current" > "$STATE"
    fi
    brightnessctl -q set 0
    ;;
  on)
    dpms_on
    if [ -f "$STATE" ]; then
      brightnessctl -q set "$(cat "$STATE")"
    else
      current="$(brightness_now || true)"
      if [ -z "${current:-}" ] || [ "$current" -le 0 ]; then
        brightnessctl -q set 50%
      fi
    fi
    ;;
  *)
    echo "usage: panel-blank.sh off|on" >&2
    exit 2
    ;;
esac
