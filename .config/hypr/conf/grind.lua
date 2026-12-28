-- Grind: open IDE windows for GRIND_PROJECTS across workspaces 3-10

local HOME = os.getenv("HOME")
local STATE_DIR = HOME .. "/.cache/hyprland-config"
local STATE_FILE = STATE_DIR .. "/grind-windows"
local MAP_FILE = STATE_DIR .. "/grind-map.txt"
local JSON_FILE = STATE_DIR .. "/grind-state.json"
local PROJECTS_FILE = HOME .. "/.config/fish/grind_projects.fish"

local FIRST_WS = 3
local LAST_WS = 10
local WAIT_TICKS = 80

local session = nil

local function sh_quote(value)
    return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function notify(msg, icon)
    icon = icon or "dialog-information"
    hl.exec_cmd(
        "notify-send -a Grind -r 42771 -t 4500 -u normal -i "
            .. icon
            .. " "
            .. sh_quote("Grind")
            .. " "
            .. sh_quote(msg)
    )
end

local function ensure_state_dir()
    local handle = io.popen('mkdir -p "' .. STATE_DIR .. '"')
    if handle then
        handle:close()
    end
end

local function command_exists(name)
    local handle = io.popen('command -v "' .. name .. '" 2>/dev/null')
    if not handle then
        return false
    end
    local out = handle:read("*l")
    handle:close()
    return out ~= nil and out ~= ""
end

local function dir_exists(path)
    local handle = io.open(path, "r")
    if handle then
        handle:close()
        return true
    end
    return false
end

