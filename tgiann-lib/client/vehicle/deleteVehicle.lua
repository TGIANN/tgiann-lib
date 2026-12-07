---Deletes a vehicle; a networked one is deleted by the server
---@param vehicle integer
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.deleteVehicle = function(vehicle)
    if not DoesEntityExist(vehicle) then return end
    if NetworkGetEntityIsNetworked(vehicle) then
        local netId = NetworkGetNetworkIdFromEntity(vehicle)
        if NetworkDoesEntityExistWithNetworkId(netId) then
            return TriggerServerEvent("tgiann-lib:deleteVehicle", netId)
        end
    end

    SetEntityAsMissionEntity(vehicle, true, true)
    DeleteVehicle(vehicle)
end
