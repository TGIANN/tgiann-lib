if config.framework ~= "qb" then return end

if GetResourceState(configCore.frameworkConfig.qbScriptName) ~= "started" then
    return tgiLib.SpamError(string.format("Start tgiann-lib after %s/qbx_core", configCore.frameworkConfig.qbScriptName))
end

local frameworkLoaded, frameworkObject = pcall(function()
    return exports[configCore.frameworkConfig.qbScriptName]:GetCoreObject()
end)
if not frameworkLoaded then
    return tgiLib.SpamError("Your QBCore or QBOX script is broken, please check your script. Check the part where your script starts in the console for errors. If your script has broken files, you will get this error.")
end
-- customer files (vehicle properties, inventory bridges) read this name
---@diagnostic disable-next-line: lowercase-global
myFramework = frameworkObject

---Client functions of QBCore / Qbox
---@class QbFramework : Bridge
QbFramework = Class("QbFramework", Bridge)

---@param object table
function QbFramework:constructor(object)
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
        myFramework.Functions.DrawText3D(x, y, z, name)
    end
end

---First and last name of this client's character
---@return string
function QbFramework:getCharacterName()
    local firstName = PlayerData?.charinfo?.firstname or "unknown"
    local lastName = PlayerData?.charinfo?.lastname or "unknown"
    return firstName .. " " .. lastName
end
---Character id of this client (citizenid / identifier)
---@return string? nil before the character loaded
function QbFramework:getCid()
    return PlayerData and PlayerData.citizenid
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded')
AddEventHandler('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = myFramework.Functions.GetPlayerData()
    TriggerEvent("tgiLib:Client:OnPlayerLoaded", PlayerData)
end)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = nil
    TriggerEvent("tgiLib:Client:OnPlayerLogout")
end)
RegisterNetEvent('QBCore:Client:OnJobUpdate')
AddEventHandler('QBCore:Client:OnJobUpdate', function(job)
    PlayerData.job = job
    TriggerEvent("tgiLib:Client:OnJobUpdate", job)
end)
RegisterNetEvent('QBCore:Player:SetPlayerData')
AddEventHandler('QBCore:Player:SetPlayerData', function(newPlayerData)
    local oldMoney = PlayerData and PlayerData.money
    PlayerData = newPlayerData
    TriggerEvent("tgiLib:Client:SetPlayerData", PlayerData)
    if not oldMoney or not newPlayerData.money then return end
    for account, amount in pairs(newPlayerData.money) do
        if oldMoney[account] ~= amount then TriggerEvent("tgiLib:Client:OnMoneyChange", account, amount) end
    end
end)

--Dead Event
AddEventHandler('tgiann:playerdead', function(dead)
    TriggerEvent("tgiLib:playerdead", dead)
end)
RegisterNetEvent('tgiLib:Client:playerdead')
AddEventHandler('tgiLib:Client:playerdead', function(dead)
    TriggerEvent("tgiLib:playerdead", dead)
end)

---Current balance of a framework account on this client ("cash", "bank", or any other account name)
---@param account string
---@return number
function QbFramework:getMoney(account)
    local money = myFramework.Functions.GetPlayerData().money
    return money and money[account] or 0
end

QbFramework:new(frameworkObject):expose()
