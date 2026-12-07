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

RegisterNetEvent("tgiann-lib:server:setVehicleFuel")
AddEventHandler("tgiann-lib:server:setVehicleFuel", function(netId, level)
    tgiLib.SetVehicleFuel(source, netId, level)
end)
