if config.framework ~= "esx" then return end

if GetResourceState(configCore.frameworkConfig.esxScriptName) ~= "started" then
    return tgiLib.SpamError(string.format("Start tgiann-lib after %s", configCore.frameworkConfig.esxScriptName))
end

local frameworkLoaded, frameworkObject = pcall(function()
    return exports[configCore.frameworkConfig.esxScriptName]:getSharedObject()
end)
if not frameworkLoaded then
    return tgiLib.SpamError("Your es_extented script is broken, please check your script. Check the part where your script starts in the console for errors. If your script has broken files, you will get this error.")
end
-- customer files (vehicle properties, inventory bridges) read this name
---@diagnostic disable-next-line: lowercase-global
myFramework = frameworkObject

---Client functions of es_extended
---@class EsxFramework : Bridge
EsxFramework = Class("EsxFramework", Bridge)

---@param object table
function EsxFramework:constructor(object)
    self:super(object)
    self.aliases = {
        core = object,
    }
end


if not configCore.tgiannDrawText3D then
    ---Draws a text at a world position (this frame) with the framework's own function
    ---@param x number
    ---@param y number
    ---@param z number
    ---@param name string the text
    tgiLib.DrawText3D = function(x, y, z, name)
        myFramework.Game.Utils.DrawText3D(vector3(x, y, z), name)
    end
end

---Character id of this client (citizenid / identifier)
---@return string? nil before the character loaded
function EsxFramework:getCid()
    -- nil until the character loaded (a script asking at its start); ESX keeps the last character's data after a
    -- logout, so it is read again only while ESX says one is loaded
    if (not PlayerData or not PlayerData.identifier) and myFramework.IsPlayerLoaded() then
        PlayerData = myFramework.GetPlayerData()
    end
    return PlayerData and PlayerData.identifier
end

---First and last name of this client's character
---@return string
function EsxFramework:getCharacterName()
    return lib.callback.await("tgiann-lib:esx:getCharacterName", false)
end

RegisterNetEvent('esx:playerLoaded')
AddEventHandler('esx:playerLoaded', function(xPlayer)
    PlayerData = xPlayer
    TriggerEvent("tgiLib:Client:OnPlayerLoaded", xPlayer)
end)
RegisterNetEvent("esx:onPlayerLogout")
AddEventHandler("esx:onPlayerLogout", function()
    PlayerData = nil
    TriggerEvent("tgiLib:Client:OnPlayerLogout")
end)
RegisterNetEvent('esx:setJob')
AddEventHandler('esx:setJob', function(job)
    PlayerData.job = job
    TriggerEvent("tgiLib:Client:OnJobUpdate", job)
end)

-- Dead Events
AddEventHandler('esx:onPlayerDeath', function(data)
    TriggerEvent("tgiLib:playerdead", data)
end)
AddEventHandler('playerSpawned', function()
    TriggerEvent("tgiLib:playerdead", false)
end)
RegisterNetEvent('esx_ambulancejob:revive')
AddEventHandler('esx_ambulancejob:revive', function()
    TriggerEvent("tgiLib:playerdead", false)
end)
RegisterNetEvent("esx:onPlayerSpawn")
AddEventHandler("esx:onPlayerSpawn", function()
    TriggerEvent("tgiLib:playerdead", false)
end)

---Current balance of a framework account on this client ("cash", "bank", or any other account name)
---@param account string
---@return number
function EsxFramework:getMoney(account)
    if account == "cash" then account = "money" end
    local accounts = myFramework.GetPlayerData().accounts or {}
    for i = 1, #accounts do
        if accounts[i].name == account then return accounts[i].money end
    end
    return 0
end

-- Money Events
RegisterNetEvent("esx:setAccountMoney")
AddEventHandler("esx:setAccountMoney", function(account)
    TriggerEvent("tgiLib:Client:OnMoneyChange", account.name == "money" and "cash" or account.name, account.money)
end)

EsxFramework:new(frameworkObject):expose()
