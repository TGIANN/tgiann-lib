if not config["codem-inventory"] then return end

---Client inventory functions for codem-inventory
---@class CodemInventory : Bridge
CodemInventory = Class("CodemInventory", Bridge)
local codemInventory = exports[configCore.frameworkConfig.codemInventoryScriptName]
local items = codemInventory:GetItemList()

---Every item the inventory knows, by name
---@return table<string, table>
function CodemInventory:Items()
    return items
end

---Every item this client's player carries
---@return table
function CodemInventory:getPlayerItems()
    return codemInventory:GetClientPlayerInventory()
end

---Label of an item
---@param item string item name
---@return string
function CodemInventory:itemName(item)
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
function CodemInventory:itemExists(item)
    return items[item] ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function CodemInventory:item(item)
    local itemData = items[item]
    return itemData
end

-- item hooks: codem mirrors the player inventory client side through slot events,
-- every change updates the mirror and the snapshot diff emits add/remove events
local slotItems = {}

---Hands the mirrored slots to the item hooks diff
local function pushSlots()
    tgiLib.itemHooks.diffSnapshot(slotItems)
end

OnPlayerLoaded(function()
    SetTimeout(2000, function() -- the character's inventory data is loaded later
        slotItems = codemInventory:GetClientPlayerInventory() or {}
        tgiLib.itemHooks.resetSnapshot()
        pushSlots() -- first push only seeds the snapshot
    end)
end)

RegisterNetEvent("codem-inventory:client:additem")
AddEventHandler("codem-inventory:client:additem", function(slot, data)
    slotItems[tostring(slot)] = data
    pushSlots()
end)

RegisterNetEvent("codem-inventory:client:setitembyslot")
AddEventHandler("codem-inventory:client:setitembyslot", function(slot, itemData)
    slotItems[tostring(slot)] = itemData
    pushSlots()
end)

RegisterNetEvent("codem-inventory:client:removeitemtoclientInventory")
AddEventHandler("codem-inventory:client:removeitemtoclientInventory", function(slot, amount)
    slot = tostring(slot)
    local item = slotItems[slot]
    if item then
        local itemAmount = tonumber(item.count) or tonumber(item.amount) or 0
        if itemAmount <= (tonumber(amount) or 0) then
            slotItems[slot] = nil
        else
            if item.count then item.count = itemAmount - amount end
            if item.amount then item.amount = itemAmount - amount end
        end
    end
    pushSlots()
end)

RegisterNetEvent("codem-inventory:client:clearinventory")
AddEventHandler("codem-inventory:client:clearinventory", function()
    slotItems = {}
    pushSlots()
end)

CodemInventory:new():expose()
