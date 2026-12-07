-- Waits for a vehicle to actually be registered on the network before reading its netId (a
-- freshly CreateVehicle'd entity doesn't get one in the same tick); returns false on timeout
---@param vehicle number
---@return number|false
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.WaitForVehicleNetId = function(vehicle)
    local success, netId = pcall(lib.waitFor, function()
        local netId = NetworkGetNetworkIdFromEntity(vehicle)
        if netId ~= 0 and NetworkDoesEntityExistWithNetworkId(netId) then
            return netId
        end
    end, "", 5000)
    if not success then return false end
    return netId
end

---@param vehicle number
---@param keyType? "giveKey" | "nonRemoveable" | "garage"
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.GiveVehicleKey = function(vehicle, keyType)
    if config.framework == "aicore" then
        -- ai-core's key layer gives it through whichever key system runs (tgiann-hotwire included)
        local netId = tgiLib.WaitForVehicleNetId(vehicle)
        if not netId then return end
        TriggerServerEvent("tgiann-lib:server:giveVehicleKey", netId, keyType)
    elseif IsResourceStarted("tgiann-hotwire") then
        if keyType == "giveKey" then
            exports["tgiann-hotwire"]:GiveKeyVehicle(vehicle, true)
        elseif keyType == "nonRemoveable" then
            exports["tgiann-hotwire"]:SetNonRemoveableIgnition(vehicle, true)
        elseif keyType == "garage" then
            exports["tgiann-hotwire"]:CheckKeyInIgnitionWhenSpawn(vehicle)
        end
    elseif IsResourceStarted("qb-vehiclekeys") or IsResourceStarted("qbx_vehiclekeys") then
        local netId = tgiLib.WaitForVehicleNetId(vehicle)
        if not netId then return end
        TriggerServerEvent("tgiann-lib:server:giveVehicleKey", netId)
    else
        local plate = GetVehicleNumberPlateText(vehicle)
        TriggerEvent("vehiclekeys:client:SetOwner", plate)
        TriggerEvent("x-hotwire:give-keys", vehicle)
        TriggerEvent('tgiann-hotwire:give-keys-with-carid', vehicle)
    end
end

RegisterNetEvent("tgiann-lib:client:giveVehicleKey")
AddEventHandler("tgiann-lib:client:giveVehicleKey", function(netId, keyType)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    tgiLib.GiveVehicleKey(vehicle, keyType)
end)
