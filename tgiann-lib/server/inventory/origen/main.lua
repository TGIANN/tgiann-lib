if not config.origen_inventory then return end

---Inventory functions for origen_inventory
---@class OrigenInventory : Bridge
OrigenInventory = Class("OrigenInventory", Bridge)

local inventoryName = configCore.frameworkConfig.origenInventoryScriptName
local origenInventory = exports[inventoryName]

---@type table<string, table>? the inventory's item list, read once (its items come from its config)
local itemCache

AddEventHandler("onResourceStop", function(resource)
    if resource == inventoryName then itemCache = nil end
end)

---Every item the inventory knows, by name
---@return table<string, table>
function OrigenInventory:Items()
    return origenInventory:GetItemList()
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function OrigenInventory:getPlayerItems(xPlayer)
    return origenInventory:GetInventory(tgiLib.getSource(xPlayer))
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OrigenInventory:removeItem(xPlayer, item, amount, slot, metadata)
    return origenInventory:RemoveItem(tgiLib.getSource(xPlayer), item, amount, slot, metadata)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OrigenInventory:addItem(xPlayer, item, amount, slot, metadata)
    return origenInventory:AddItem(tgiLib.getSource(xPlayer), item, amount, slot, metadata)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OrigenInventory:addItemToStash(stashName, item, amount, slot, metadata)
    return exports.origen_inventory:addItem(stashName, item, amount, metadata, slot)
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OrigenInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return exports.origen_inventory:removeItem(stashName, item, amount, metadata, slot)
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param itemName string item name
---@return table
function OrigenInventory:getStashItemByName(stashName, itemName)
    local item = exports.origen_inventory:getItem(stashName, itemName)
    if item and item.metadata then
        item.info = item.metadata
    end
    return item
end

---Label of an item
---@param item string item name
---@return string
function OrigenInventory:itemName(item)
    if not self:itemExists(item) then return string.format("Item Not Found! %s", item) end
    return origenInventory:GetItemLabel(item)
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function OrigenInventory:itemExists(item)
    if type(item) ~= "string" then return false end
    if not itemCache then
        if GetResourceState(inventoryName) ~= "started" then return false end
        local list = origenInventory:GetItemList()
        if type(list) ~= "table" then return false end
        itemCache = list
    end
    return itemCache[item] ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param itemname string item name
---@return table
function OrigenInventory:getItemByName(xPlayer, itemname)
    return origenInventory:GetItemByName(tgiLib.getSource(xPlayer), itemname)
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function OrigenInventory:getItemBySlot(xPlayer, slot)
    local item = origenInventory:GetItemBySlot(tgiLib.getSource(xPlayer), slot)
    if item and item.metadata then
        item.info = item.metadata
    end
    return item
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function OrigenInventory:search(xPlayer, search, item, metadata)
    local items = tgiLib.getPlayerItems(xPlayer)
    return inventory.search(items, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param _ string
---@param slot number
---@param metadata table
---@return boolean
function OrigenInventory:SetMetadata(xPlayer, _, slot, metadata)
    local src = tgiLib.getSource(xPlayer)
    return origenInventory:setMetadata(src, slot, metadata)
end

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function OrigenInventory:canCarryItems(xPlayer, items)
    -- this inventory has no combined check: each item on its own
    for i = 1, #items do
        if not origenInventory:canCarryItem(tgiLib.getSource(xPlayer), items[i].name, items[i].amount) then return false end
    end
    return true
end

OrigenInventory:new():expose()
