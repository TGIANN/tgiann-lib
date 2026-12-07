-- framework player data of this client, set on load and by GetPlayerData
PlayerData = nil

---The framework's player data of this client
---@return table?
function GetPlayerData()
    if config.framework == "esx" then
        PlayerData = tgiLib.core.GetPlayerData()
    elseif config.framework == "qb" then
        PlayerData = tgiLib.core.Functions.GetPlayerData()
    elseif config.framework == "aicore" then
        return AiCoreClient.PlayerData()
    end
    return PlayerData
end

Export("getPlayerData", GetPlayerData)

---Whether this client's character is loaded (in game, past the character screen)
---@return boolean
function IsPlayerLoaded()
    if config.framework == "esx" then return tgiLib.core ~= nil and tgiLib.core.IsPlayerLoaded() == true end
    if config.framework == "qb" then return LocalPlayer.state.isLoggedIn == true end
    if config.framework == "aicore" then return AiCoreClient.PlayerData() ~= nil end
    return PlayerData ~= nil
end

Export("IsPlayerLoaded", IsPlayerLoaded)
