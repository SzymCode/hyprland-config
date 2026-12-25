#!/bin/bash
clear
cat <<'BANNER'
   ___          __
  / _ \___ ___ / /____  _______
 / , _/ -_|_-</ __/ _ \/ __/ -_)
/_/|_|\__/___/\__/\___/_/  \__/

BANNER
echo "You can restore to the default variations."
echo "PLEASE NOTE: You can reactivate to a customized variation or selection in the settings script."
echo "Your customized variation will not be overwritten or deleted."

confirm() {
    if command -v gum >/dev/null 2>&1; then
        gum confirm "$1"
        return $?
    fi
    printf "%s [y/N]: " "$1"
    read -r answer
    [ "$answer" = "y" ] || [ "$answer" = "Y" ]
}

if confirm "Do you want to restore all variations to the default values?"; then
    echo

    printf '%s\n' 'local name = "default.lua"' 'load_variant(name,"keybindings")' >~/.config/hypr/conf/keybinding.lua
    echo "Hyprland keybinding.lua restored!"

    printf '%s\n' 'local name = "default.lua"' 'load_variant(name, "environments")' >~/.config/hypr/conf/environment.lua
    echo "Hyprland environment.lua restored!"

    printf '%s\n' 'local name = "default.lua"' 'load_variant(name,"windowrules")' >~/.config/hypr/conf/windowrule.lua
    echo "Hyprland windowrule.lua restored!"

    printf '%s\n' 'local name = "default.lua"' 'load_variant(name, "animations")' >~/.config/hypr/conf/animation.lua
    echo "Hyprland animation.lua restored!"

    printf '%s\n' 'local name = "rounding-all-blur.lua"' 'load_variant(name, "decorations")' >~/.config/hypr/conf/decoration.lua
    echo "Hyprland decoration.lua restored!"

    printf '%s\n' 'local name = "default.lua"' 'load_variant(name, "windows")' >~/.config/hypr/conf/window.lua
    echo "Hyprland window.lua restored!"

    printf '%s\n' 'local name = "default.lua"' 'load_variant(name, "monitors")' >~/.config/hypr/conf/monitor.lua
    echo "Hyprland monitor.lua restored!"

    echo
    echo ":: Restore done!"
else
    echo ":: Restore canceled!"
    exit
fi