local function read_projects()
    local projects = {}
    local f = io.open(PROJECTS_FILE, "r")
    if not f then
        return projects
    end
    for line in f:lines() do
        local path = line:match("^%s*(/[^%s]+)")
        if path then
            projects[#projects + 1] = path
        end
    end
    f:close()
    return projects
end

local function class_matches(win, class_name)
    if not win or not win.class then
        return false
    end
    return string.lower(win.class) == string.lower(class_name)
end

local function snapshot_addresses(ws, class_name)
    local seen = {}
    local windows = hl.get_workspace_windows(ws) or {}
    for _, win in ipairs(windows) do
        if class_matches(win, class_name) and win.address then
            seen[win.address] = true
        end
    end
    return seen
end

local function find_new_window(ws, class_name, before)
    local windows = hl.get_workspace_windows(ws) or {}
    for _, win in ipairs(windows) do
        if class_matches(win, class_name) and win.address and not before[win.address] then
            return win
        end
    end
    return nil
end

local function refresh_waybar()
    hl.exec_cmd("pkill -SIGUSR2 waybar")
    hl.exec_cmd(HOME .. "/.config/hypr/scripts/grind-panel.py --daemon")
end

-- Assigned below, after the window helpers it needs.
local write_state_json

local function save_state(addresses, mapping_lines)
    ensure_state_dir()
    local sf = io.open(STATE_FILE, "w")
    if sf then
        for _, addr in ipairs(addresses) do
            sf:write(addr .. "\n")
        end
        sf:close()
    end
    local mf = io.open(MAP_FILE, "w")
    if mf then
        for _, line in ipairs(mapping_lines) do
            mf:write(line .. "\n")
        end
        mf:close()
    end
    write_state_json(addresses, mapping_lines)
    refresh_waybar()
end

local function load_addresses()
    local addresses = {}
    local f = io.open(STATE_FILE, "r")
    if not f then
        return addresses
    end
    for line in f:lines() do
        if line ~= "" then
            addresses[#addresses + 1] = line
        end
    end
    f:close()
    return addresses
end

local function load_mapping()
    local lines = {}
    local f = io.open(MAP_FILE, "r")
    if not f then
        return lines
    end
    for line in f:lines() do
        if line ~= "" then
            lines[#lines + 1] = line
        end
    end
    f:close()
    return lines
end

local function finish_session()
    if not session then
        return
    end
    save_state(session.addresses, session.mapping)
    hl.dispatch(hl.dsp.focus({ workspace = session.return_ws }))
    if session.timer then
        session.timer:set_enabled(false)
    end
    if session.notes and #session.notes > 0 then
        notify(table.concat(session.notes, "\n"), "dialog-warning")
    end
    session = nil
end

local function launch_current()
    local ws = session.ws
    local index = ((ws - FIRST_WS) % #session.projects) + 1
    local project = session.projects[index]
    session.mapping[#session.mapping + 1] = ws .. "  " .. project
    session.ticks = 0
    session.before = snapshot_addresses(ws, session.class_name)

    if not dir_exists(project) then
        session.notes[#session.notes + 1] = "Missing: " .. project
        session.skip = true
        return
    end

    session.skip = false
    hl.dispatch(hl.dsp.focus({ workspace = ws }))
    hl.exec_cmd(session.executable .. ' --new-window "' .. project .. '"')
end

local function advance_or_finish()
    session.ws = session.ws + 1
    if session.ws > LAST_WS then
        finish_session()
        return
    end
    launch_current()
end

local function grind_tick()
    if not session then
        return
    end

    if session.skip then
        advance_or_finish()
        return
    end

    local found = find_new_window(session.ws, session.class_name, session.before or {})
    if found and found.address then
        session.addresses[#session.addresses + 1] = found.address
        advance_or_finish()
        return
    end

    session.ticks = session.ticks + 1
    if session.ticks < WAIT_TICKS then
        return
    end

    session.notes[#session.notes + 1] = "Timeout on workspace " .. session.ws
    advance_or_finish()
end

function grind_open(executable, class_name)
    if session then
        notify("Grind already running")
        return
    end

    if not command_exists(executable) then
        notify("Command not found: " .. executable)
        return
    end

    local projects = read_projects()
    if #projects == 0 then
        notify("GRIND_PROJECTS is empty")
        return
    end

    local current = hl.get_active_workspace()
    session = {
        executable = executable,
        class_name = class_name,
        projects = projects,
        return_ws = current and current.id or 1,
        ws = FIRST_WS,
        ticks = 0,
        addresses = {},
        mapping = {},
        notes = {},
        before = {},
        skip = false,
        timer = nil,
    }

    launch_current()
    session.timer = hl.timer(grind_tick, { timeout = 100, type = "repeat" })
end

function grind_close(class_name)
    local addresses = load_addresses()
    if #addresses == 0 then
        notify("No grind windows tracked")
        return
    end

    local remaining = {}
    local closed = {}
    for _, addr in ipairs(addresses) do
        local win = hl.get_window("address:" .. addr)
        if win and class_matches(win, class_name) then
            hl.dispatch(hl.dsp.window.close({ window = "address:" .. addr }))
            closed[addr] = true
        elseif win then
            remaining[#remaining + 1] = addr
        end
    end

    local mapping = {}
    if #remaining > 0 then
        mapping = load_mapping()
    end
    save_state(remaining, mapping)
end

local IDE_CLASSES = { "cursor", "antigravity-ide" }

local function basename(path)
    return path:match("([^/]+)$") or path
end

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function window_workspace_id(win)
    local ws = win and win.workspace
    if not ws then
        return nil
    end
    if type(ws) == "table" or type(ws) == "userdata" then
        return ws.id
    end
    return tonumber(ws)
end

local function is_ide_window(win)
    if not win or not win.class then
        return false
    end
    local class_name = string.lower(win.class)
    for _, ide in ipairs(IDE_CLASSES) do
        if class_name == ide then
            return true
        end
    end
    return false
end

local function split_title(title)
    local parts = {}
    for part in (tostring(title or "") .. " - "):gmatch("(.-)%s+%-%s+") do
        parts[#parts + 1] = trim(part)
    end
    return parts
end

local function extract_project_label(win)
    local title = win.title or ""
    local class_name = string.lower(win.class or "")
    local parts = split_title(title)

    if class_name == "antigravity-ide" then
        return parts[1] or trim(title)
    end

    if #parts >= 2 then
        return parts[#parts - 1]
    end
    return trim(title)
end

local function json_string(value)
    local escaped = tostring(value or ""):gsub('[%c"\\]', function(ch)
        if ch == '"' then
            return '\\"'
        elseif ch == "\\" then
            return "\\\\"
        elseif ch == "\n" then
            return "\\n"
        elseif ch == "\t" then
            return "\\t"
        end
        return string.format("\\u%04x", string.byte(ch))
    end)
    return '"' .. escaped .. '"'
end

local function mapping_by_workspace(mapping_lines)
    local by_ws = {}
    for _, line in ipairs(mapping_lines) do
        local ws, project = line:match("^(%d+)%s+(.+)$")
        if ws and not by_ws[tonumber(ws)] then
            by_ws[tonumber(ws)] = project
        end
    end
    return by_ws
end

-- desk reads this file; grind-map.txt and grind-windows stay for the panel and waybar.
write_state_json = function(addresses, mapping_lines)
    local by_ws = mapping_by_workspace(mapping_lines)
    local items = {}
    for _, addr in ipairs(addresses) do
        local win = hl.get_window("address:" .. addr)
        local ws = window_workspace_id(win) or 0
        local label = win and extract_project_label(win) or ""
        local project = by_ws[ws] or label
        local remote_host = label:match("%[SSH: ([^%]]+)%]")
        items[#items + 1] = "{"
            .. '"address":' .. json_string(addr)
            .. ',"ws":' .. tostring(ws)
            .. ',"class":' .. json_string(win and win.class or "")
            .. ',"project":' .. json_string(project)
            .. ',"label":' .. json_string(label)
            .. ',"remote_host":' .. (remote_host and json_string(remote_host) or "null")
            .. "}"
    end
    local body = '{"version":1,"updated_at":' .. tostring(os.time()) .. ',"windows":[' .. table.concat(items, ",") .. "]}\n"
    local tmp = JSON_FILE .. ".tmp"
    local f = io.open(tmp, "w")
    if not f then
        return
    end
    f:write(body)
    f:close()
    os.rename(tmp, JSON_FILE)
end

local function match_known_project(title, label, projects)
    local label_l = string.lower(label or "")
    local title_l = string.lower(title or "")
    local ranked = {}
    for _, path in ipairs(projects) do
        ranked[#ranked + 1] = path
    end
    table.sort(ranked, function(a, b)
        return #basename(a) > #basename(b)
    end)

    for _, path in ipairs(ranked) do
        local base = string.lower(basename(path))
        if base ~= "" and (label_l:find(base, 1, true) or title_l:find(string.lower(path), 1, true)) then
            return path
        end
    end
    return nil
end

function grind_detect()
    if session then
        notify("Grind already running")
        return
    end

    local projects = read_projects()
    local windows = hl.get_windows() or {}
    local found = {}

    for _, win in ipairs(windows) do
        if is_ide_window(win) and win.address then
            local label = extract_project_label(win)
            local project = match_known_project(win.title, label, projects) or label
            local ws = window_workspace_id(win) or 0
            found[#found + 1] = {
                ws = ws,
                project = project,
                address = win.address,
            }
        end
    end

    table.sort(found, function(a, b)
        if a.ws == b.ws then
            return tostring(a.project) < tostring(b.project)
        end
        return a.ws < b.ws
    end)

    local addresses = {}
    local mapping = {}
    for _, item in ipairs(found) do
        addresses[#addresses + 1] = item.address
        mapping[#mapping + 1] = item.ws .. "  " .. item.project
    end
    save_state(addresses, mapping)

    if #mapping == 0 then
        notify("No open IDE projects found", "dialog-warning")
        return
    end

    notify("Detected " .. #mapping .. " open project" .. (#mapping == 1 and "" or "s") .. "\n" .. table.concat(mapping, "\n"))
end

function grind_status()
    local f = io.open(MAP_FILE, "r")
    if not f then
        return ""
    end
    local text = f:read("*a") or ""
    f:close()
    return text
end
