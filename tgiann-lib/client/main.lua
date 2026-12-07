---Sends a message to tgiann-lib's NUI
---@param action string
---@param data? any
function SendUiMessage(action, data)
    SendNUIMessage({
        action = action,
        data = data,
    })
end

---Sends the UI its settings and the player's language
local function firstLoginData()
    local playerLang = lib.callback.await("tgiann-lib:getLang", false)

    SendUiMessage("updateClientData", {
        config = {
            textUiLocation = configCore.textUiLocation,
            locale = config.locale,
            darkMode = config.darkMode == true,
        },
        defaultColor = config.defaultColor,
    })

    ChangeLanguage(playerLang)
end

AddEventHandler('onClientResourceStart', function(resourceName)
    local isMultichar = resourceName == "tgiann-multichar"
    if cache.resource == resourceName then return end
    if not PlayerData and not isMultichar then return end
    if not resourceName:find("tgiann") then return end
    SetTimeout(2500, function()
        -- ESX keeps the last character's data after a logout: only a loaded character is sent again
        if PlayerData and next(PlayerData) and IsPlayerLoaded() then TriggerEvent("tgiLib:Client:OnPlayerLoaded", PlayerData) end
        TriggerEvent("tgiann:changeLanguage", config.lang)
    end)
end)

local deadReviveControl = configCore.custom.deadReviveControl

if config.framework == "aicore" then
    -- ai-core's medical layer reports down / up from whichever death script runs
    AiLib.medical.onChange(function(dead)
        TriggerEvent("tgiLib:playerdead", dead)
    end)
elseif deadReviveControl.method == "statebag" then
    local stateNames = { "dead", "isDead", "isdead" }

    for i = 1, #stateNames do
        AddStateBagChangeHandler(stateNames[i], ('player:%s'):format(cache.serverId), function(_, _, value)
            TriggerEvent("tgiLib:playerdead", value)
        end)
    end
elseif deadReviveControl.custom.active then
    RegisterNetEvent(deadReviveControl.custom.deadEvent)
    AddEventHandler(deadReviveControl.custom.deadEvent, function(data)
        -- the event's own argument counts only when it is a boolean (a revive event such as playerSpawned sends a table)
        local dead = true
        if type(data) == "boolean" then dead = data end
        TriggerEvent("tgiLib:playerdead", dead)
    end)
    RegisterNetEvent(deadReviveControl.custom.reviveEvent)
    AddEventHandler(deadReviveControl.custom.reviveEvent, function(data)
        TriggerEvent("tgiLib:playerdead", type(data) == "boolean" and data or false)
    end)
elseif config.wasabiAmbulanceV2 then
    AddStateBagChangeHandler("isDead", ('player:%s'):format(cache.serverId), function(bagName, _, value)
        local entity = GetEntityFromStateBagName(bagName)
        if entity == 0 then return end
        TriggerEvent("tgiLib:playerdead", value)
    end)
elseif config.wasabi_ambulance then
    AddStateBagChangeHandler("dead", ('player:%s'):format(cache.serverId), function(bagName, _, value)
        local entity = GetEntityFromStateBagName(bagName)
        if entity == 0 then return end
        TriggerEvent("tgiLib:playerdead", value)
    end)
end

-- Accent color of tgiann UIs: the hud's once a hud sent it, else config.defaultColor. Other resources read it through
-- @tgiann-lib/lib/accent.lua (GetAccentColor + the local tgiann-lib:client:accentColor event)
---@type TgiAccentColor|nil
local hudAccentColor = nil

---@param color any
---@return boolean
local function isAccentColor(color)
    return type(color) == "table" and type(color.background) == "string" and type(color.color) == "string"
end

RegisterNetEvent("tgiann-lumihud:setLumiHudColor")
AddEventHandler("tgiann-lumihud:setLumiHudColor", function(color)
    if not isAccentColor(color) then return end
    hudAccentColor = color
    SendUiMessage("setLumiHudColor", color)
    TriggerEvent("tgiann-lib:client:accentColor", color)
end)

Export("GetAccentColor", function()
    return hudAccentColor or config.defaultColor
end)

RegisterNuiCallback("uiReady", function(_, cb)
    firstLoginData()
    KeyHints:resend()
    cb("")
end)
