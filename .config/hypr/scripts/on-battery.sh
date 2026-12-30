#!/bin/sh
# Exit 0 only when no charger is connected and the laptop battery is in use.
set -eu

battery=1
for supply in /sys/class/power_supply/*; do
  [ -r "$supply/type" ] || continue
  case "$(cat "$supply/type")" in
    Mains|USB*)
      [ "$(cat "$supply/online" 2>/dev/null || echo 0)" != 1 ] || exit 1
      ;;
    Battery)
      # Mice and headsets report scope "Device".
      [ "$(cat "$supply/scope" 2>/dev/null || true)" = Device ] || battery=0
      ;;
  esac
done
exit "$battery"
