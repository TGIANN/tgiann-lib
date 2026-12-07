-- defined at the end of the file, after the boss menu it opens
---@type OwnablePanelBoard
local panels

local playerOwnableList = {}

-- keyNames of businesses that are currently bought (by anyone). A bought
-- business' panel is only shown to its owner; an unbought one to everyone.
local boughtOwnables = {}

-- keyNames players may not buy themselves. Their panel stays hidden while unbought,
-- only an admin command or a framework job hands the business to someone.
local noBuyOwnables = {}

-- keyNames of the businesses this player is on duty at (server/playerOwnable/duty.lua)
local ownableDuty = {}

local override = configCore.playerOwnable.override

OnPlayerLoaded(function()
    if override.active then return end
    local memberships, bought, noBuy, duty = lib.callback.await("tgiann-lib:GetPlayerOwnableState", false)
    playerOwnableList = memberships or {}
    boughtOwnables = bought or {}
    noBuyOwnables = noBuy or {}
    ownableDuty = duty or {}
    for keyName in pairs(ownableDuty) do TriggerEvent("tgiann-lib:client:ownableDutyChanged", keyName, true) end
end)

RegisterNetEvent("tgiann-lib:company:dutyChanged")
AddEventHandler("tgiann-lib:company:dutyChanged", function(keyName, onDuty)
    ownableDuty[keyName] = onDuty or nil
    TriggerEvent("tgiann-lib:client:ownableDutyChanged", keyName, onDuty == true)
end)

---@param keyName string
---@return boolean
local function isOwnableOnDuty(keyName)
    return ownableDuty[keyName] == true
end
Export("IsOwnableOnDuty", isOwnableOnDuty)

RegisterNetEvent("tgiann-lib:company:updateBoughtState")
AddEventHandler("tgiann-lib:company:updateBoughtState", function(keyName, bought)
    boughtOwnables[keyName] = bought or nil
end)

RegisterNetEvent("tgiann-lib:company:updateBuyState")
AddEventHandler("tgiann-lib:company:updateBuyState", function(keyName, canBuy)
    noBuyOwnables[keyName] = not canBuy or nil
end)

---@param keyName string
---@return boolean
local function canBuyOwnable(keyName)
    return not noBuyOwnables[keyName]
end
Export("CanBuyOwnable", canBuyOwnable)

---@param keyName string
---@return boolean
local function isOwnableBought(keyName)
    return boughtOwnables[keyName] == true
end
Export("IsOwnableBought", isOwnableBought)

---Whether the ownable panel of a location should be interactable for this player:
---its owner/employee always, everyone else only while it is still up for sale.
---@param keyName string
---@return boolean
local function isOwnablePanelVisible(keyName)
    if playerOwnableList[keyName] then return true end
    return not boughtOwnables[keyName] and canBuyOwnable(keyName)
end
Export("IsOwnablePanelVisible", isOwnablePanelVisible)

RegisterNetEvent("tgiann-lib:company:updatePlayerList")
AddEventHandler("tgiann-lib:company:updatePlayerList", function(updateType, keyName)
    playerOwnableList[keyName] = updateType == "add" and { owner = true } or nil
end)

RegisterNetEvent("tgiann-lib:company:updateEmployeeList")
AddEventHandler("tgiann-lib:company:updateEmployeeList", function(updateType, keyName)
    playerOwnableList[keyName] = updateType == "add" and { owner = false } or nil
end)

---Whether this player owns the business (with includeEmployee: or works there)
---@param keyName string
---@param includeEmployee? boolean
---@return boolean
function PlayerHasOwnable(keyName, includeEmployee)
    if override.active then return override.client.playerHasOwnable(keyName, includeEmployee) end
    local data = playerOwnableList[keyName]
    if not data then return false end
    if not data.owner and not includeEmployee then return false end
    return true
end

Export("PlayerHasOwnable", PlayerHasOwnable)

---Businesses of this player: owned ones, and with includeEmployee the ones it works at
---@param includeEmployee? boolean
---@return table<string, { owner: boolean }>
local function getPlayerControlPanelKeyNames(includeEmployee)
    if override.active then return override.client.getPlayerControlPanelKeyNames(includeEmployee) end
    local list = {}
    for key, data in pairs(playerOwnableList) do
        if data.owner then
            list[key] = { owner = true }
        elseif includeEmployee then
            list[key] = { owner = false }
        end
    end
    return list
end

Export('GetPlayerControlPanelKeyNames', getPlayerControlPanelKeyNames)

--Company
RegisterNUICallback("companyBuy", function(keyName, cb)
    cb("")
    SetNuiFocus(false, false)
    TriggerServerEvent("tgiann-lib:company:buyCompany", keyName)
end)

RegisterNUICallback("companyClose", function(_, cb)
    cb("")
    SetNuiFocus(false, false)
end)

RegisterNUICallback("companyPayRent", function(keyName, cb)
    cb("")
    TriggerServerEvent("tgiann-lib:company:payRent", keyName)
end)

RegisterNUICallback("companyGetMoney", function(keyName, cb)
    cb("")
    TriggerServerEvent("tgiann-lib:company:getMoney", keyName)
end)

