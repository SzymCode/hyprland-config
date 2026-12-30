#!/bin/sh
# Lid switch: lock and blank on close, restore on open.
# In desk's unlocked remote mode the session stays unlocked so /ss keeps working.
set -eu

SCRIPTS="${HOME}/.config/hypr/scripts"

case "${1:-}" in
  close)
    if ! systemctl --user -q is-active desk-remote-unlocked.service; then
      pidof hyprlock >/dev/null || hyprlock >/dev/null 2>&1 &
    fi
    "$SCRIPTS/panel-blank.sh" off
    ;;
  open)
    "$SCRIPTS/panel-blank.sh" on
    ;;
  *)
    echo "usage: lid.sh close|open" >&2
    exit 2
    ;;
esac
