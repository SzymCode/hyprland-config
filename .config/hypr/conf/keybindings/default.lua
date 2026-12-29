-- -----------------------------------------------------
-- Key bindings
-- name: "Default"
-- -----------------------------------------------------

local mainMod = "SUPER"
local HYPRSCRIPTS = os.getenv("HOME") .. "/.config/hypr/scripts"
local SCRIPTS = os.getenv("HOME") .. "/.config/ml4w/scripts"

local function zoom_by(delta)
    local current = hl.get_config("cursor.zoom_factor") or 1
    local next_zoom = current + delta
    if next_zoom < 1 then
        next_zoom = 1
    end
    hl.config({ cursor = { zoom_factor = next_zoom } })
end

local function show_config_errors()
    local handle = io.popen("hyprctl configerrors")
    local errs = ""
    if handle then
        errs = handle:read("*a") or ""
        handle:close()
    end
    errs = errs:gsub("^%s+", ""):gsub("%s+$", "")
    if errs == "" then
        hl.notification.create({ text = "No config errors", timeout = 3000 })
    else
        hl.notification.create({ text = errs, timeout = 8000 })
    end
end

-- Applications
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd("~/.config/ml4w/settings/terminal.sh"), { description = "Open the terminal" })

local function toggle_scratch()
    local windows = hl.get_windows() or {}
    local found = false
    for _, win in ipairs(windows) do
        if win.class == "desk-scratch" then
            found = true
            break
        end
    end
    if not found then
        hl.exec_cmd(HYPRSCRIPTS .. "/scratch-terminal.sh")
    end
    hl.dispatch(hl.dsp.workspace.toggle_special("scratch"))
end

hl.bind(mainMod .. " + SHIFT + RETURN", toggle_scratch, { description = "Toggle scratchpad terminal" })
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("~/.config/ml4w/settings/browser.sh"), { description = "Open the browser" })
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("nautilus"), { description = "Open the filemanager" })
hl.bind(mainMod .. " + CTRL + E", hl.dsp.exec_cmd("~/.config/ml4w/settings/emojipicker.sh"), { description = "Open the emoji picker" })
hl.bind(mainMod .. " + CTRL + C", hl.dsp.exec_cmd("~/.config/ml4w/settings/calculator.sh"), { description = "Open the calculator" })

-- Display
hl.bind(mainMod .. " + SHIFT + mouse_down", function() zoom_by(0.5) end, { description = "Increase display zoom" })
hl.bind(mainMod .. " + SHIFT + mouse_up", function() zoom_by(-0.5) end, { description = "Decrease display zoom" })
hl.bind(mainMod .. " + SHIFT + Z", function() hl.config({ cursor = { zoom_factor = 1 } }) end, { description = "Reset display zoom" })

-- Windows
hl.bind(mainMod .. " + Q", hl.dsp.window.close(), { description = "Kill active window" })
hl.bind(mainMod .. " + SHIFT + Q", kill_active_app, { description = "Quit active window and all open instances" })
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Set active window to fullscreen" })
hl.bind(mainMod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized" }), { description = "Maximize Window" })
hl.bind(mainMod .. " + SHIFT + T", toggle_workspace_float, { description = "Toggle all windows into floating mode" })
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"), { description = "Toggle split" })
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }), { description = "Move focus left" })
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }), { description = "Move focus right" })
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }), { description = "Move focus up" })
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }), { description = "Move focus down" })
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Move window with the mouse" })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize window with the mouse" })
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.resize({ x = 100, y = 0, relative = true }), { description = "Increase window width with keyboard" })
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.resize({ x = -100, y = 0, relative = true }), { description = "Reduce window width with keyboard" })
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.window.resize({ x = 0, y = 100, relative = true }), { description = "Increase window height with keyboard" })
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.window.resize({ x = 0, y = -100, relative = true }), { description = "Reduce window height with keyboard" })
hl.bind(mainMod .. " + G", hl.dsp.group.toggle(), { description = "Toggle window group" })
hl.bind(mainMod .. " + K", hl.dsp.layout("swapsplit"), { description = "Swapsplit" })
hl.bind(mainMod .. " + ALT + left", hl.dsp.window.swap({ direction = "l" }), { description = "Swap tiled window left" })
hl.bind(mainMod .. " + ALT + right", hl.dsp.window.swap({ direction = "r" }), { description = "Swap tiled window right" })
hl.bind(mainMod .. " + ALT + up", hl.dsp.window.swap({ direction = "u" }), { description = "Swap tiled window up" })
hl.bind(mainMod .. " + ALT + down", hl.dsp.window.swap({ direction = "d" }), { description = "Swap tiled window down" })
local function grind_panel_focused()
    local win = hl.get_active_window()
    if win == nil then
        return false
    end
    local class_name = win.class or ""
    return class_name == "grind-panel" or class_name == "com.szymcode.grind-panel"
