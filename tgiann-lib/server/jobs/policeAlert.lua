-- server: client tgiLib.PoliceAlert on ai-core, sent through ai-core's dispatch layer
if config.framework ~= "aicore" then return end

local ALERT_COOLDOWN_MS = 2000
local alertCooldown = PlayerCooldown:new(ALERT_COOLDOWN_MS)

---@param list any
---@return string[]|nil
local function textList(list)
    if type(list) ~= "table" then return nil end
    local out = {}
    for i = 1, math.min(#list, 10) do
        if type(list[i]) == "string" then out[#out + 1] = list[i] end
    end
    return #out > 0 and out or nil
end

---"fas fa-gun" / "fa-gun" / "gun" -> "gun" (ai-core takes Font Awesome solid names without fa-)
---@param icon any
---@return string|nil
local function iconName(icon)
    if type(icon) ~= "string" then return nil end
    return icon:match("fa%-([%w%-]+)%s*$") or icon:match("^[%w%-]+$")
end

---@param custom any
---@return string|nil
local function customLines(custom)
    if type(custom) ~= "table" then return nil end
    local lines = {}
    for i = 1, math.min(#custom, 5) do
        local line = custom[i]
        if type(line) == "table" and type(line.labelLeft) == "string" and type(line.labelRight) == "string" then
            lines[#lines + 1] = ("%s: %s"):format(line.labelLeft, line.labelRight)
        end
    end
    return #lines > 0 and table.concat(lines, " | ") or nil
end

RegisterNetEvent("tgiann-lib:server:policeAlert")
AddEventHandler("tgiann-lib:server:policeAlert", function(data)
    local src = source
    if type(data) ~= "table" or type(data.label) ~= "string" then return end
    if not alertCooldown:take(src) then return end

    local coords = data.coords
    AiLib.dispatch.alert({
        code = type(data.code) == "string" and data.code or nil,
        title = data.label,
        message = customLines(data.custom),
        coords = (type(coords) == "vector3" or type(coords) == "table") and tonumber(coords.x) and tonumber(coords.y) and tonumber(coords.z)
            and { x = coords.x + 0.0, y = coords.y + 0.0, z = coords.z + 0.0 } or nil,
        jobs = textList(data.jobs) or config.policeJobs,
        source = src,
        blip = tonumber(data.blip) and { sprite = tonumber(data.blip) } or nil,
        duration = tonumber(data.duration),
        icon = iconName(data.icon),
        priority = data.bgAnimate and "high" or "normal",
    })
end)

AddEventHandler("playerDropped", function()
    alertCooldown:forget(source)
end)
