---Deletes an object; a networked one is deleted by the server
---@param object integer
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.deleteObject = function(object)
    if not DoesEntityExist(object) then return end
    if NetworkGetEntityIsNetworked(object) then
        local netId = NetworkGetNetworkIdFromEntity(object)
        if NetworkDoesEntityExistWithNetworkId(netId) then
            return TriggerServerEvent("tgiann-lib:deleteObject", netId)
        end
    end

    SetEntityAsMissionEntity(object, false, true)
    DeleteObject(object)
end
