---Whether another player is dead (asks the server)
---@param playerId integer server id
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.IsTargetDead = function(playerId)
    return lib.callback.await("tgiann-lib:isTargetDead", false, playerId)
end