end

hl.bind("ALT + Tab", function()
    if grind_panel_focused() then
        hl.dispatch(hl.dsp.pass({ window = "activewindow" }))
        return
    end
    hl.dispatch(hl.dsp.window.cycle_next())
end, { repeating = true, description = "Cycle between windows" })
hl.bind("ALT + SHIFT + Tab", function()
    if grind_panel_focused() then
        hl.dispatch(hl.dsp.pass({ window = "activewindow" }))
        return
    end
    hl.dispatch(hl.dsp.window.cycle_next({ prev = true }))
end, { repeating = true, description = "Cycle windows backwards" })

-- Actions
hl.bind(mainMod .. " + CTRL + R", hl.dsp.exec_cmd("hyprctl reload"), { description = "Reload Hyprland configuration" })
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/toggle-animations.sh"), { description = "Toggle animations" })
hl.bind(mainMod .. " + CTRL + Q", hl.dsp.exec_cmd("~/.config/ml4w/scripts/wlogout.sh"), { description = "Start wlogout" })
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/waypaper.sh --random"), { description = "Change the wallpaper" })
hl.bind(mainMod .. " + CTRL + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/waypaper.sh"), { description = "Open wallpaper selector" })
hl.bind(mainMod .. " + ALT + W", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/wallpaper-automation.sh"), { description = "Start random wallpaper script" })
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("~/.config/hypr/scripts/launcher.sh"), { description = "Open application launcher" })
hl.bind(mainMod .. " + CTRL + K", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/keybindings.sh"), { description = "Show keybindings" })
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd("~/.config/waybar/launch.sh"), { description = "Reload waybar" })
hl.bind(mainMod .. " + CTRL + B", hl.dsp.exec_cmd("~/.config/waybar/toggle.sh"), { description = "Toggle waybar" })
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/loadconfig.sh"), { description = "Reload hyprland config" })
hl.bind(mainMod .. " + SHIFT + D", show_config_errors, { description = "Show Hyprland config errors" })
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd(SCRIPTS .. "/cliphist.sh"), { description = "Open clipboard manager" })
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }), { description = "Toggle floating" })
hl.bind(mainMod .. " + CTRL + T", hl.dsp.exec_cmd("~/.config/waybar/themeswitcher.sh"), { description = "Open waybar theme switcher" })
hl.bind(mainMod .. " + CTRL + S", hl.dsp.exec_cmd("flatpak run com.ml4w.settings"), { description = "Open ML4W Dotfiles Settings app" })
hl.bind(mainMod .. " + ALT + G", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/gamemode.sh"), { description = "Toggle game mode" })
hl.bind(mainMod .. " + CTRL + L", hl.dsp.exec_cmd("~/.config/hypr/scripts/power.sh lock"), { description = "Lock screen" })
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/hyprshade.sh"), { description = "Toggle Hyprshade" })
hl.bind("switch:on:Lid Switch", function()
    hl.exec_cmd("sh -c 'pidof hyprlock >/dev/null || hyprlock'")
    hl.exec_cmd("~/.config/hypr/scripts/panel-blank.sh off")
end, { locked = true, description = "Lock screen and blank the display when the lid closes" })
hl.bind("switch:off:Lid Switch", function()
    hl.exec_cmd("~/.config/hypr/scripts/panel-blank.sh on")
end, { locked = true, description = "Restore the display when the lid opens" })
hl.bind("CTRL + Tab", hl.dsp.exec_cmd("~/.config/ml4w/scripts/focus.sh"), { description = "Open Select Window Menu" })
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd("~/.config/ml4w/themes/themes.sh"), { description = "Open Select Window Menu" })

-- Sidepad (SUPER+S is flameshot)
hl.bind(mainMod .. " + CTRL + right", hl.dsp.exec_cmd("~/.config/ml4w/scripts/sidepad.sh"), { description = "Open Sidepad" })
hl.bind(mainMod .. " + CTRL + left", hl.dsp.exec_cmd("~/.config/ml4w/scripts/sidepad.sh --hide"), { description = "Close Sidepad" })
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/ml4w/scripts/sidepad.sh --select"), { description = "Select Sidepad" })

-- Grind
hl.bind(mainMod .. " + ALT + C", function() grind_open("cursor", "cursor") end, { description = "Grind Cursor projects" })
hl.bind(mainMod .. " + ALT + A", function() grind_open("antigravity-ide", "antigravity-ide") end, { description = "Grind Antigravity projects" })
hl.bind(mainMod .. " + ALT + SHIFT + C", function() grind_close("cursor") end, { description = "Close grind Cursor windows" })
hl.bind(mainMod .. " + ALT + SHIFT + A", function() grind_close("antigravity-ide") end, { description = "Close grind Antigravity windows" })
hl.bind(mainMod .. " + code:49", hl.dsp.exec_cmd(HYPRSCRIPTS .. "/grind-panel.py"), { description = "Open grind panel" })

