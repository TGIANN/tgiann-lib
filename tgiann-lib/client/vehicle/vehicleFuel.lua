---@param vehicle number
---@param level number 0-100
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.SetVehicleFuel = function(vehicle, level)
    if config.framework == "aicore" then
        -- ai-core's fuel layer keeps the "fuel" bag for whichever fuel script runs
        local netId = tgiLib.WaitForVehicleNetId(vehicle)
        if netId then TriggerServerEvent("tgiann-lib:server:setVehicleFuel", netId, level) end
    elseif IsResourceStarted("ox_fuel") then
        Entity(vehicle).state:set("fuel", level, true)
    elseif IsResourceStarted("LegacyFuel") then
        exports["LegacyFuel"]:SetFuel(vehicle, level)
    elseif IsResourceStarted("ps-fuel") then
        exports["ps-fuel"]:SetFuel(vehicle, level)
    elseif IsResourceStarted("cdn-fuel") then
        exports["cdn-fuel"]:SetFuel(vehicle, level)
    elseif IsResourceStarted("lj-fuel") then
        exports["lj-fuel"]:SetFuel(vehicle, level)
    elseif IsResourceStarted("lc_fuel") then
        exports["lc_fuel"]:SetFuel(vehicle, level)
    else
        SetVehicleFuelLevel(vehicle, level + 0.0)
    end
end

RegisterNetEvent("tgiann-lib:client:setVehicleFuel")
AddEventHandler("tgiann-lib:client:setVehicleFuel", function(netId, level)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    tgiLib.SetVehicleFuel(vehicle, level)
end)
