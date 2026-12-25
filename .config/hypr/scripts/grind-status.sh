#!/bin/sh
# Waybar custom module: grind session indicator. Details stay in the tooltip.
MAP="${HOME}/.cache/hyprland-config/grind-map.txt"
SOCK="${HOME}/.cache/hyprland-config/grind-panel.sock"
PANEL="${HOME}/.config/hypr/scripts/grind-panel.py"

python3 - "$MAP" <<'PY'
import json, os, sys

path = sys.argv[1]
icon = "\uf06d"  # Font Awesome fire

if os.path.isfile(path) and os.path.getsize(path) > 0:
    lines = [line.rstrip("\n") for line in open(path, encoding="utf-8") if line.strip()]
    print(json.dumps({
        "text": icon if lines else "",
        "tooltip": "\n".join(lines) if lines else "No grind session yet",
        "class": "active" if lines else "idle",
    }, ensure_ascii=False))
else:
    print(json.dumps({
        "text": "",
        "tooltip": "No grind session yet",
        "class": "idle",
    }))
PY

if [ -s "$MAP" ]; then
  "$PANEL" --daemon >/dev/null 2>&1 || true
elif [ -S "$SOCK" ]; then
  "$PANEL" --quit >/dev/null 2>&1 || true
fi
