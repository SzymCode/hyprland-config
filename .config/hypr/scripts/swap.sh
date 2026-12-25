#!/bin/sh
# Thin wrapper: workspace swap lives in conf/swap.lua
TARGET="$1"
if [ -z "$TARGET" ]; then
    exit 0
fi
hyprctl eval "swap_workspaces(${TARGET})"
