-- Workspace helpers: swap and move-all

local TMP_WORKSPACE = 199

local function window_selector(win)
    return "address:" .. win.address
end

local function move_windows(from_ws, to_ws)
    local windows = hl.get_workspace_windows(from_ws) or {}
    for _, win in ipairs(windows) do
        if win and win.address then
            hl.dispatch(hl.dsp.window.move({
                workspace = to_ws,
                follow = false,
                window = window_selector(win),
            }))
        end
    end
end

function swap_workspaces(target)
    target = tonumber(target)
    local current = hl.get_active_workspace()
    if not target or not current or not current.id then
        return
    end
    if target == current.id then
        return
    end

    move_windows(target, TMP_WORKSPACE)
    move_windows(current.id, target)
    move_windows(TMP_WORKSPACE, current.id)
end

function move_workspace_windows(target)
    target = tonumber(target)
    local current = hl.get_active_workspace()
    if not target or not current or not current.id then
        return
    end
    if target == current.id then
        return
    end

    move_windows(current.id, target)
    hl.dispatch(hl.dsp.focus({ workspace = target }))
end

function toggle_workspace_float()
    local current = hl.get_active_workspace()
    if not current or not current.id then
        return
    end

    local windows = hl.get_workspace_windows(current.id) or {}
    local any_tiled = false
    for _, win in ipairs(windows) do
        if win and not win.floating then
            any_tiled = true
            break
        end
    end

    for _, win in ipairs(windows) do
        if win and win.address and win.floating ~= any_tiled then
            hl.dispatch(hl.dsp.window.float({
                action = "toggle",
                window = window_selector(win),
            }))
        end
    end
end

function kill_active_app()
    local win = hl.get_active_window()
    if not win or not win.pid then
        return
    end
    os.execute("kill " .. tostring(win.pid))
end
