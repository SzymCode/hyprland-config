#!/bin/sh
# Keep a single hypridle in this Hyprland session.
set -eu

LOCK="${XDG_RUNTIME_DIR:-/tmp}/hypridle-session.lock"
exec 9>"$LOCK"
flock -x 9

if [ "${1:-}" = "restart" ]; then
  killall hypridle >/dev/null 2>&1 || true
  sleep 0.2
fi

# Another starter such as ML4W autostart may race with this script.
sleep 0.2
pids="$(pidof hypridle || true)"
set -- $pids
if [ "$#" -gt 1 ]; then
  shift
  kill "$@" >/dev/null 2>&1 || true
elif [ "$#" -eq 0 ]; then
  hypridle >/dev/null 2>&1 9>&- &
fi