RegisterNUICallback("companyGetClosestPlayer", function(_, cb)
    local players = lib.getNearbyPlayers(GetEntityCoords(cache.ped), 5.0, false)
    if #players == 0 then
        return cb({})
    end
    local newPlayers = lib.array.map(players, function(player)
        return { source = GetPlayerServerId(player.id) }
    end)
    local playersData = lib.callback.await("tgiann-lib:company:companyGetClosestPlayer", false, newPlayers)
    cb(playersData)
end)

RegisterNuiCallback("companyAddEmployee", function(data, cb)
    cb("")
    TriggerServerEvent("tgiann-lib:company:employeeAction", "add", data.citizenId, data.keyName)
end)

RegisterNuiCallback("companyRemoveEmployee", function(data, cb)
    cb("")
    TriggerServerEvent("tgiann-lib:company:employeeAction", "remove", data.citizenId, data.keyName)
end)

RegisterNUICallback("companySellBack", function(keyName, cb)
    cb("")
    SetNuiFocus(false, false)
    TriggerServerEvent("tgiann-lib:company:sellBack", keyName)
end)

RegisterNUICallback("companyTransferOwnership", function(data, cb)
    cb("")
    SetNuiFocus(false, false)
    TriggerServerEvent("tgiann-lib:company:requestTransfer", data.keyName, data.citizenId, data.price or 0)
end)

RegisterNetEvent("tgiann-lib:company:transferRequest")
AddEventHandler("tgiann-lib:company:transferRequest", function(data)
    data.businessName = GetTableText(data.businessName)
    SendUiMessage("companyTransferRequest", data)
    SetNuiFocus(true, true)
end)

RegisterNUICallback("companyTransferRespond", function(data, cb)
    cb("")
    SetNuiFocus(false, false)
    TriggerServerEvent("tgiann-lib:company:respondTransfer", data.keyName, data.accepted)
end)

RegisterNetEvent('tgiann-lib:company:UpdateData')
AddEventHandler('tgiann-lib:company:UpdateData', function(newData)
    SendUiMessage("companyUpdate", newData)
end)

---Adds the marker and key prompt of a business's control panel
---@param data { keyName: string, coords: vector3, ownerPanelText: string, disableDrawMarker?: boolean, drawMarkerDist?: number }
---@return table
local function RegisterPlayerOwnablePanel(data)
    if override.active then return override.client.registerPlayerOwnablePanel(data) end
    assert(data.keyName, "keyName is required")
    assert(data.coords, "coords is required")
    assert(data.coords.x and data.coords.y and data.coords.z, "coords must be a vector3 with x, y, z coordinates")
    assert(data.ownerPanelText, "ownerPanelText is required")

    return panels:add({
        keyName = data.keyName,
        coords = vector3(data.coords.x, data.coords.y, data.coords.z),
        disableDrawMarker = data.disableDrawMarker,
        ownerPanelText = data.ownerPanelText,
        drawMarkerDist = data.drawMarkerDist or 10.0,
    }, GetInvokingResource())
end
Export("RegisterPlayerOwnablePanel", RegisterPlayerOwnablePanel)

---@param keyName string
local function RemovePlayerOwnablePanel(keyName)
    if override.active then return override.client.removePlayerOwnablePanel(keyName) end
    panels:remove(keyName)
end
Export("RemovePlayerOwnablePanel", RemovePlayerOwnablePanel)

---Changes one field of a panel, or several with a table
---@param keyName string
---@param dataKey string|table
---@param dataValue? any
local function UpdatePlayerOwnablePanel(keyName, dataKey, dataValue)
    if override.active then return override.client.updatePlayerOwnablePanel(keyName, dataKey, dataValue) end
    local data = {}
    if type(dataKey) == "table" then data = dataKey else data[dataKey] = dataValue end
    panels:update(keyName, data)
end
Export("UpdatePlayerOwnablePanel", UpdatePlayerOwnablePanel)

---Opens the business's management screen for its owner, or the buy screen when it is for sale
---@param keyName string
local function openPlayerOwnableBossMenu(keyName)
    if override.active then return override.client.openPlayerOwnableBossMenu(keyName) end
    local result = lib.callback.await("tgiann-lib:GetControlPanelDataForPlayer", false, keyName)
    if result.buyed and result.owner then
        SendUiMessage("companyOpen", result.data)
        SetNuiFocus(true, true)
    elseif not result.buyed then
        -- Not for sale, the server already told the player why
        if result.canBuy == false then return end
        SendUiMessage("companyBuy", {
            keyName = keyName,
            money = result.price,
            rentPeriodDay = result.rentPeriodDay,
            rentPeriodLabel = result.rentPeriodLabel,
            rentUnlimited = result.rentUnlimited,
            priceSymbol = result.priceSymbol
        })
        SetNuiFocus(true, true)
    end
end
Export("OpenPlayerOwnableBossMenu", openPlayerOwnableBossMenu)

-- the marker and prompt of a panel show to its owner, and to everyone while the business is for sale
panels = OwnablePanelBoard:new(function(keyName)
    local membership = playerOwnableList[keyName]
    return (membership and membership.owner) or (not boughtOwnables[keyName] and canBuyOwnable(keyName))
end, openPlayerOwnableBossMenu)

-- a stopped script takes its panels along (a restart registers them again)
AddEventHandler("onClientResourceStop", function(resource)
    panels:dropResource(resource)
end)