-- Workspaces
for i = 1, 10 do
    local key = i % 10 -- 10 -> 0
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }), { description = "Open workspace " .. i })
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), { description = "Move active window to workspace " .. i })
    hl.bind(mainMod .. " + CTRL + " .. key, function() move_workspace_windows(i) end, { description = "Move all windows to workspace " .. i })
    hl.bind(mainMod .. " + CTRL + SHIFT + " .. key, function() swap_workspaces(i) end, { description = "Swap workspace " .. i })
end

hl.bind(mainMod .. " + minus", hl.dsp.focus({ workspace = 11 }), { description = "Open workspace 11" })
hl.bind(mainMod .. " + equal", hl.dsp.focus({ workspace = 12 }), { description = "Open workspace 12" })
hl.bind(mainMod .. " + bracketleft", hl.dsp.focus({ workspace = 13 }), { description = "Open workspace 13" })
hl.bind(mainMod .. " + bracketright", hl.dsp.focus({ workspace = 14 }), { description = "Open workspace 14" })

hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.window.move({ workspace = 11 }), { description = "Move active window to workspace 11" })
hl.bind(mainMod .. " + SHIFT + equal", hl.dsp.window.move({ workspace = 12 }), { description = "Move active window to workspace 12" })
hl.bind(mainMod .. " + SHIFT + bracketleft", hl.dsp.window.move({ workspace = 13 }), { description = "Move active window to workspace 13" })
hl.bind(mainMod .. " + SHIFT + bracketright", hl.dsp.window.move({ workspace = 14 }), { description = "Move active window to workspace 14" })

hl.bind(mainMod .. " + CTRL + minus", function() move_workspace_windows(11) end, { description = "Move all windows to workspace 11" })
hl.bind(mainMod .. " + CTRL + equal", function() move_workspace_windows(12) end, { description = "Move all windows to workspace 12" })
hl.bind(mainMod .. " + CTRL + bracketleft", function() move_workspace_windows(13) end, { description = "Move all windows to workspace 13" })
hl.bind(mainMod .. " + CTRL + bracketright", function() move_workspace_windows(14) end, { description = "Move all windows to workspace 14" })

hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "m+1" }), { description = "Open next workspace" })
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.focus({ workspace = "m-1" }), { description = "Open previous workspace" })

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Open next workspace" })
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }), { description = "Open previous workspace" })
hl.bind("mouse:275", hl.dsp.focus({ workspace = "e-1" }), { description = "Mouse BTN_SIDE - previous workspace" })
hl.bind("mouse:276", hl.dsp.focus({ workspace = "e+1" }), { description = "Mouse BTN_EXTRA - next workspace" })
hl.bind(mainMod .. " + CTRL + down", hl.dsp.focus({ workspace = "empty" }), { description = "Open the next empty workspace" })

-- Fn keys
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -q s +10%"), { description = "Increase brightness by 10%" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -q s 10%-"), { description = "Reduce brightness by 10%" })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Increase volume by 5%" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true, description = "Reduce volume by 5%" })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("pactl set-sink-mute @DEFAULT_SINK@ toggle"), { description = "Toggle mute" })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { description = "Audio play pause" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl pause"), { description = "Audio pause" })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { description = "Audio next" })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { description = "Audio previous" })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("pactl set-source-mute @DEFAULT_SOURCE@ toggle"), { description = "Toggle microphone" })
hl.bind("XF86Calculator", hl.dsp.exec_cmd("~/.config/ml4w/settings/calculator.sh"), { description = "Open calculator" })
hl.bind("XF86ScreenSaver", hl.dsp.exec_cmd("hyprlock"), { description = "Open screenlock" })
hl.bind("XF86Tools", hl.dsp.exec_cmd("flatpak run com.ml4w.settings"), { description = "Open ML4W Dotfiles Settings app" })

hl.bind("code:238", hl.dsp.exec_cmd("brightnessctl -d smc::kbd_backlight s +10"))
hl.bind("code:237", hl.dsp.exec_cmd("brightnessctl -d smc::kbd_backlight s 10-"))

hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("kitty"), { description = "Open kitty" })
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("cursor"), { description = "Open Cursor" })
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("hyprpicker"), { description = "Pick a color" })
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("flameshot gui"), { description = "Screenshot" })
hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd("flameshot gui"), { description = "Screenshot" })
