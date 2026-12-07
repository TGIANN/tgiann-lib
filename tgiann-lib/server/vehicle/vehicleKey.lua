-- tgiann key types as ai-core key purposes (tgiann-hotwire gets the same calls through ai-core's adapter)
local aiCoreKeyPurposes = {
    giveKey = "purchase",       -- a new key item
    nonRemoveable = "temporary", -- a key fixed in the ignition
    garage = "garage",          -- the key goes back into the ignition when it was there at parking
}

---@param src number
---@param netId number
---@param keyType? "giveKey" | "nonRemoveable" | "garage"
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.GiveVehicleKey = function(src, netId, keyType)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    local plate = GetVehicleNumberPlateText(vehicle)
    if config.framework == "aicore" then
        if not DoesEntityExist(vehicle) then return end
        AiLib.vehicleKeys.give(src, vehicle, aiCoreKeyPurposes[keyType] or "temporary")
    elseif IsResourceStarted("qbx_vehiclekeys") then
        -- before qb-vehiclekeys, which qbx_vehiclekeys provides: its qb bridge takes a plate and keys every vehicle with it
        if DoesEntityExist(vehicle) then exports.qbx_vehiclekeys:GiveKeys(src, vehicle, true) end
    elseif IsResourceStarted("qb-vehiclekeys") then
        exports["qb-vehiclekeys"]:GiveKeys(src, plate)
    else
        TriggerClientEvent("tgiann-lib:client:giveVehicleKey", src, netId, keyType)
    end
end

RegisterNetEvent("tgiann-lib:server:giveVehicleKey")
AddEventHandler("tgiann-lib:server:giveVehicleKey", function(netId, keyType)
    tgiLib.GiveVehicleKey(source, netId, keyType)
end)
