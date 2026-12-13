---Whether a player is dead
---@param playerId integer server id
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.IsTargetDead = function(playerId)
    if type(playerId) ~= "number" or not GetPlayerName(playerId) then return false end
    -- ai-core's medical layer answers for whichever death script runs
    if config.framework == "aicore" then return AiLib.medical.isDead(playerId) == true end
    if config.framework == "esx" then return Player(playerId).state.isDead end
    local Player = tgiLib.getFrameworkPlayer(playerId)
    -- not loaded yet (character selection)
    if not Player then return false end
    return Player.PlayerData.metadata.isdead or Player.isDead
end

lib.callback.register("tgiann-lib:isTargetDead", function(_, playerId)
    return tgiLib.IsTargetDead(playerId)
end)
