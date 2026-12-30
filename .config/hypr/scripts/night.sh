#!/bin/sh
# Night colors through hyprsunset. The schedule lives in hyprsunset.conf.
#   night.sh start    start hyprsunset once per session
#   night.sh toggle   switch warm colors on or off until the next scheduled change
set -eu

CONF="${HOME}/.config/hypr/hyprsunset.conf"

start() {
  pidof hyprsunset >/dev/null && return 1
  hyprsunset >/dev/null 2>&1 &
  sleep 1
}

case "${1:-}" in
  start) start || true ;;
  toggle)
    fresh=0
    if start; then fresh=1; fi
    if [ "$(hyprctl hyprsunset identity get)" = true ]; then
      warm="$(awk -F= '/^[[:space:]]*temperature/ { gsub(/[^0-9]/, "", $2); print $2; exit }' "$CONF" 2>/dev/null || true)"
      hyprctl hyprsunset temperature "${warm:-4500}" >/dev/null
      message="Warm colors on"
    elif [ "$fresh" = 1 ]; then
      message="Warm colors on"
    else
      hyprctl hyprsunset identity >/dev/null
      message="Warm colors off"
    fi
    notify-send -a Night -r 42773 -t 1500 "Night mode" "$message"
    ;;
  *)
    echo "usage: night.sh start|toggle" >&2
    exit 2
    ;;
esac
