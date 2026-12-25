-- On battery: drop blur if it was enabled. On AC: restore only what we changed.

local function ac_online()
    local names = { "AC", "ACAD", "ADP1", "ADP0", "AC0" }
    for _, name in ipairs(names) do
        local f = io.open("/sys/class/power_supply/" .. name .. "/online", "r")
        if f then
            local value = f:read("*l")
            f:close()
            return value == "1"
        end
    end
    return true
end

local last_ac = nil
local disabled_by_power = false

local function blur_enabled()
    local value = hl.get_config("decoration.blur.enabled")
    return value == true or value == 1
end

local function apply_power_profile()
    local online = ac_online()
    if last_ac == online then
        return
    end
    last_ac = online

    if online then
        if disabled_by_power then
            hl.config({ decoration = { blur = { enabled = true } } })
            disabled_by_power = false
        end
        return
    end

    if blur_enabled() then
        hl.config({ decoration = { blur = { enabled = false } } })
        disabled_by_power = true
    end
end

apply_power_profile()

hl.timer(apply_power_profile, { timeout = 15000, type = "repeat" })
