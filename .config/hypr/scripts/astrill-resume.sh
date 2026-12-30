#!/bin/sh
# Ask a running Astrill to reconnect after the computer wakes up.
# Replaces the packaged system unit, which runs without access to the display.
# Astrill stays off if it was not running before sleep.

gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1 |
while read -r line; do
  case "$line" in
    *"PrepareForSleep (false"*)
      pgrep -u "$(id -u)" -x astrill >/dev/null || continue
      # Give Wi-Fi a moment to come back.
      timeout 30 nm-online -q || true
      echo "resumed, asking Astrill to reconnect"
      timeout 60 /opt/astrill/astrill /reconnect || echo "astrill /reconnect exited with $?"
      ;;
  esac
done
