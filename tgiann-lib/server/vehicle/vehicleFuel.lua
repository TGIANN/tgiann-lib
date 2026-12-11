---@param src number
---@param netId number
---@param level number 0-100
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.SetVehicleFuel = function(src, netId, level)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if config.framework == "aicore" then
        local fuel = tonumber(level)
        if fuel and DoesEntityExist(vehicle) then AiLib.fuel.set(vehicle, math.max(0.0, math.min(100.0, fuel + 0.0))) end
    elseif IsResourceStarted("ox_fuel") then
        Entity(vehicle).state:set("fuel", level, true)
    else
        TriggerClientEvent("tgiann-lib:client:setVehicleFuel", src, netId, level)
    end
end

local FUEL_WINDOW_MS, FUEL_WINDOW_MAX, FUEL_REACH, FUEL_MAX_WAITING = 2000, 10, 10.0, 2
local fuelWindows = {}
---@type table<number, number> source -> requests still waiting for their vehicle
local fuelWaiting = {}

-- a client sets the fuel of a vehicle it drives, refuels or just spawned: it owns the entity or stands next to it
RegisterNetEvent("tgiann-lib:server:setVehicleFuel")
AddEventHandler("tgiann-lib:server:setVehicleFuel", function(netId, level)
    local src = source
    if type(netId) ~= "number" or type(level) ~= "number" or level ~= level or level < 0 or level > 100 then return end

    local now = GetGameTimer()
    local window = fuelWindows[src]
    if not window or now - window.at > FUEL_WINDOW_MS then
        window = { at = now, count = 0 }
        fuelWindows[src] = window
    end
    window.count = window.count + 1
    if window.count > FUEL_WINDOW_MAX then return end

    -- a vehicle the client has just spawned reaches the server a moment later
    local waiting = fuelWaiting[src] or 0
    if waiting >= FUEL_MAX_WAITING then return end
    fuelWaiting[src] = waiting + 1
    local found, vehicle = pcall(lib.waitFor, function()
        local entity = NetworkGetEntityFromNetworkId(netId)
        if entity ~= 0 and DoesEntityExist(entity) then return entity end
    end, nil, 10000)
    if fuelWaiting[src] then fuelWaiting[src] = fuelWaiting[src] > 1 and fuelWaiting[src] - 1 or nil end
    if not found or GetEntityType(vehicle) ~= 2 then return end

    if NetworkGetEntityOwner(vehicle) ~= src and #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(vehicle)) > FUEL_REACH then return end
    tgiLib.SetVehicleFuel(src, netId, level)
end)

AddEventHandler("playerDropped", function()
    fuelWindows[source] = nil
    fuelWaiting[source] = nil
end)
