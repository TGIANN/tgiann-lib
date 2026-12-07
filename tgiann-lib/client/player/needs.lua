-- client: hunger / thirst of this player on every framework, in the framework's own scale
-- (ESX esx_status up to 1000000, QBCore / Qbox / ai-core up to 100)

---Adds hunger / thirst to this player (a bite, a sip)
---@param needs { hunger?: number, thirst?: number }
function tgiLib.AddNeeds(needs)
    if config.framework == "aicore" then
        -- ai-core keeps the needs on the server (clamped there)
        return TriggerServerEvent("tgiann-lib:server:addNeeds", needs)
    end
    for name, amount in pairs(needs) do
        if (name == "hunger" or name == "thirst") and type(amount) == "number" and amount ~= 0 then
            if config.framework == "esx" then
                TriggerEvent("esx_status:add", name, math.floor(amount))
            elseif config.framework == "qb" then
                local eventName = name == "hunger" and "consumables:server:addHunger" or "consumables:server:addThirst"
                if config.qbx then
                    -- qbx_core adds the sent value
                    TriggerServerEvent(eventName, amount)
                else
                    -- qb-core sets the sent value
                    local current = tonumber(tgiLib.core.Functions.GetPlayerData().metadata[name]) or 0
                    TriggerServerEvent(eventName, math.min(100, current + amount))
                end
            end
        end
    end
end
