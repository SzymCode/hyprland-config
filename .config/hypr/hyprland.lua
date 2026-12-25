-- Hyprland Lua entrypoint (channel: lua, Hyprland >= 0.55)
-- Works with ML4W files already present in ~/.config/hypr.

require("functions")

require("monitors")
require("conf.monitor")

require("input")
require("gestures")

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

pcall(require, "hyprland-gui")

require("conf.power")

local custom = os.getenv("HOME") .. "/.config/hypr/custom.lua"
local f = io.open(custom, "r")
if f then
    f:close()
    require("custom")
end
