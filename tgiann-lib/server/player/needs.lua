-- server: hunger / thirst of a loaded player on every framework, in the framework's own scale
-- (ESX esx_status up to 1000000, QBCore / Qbox / ai-core up to 100)

local NEEDS = { hunger = true, thirst = true }

---Adds hunger / thirst to a player
---@param src integer
---@param needs { hunger?: number, thirst?: number }
function tgiLib.AddNeeds(src, needs)
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return end
    for name, amount in pairs(needs) do
        if NEEDS[name] and type(amount) == "number" and amount ~= 0 then
            if config.framework == "aicore" then
                AiLib.needs.add(src, name, amount)
            elseif config.framework == "qb" then
                local current = tonumber(xPlayer.PlayerData.metadata[name]) or 0
                xPlayer.Functions.SetMetaData(name, math.max(0, math.min(100, current + amount)))
            elseif config.framework == "esx" then
                TriggerClientEvent("esx_status:add", src, name, math.floor(amount))
            end
        end
    end
    if config.framework == "qb" then
        TriggerClientEvent("hud:client:UpdateNeeds", src, xPlayer.PlayerData.metadata.hunger, xPlayer.PlayerData.metadata.thirst)
    end
end

-- ai-core: tgiLib.AddNeeds on the client (a bite, a sip) comes here; each need is clamped to 0-100 and a player sends
-- at most one every 500 ms
local needsCooldown = PlayerCooldown:new(500)
RegisterNetEvent("tgiann-lib:server:addNeeds", function(needs)
    local src = source
    if config.framework ~= "aicore" or type(needs) ~= "table" then return end
    if not needsCooldown:take(src) then return end
    local clamped = {}
    for name in pairs(NEEDS) do
        local amount = tonumber(needs[name])
        if amount then clamped[name] = math.max(0, math.min(100, amount)) end
    end
    tgiLib.AddNeeds(src, clamped)
end)
AddEventHandler("playerDropped", function() needsCooldown:forget(source) end)
