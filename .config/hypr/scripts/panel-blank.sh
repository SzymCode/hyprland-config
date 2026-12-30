#!/bin/sh
# Dim, blank or restore the laptop panel with brightness, keeping DPMS on so screenshots still work.
# hypridle, the lid and desk (/ekran) share one state file: "<user brightness> <brightness we set>".
# If the current brightness is not the one we set, the user changed it and the saved value is stale.
set -eu

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"
STATE="$RUNTIME/hypr-panel-brightness"
DIM_PERCENT=10
mode="${1:-}"

case "$mode" in
  dim|off|on) ;;
  *)
    echo "usage: panel-blank.sh dim|off|on" >&2
    exit 2
    ;;
esac

exec 9>"$RUNTIME/hypr-panel-brightness.lock"
flock -x 9

# Fields of "brightnessctl -m": device,class,current,percent,max
info="$(brightnessctl -m | head -n 1)"
current="$(printf '%s' "$info" | cut -d, -f3)"
maximum="$(printf '%s' "$info" | cut -d, -f5)"
[ -n "$current" ] && [ -n "$maximum" ] || exit 1

saved=""
applied=""
if [ -f "$STATE" ]; then
  read -r saved applied < "$STATE" || true
  if [ "$applied" != "$current" ]; then
    saved=""
  fi
fi

lower_to() {
  # Never brighten a panel that is already darker.
  [ "$current" -gt "$1" ] || return 0
  printf '%s %s\n' "${saved:-$current}" "$1" > "$STATE"
  brightnessctl -q set "$1"
}

case "$mode" in
  dim)
    lower_to $((maximum * DIM_PERCENT / 100))
    ;;
  off)
    hyprctl dispatch 'hl.dsp.dpms({ action = "on" })' >/dev/null || true
    lower_to 0
    ;;
  on)
    hyprctl dispatch 'hl.dsp.dpms({ action = "on" })' >/dev/null || true
    if [ -n "$saved" ]; then
      brightnessctl -q set "$saved"
    elif [ "$current" -le 0 ]; then
      brightnessctl -q set 50%
    fi
    rm -f "$STATE"
    ;;
esac
