-- Server side of the anim report (client/animHook.lua): clients cannot write replicated
-- state bags, so the hook sends its report here and the server sets the player statebag
-- "tgiannAnim" ({ d = dict, c = clip, f = flag } | { s = scenarioName } | false).

-- anti spam, legit reports never come close to this
local reportLimit = PlayerRateLimit:new(15, 1000)

---@param data table|false
---@return table|false|nil nil = invalid payload
local function sanitize(data)
    if data == false then return false end
    if type(data) ~= "table" then return nil end
    if type(data.s) == "string" then
        if #data.s > 64 then return nil end
        return { s = data.s }
    end
    if type(data.d) == "string" and type(data.c) == "string" then
        if #data.d > 128 or #data.c > 128 then return nil end
        return { d = data.d, c = data.c, f = tonumber(data.f) or 0 }
    end
    return nil
end

---@param a any
---@param b any
---@return boolean
local function sameReport(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    return a.d == b.d and a.c == b.c and a.s == b.s and a.f == b.f
end

RegisterNetEvent("tgiann-lib:animReport", function(data)
    local src = source
    if not reportLimit:take(src) then return end

    local clean = sanitize(data)
    if clean == nil then return end
    local ply = Player(src)
    if sameReport(ply.state.tgiannAnim, clean) then return end
    ply.state:set("tgiannAnim", clean, true)
end)

AddEventHandler("playerDropped", function()
    reportLimit:forget(source)
end)
