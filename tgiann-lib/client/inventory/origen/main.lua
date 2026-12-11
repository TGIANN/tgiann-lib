if not config.origen_inventory then return end

---Client inventory functions for origen_inventory
---@class OrigenInventory : Bridge
OrigenInventory = Class("OrigenInventory", Bridge)

local origenInventory = exports[configCore.frameworkConfig.origenInventoryScriptName]
local items = origenInventory:GetItems()

---Every item the inventory knows, by name
---@return table<string, table>
function OrigenInventory:Items()
    return items
end

---Every item this client's player carries
---@return table
function OrigenInventory:getPlayerItems()
    return origenInventory:GetInventory()
end

---Label of an item
---@param item string item name
---@return string
function OrigenInventory:itemName(item)
    local itemData = items[item]
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function OrigenInventory:itemExists(item)
    return items[item] ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function OrigenInventory:item(item)
    local itemData = items[item]
    return itemData
end

---item hooks: origen has no own change event, the local inventory export is re-read on the
---framework inventory events and the snapshot diff emits add/remove events
local function pushInventory()
    tgiLib.itemHooks.diffSnapshot(origenInventory:GetInventory())
end

OnPlayerLoaded(function()
    tgiLib.itemHooks.resetSnapshot()
    pushInventory() -- first push only seeds the snapshot
end)

if config.framework == "qb" then
    RegisterNetEvent("QBCore:Player:SetPlayerData")
    AddEventHandler("QBCore:Player:SetPlayerData", function()
        pushInventory()
    end)
else
    RegisterNetEvent("esx:addInventoryItem")
    AddEventHandler("esx:addInventoryItem", function()
        pushInventory()
    end)

    RegisterNetEvent("esx:removeInventoryItem")
    AddEventHandler("esx:removeInventoryItem", function()
        pushInventory()
    end)
end

OrigenInventory:new():expose()
