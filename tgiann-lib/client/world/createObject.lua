---Creates an object after loading its model
---@param modelHash number|string
---@param x number
---@param y number
---@param z number
---@param isNetwork boolean
---@param netMissionEntity boolean
---@return number object 0 when the model does not exist
---@return number? netId when netMissionEntity is true
tgiLib.CreateObject = function(modelHash, x, y, z, isNetwork, netMissionEntity)
    if not IsModelValid(modelHash) and not IsModelInCdimage(modelHash) then
        lib.print.error(("%s attempted to create an object of the invalid model '%s'"):format(GetInvokingResource() or cache.resource, modelHash))
        return 0, nil
    end
    lib.requestModel(modelHash)
    local object = CreateObject(modelHash, x, y, z, isNetwork, netMissionEntity, false)
    SetModelAsNoLongerNeeded(modelHash)
    return object, netMissionEntity and NetworkGetNetworkIdFromEntity(object) or nil
end
