---Creates a networked object on the server
---@param _ any unused (the player it was once created for)
---@param modelHash number
---@param x number
---@param y number
---@param z number
---@return number netId
---@return number entity
tgiLib.CreateObject = function(_, modelHash, x, y, z)
    local entity = CreateObject(modelHash, x, y, z, true, true, false)
    local netId = lib.waitFor(function()
        if DoesEntityExist(entity) then return NetworkGetNetworkIdFromEntity(entity) end
    end, "object was not created", 2000)

    return netId, entity
end
