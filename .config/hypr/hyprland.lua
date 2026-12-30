-- Hyprland Lua entrypoint (channel: lua, Hyprland >= 0.55)
-- Works with ML4W files already present in ~/.config/hypr.

require("functions")

require("monitors")
require("conf.monitor")

require("input")
local input_devices = os.getenv("HOME") .. "/.config/hypr/input-devices.lua"
local input_devices_file = io.open(input_devices, "r")
if input_devices_file then
    input_devices_file:close()
    require("input-devices")
end
require("gestures")

-- GTK 4.24+ claims ext-background-effect and turns compositor blur off.
-- Set this before autostart so newly launched GTK apps keep Hyprland blur.
hl.env("GDK_WAYLAND_DISABLE", "ext_background_effect_manager_v1")

pcall(require, "conf.autostart")
pcall(require, "colors")

pcall(require, "conf.environment")
pcall(require, "conf.window")
require("conf.decoration")
require("conf.layout")
pcall(require, "conf.workspace")
pcall(require, "conf.misc")
require("conf.swap")
require("conf.grind")
require("conf.keybinding")
require("conf.windowrule")
require("conf.animation")
pcall(require, "conf.ml4w")
require("conf.look")

pcall(require, "hyprland-gui")

local custom = os.getenv("HOME") .. "/.config/hypr/custom.lua"
local f = io.open(custom, "r")
if f then
    f:close()
    require("custom")
end

-- Start hypridle with the session even when ML4W autostart is customized.
hl.exec_cmd("~/.config/hypr/scripts/hypridle-session.sh")

-- These start once per session; later config loads leave them running.
hl.exec_cmd("~/.config/hypr/scripts/night.sh start")
hl.exec_cmd("~/.config/hypr/scripts/session.py daemon")
hl.exec_cmd("~/.config/hypr/scripts/ram-watch.sh")

-- hypridle reads hypridle.conf at start; reload must restart it.
hl.on("config.reloaded", function()
    hl.exec_cmd("~/.config/hypr/scripts/hypridle-session.sh restart")
end)
