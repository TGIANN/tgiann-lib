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

-- the balances last reported, kept here: PlayerData is replaced whenever a script calls the getPlayerData export
---@type table<string, number>?
local balances = nil

---Sends tgiLib:Client:OnMoneyChange for every account whose balance differs from the last one reported; the first
---table after a load is only remembered
---@param money table<string, number>?
local function moneyChanged(money)
    if type(money) ~= "table" then return end
    local old = balances
    balances = {}
    for account, amount in pairs(money) do
        balances[account] = amount
        if old and old[account] ~= amount then TriggerEvent("tgiLib:Client:OnMoneyChange", account, amount) end
    end
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded')
AddEventHandler('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = myFramework.Functions.GetPlayerData()
    balances = nil
    moneyChanged(PlayerData and PlayerData.money)
    TriggerEvent("tgiLib:Client:OnPlayerLoaded", PlayerData)
end)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = nil
    balances = nil
    TriggerEvent("tgiLib:Client:OnPlayerLogout")
end)
RegisterNetEvent('QBCore:Client:OnJobUpdate')
AddEventHandler('QBCore:Client:OnJobUpdate', function(job)
    PlayerData.job = job
    TriggerEvent("tgiLib:Client:OnJobUpdate", job)
end)
RegisterNetEvent('QBCore:Player:SetPlayerData')
AddEventHandler('QBCore:Player:SetPlayerData', function(newPlayerData)
    PlayerData = newPlayerData
    TriggerEvent("tgiLib:Client:SetPlayerData", PlayerData)
    moneyChanged(newPlayerData.money)
end)
-- QBCore 1.3 sends one changed key (money, metadata, job, gang) this way and no SetPlayerData; "all" comes back as
-- QBCore:Player:SetPlayerData above, a job change also as QBCore:Client:OnJobUpdate. Kora sends the full
-- QBCore:Player:SetPlayerData on every change as well, so it is not heard twice there
if not config.kora then
    RegisterNetEvent('QBCore:Client:OnPlayerUpdated')
    AddEventHandler('QBCore:Client:OnPlayerUpdated', function(key, value)
        if key == "all" then return end
        if key == "money" then moneyChanged(value) end
        if not PlayerData then return end
        PlayerData[key] = value
        TriggerEvent("tgiLib:Client:SetPlayerData", PlayerData)
    end)
end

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

-- tgiann-lib restarted while the character is loaded
---@type table?
local loadedData = myFramework.Functions.GetPlayerData()
if LocalPlayer.state.isLoggedIn and loadedData then
    PlayerData = loadedData
    moneyChanged(loadedData.money)
end

QbFramework:new(frameworkObject):expose()
