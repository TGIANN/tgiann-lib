if not config.core_inventory then return end

---Inventory functions for core_inventory
---@class CoreInventory : Bridge
CoreInventory = Class("CoreInventory", Bridge)
local coreInventory = exports[configCore.frameworkConfig.coreInventoryScriptName]
local itemList = coreInventory:getItemsList()

lib.callback.register("tgicann-core:inventory:core_inventory:getItemsList", function()
    return itemList
end)

---Every item the inventory knows, by name
---@return table<string, table>
function CoreInventory:Items()
    return itemList
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function CoreInventory:getPlayerItems(xPlayer)
    local playerid = tgiLib.getSource(xPlayer)
    return coreInventory:getInventory(playerid)
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@return boolean
function CoreInventory:removeItem(xPlayer, item, amount)
    local playerid = tgiLib.getSource(xPlayer)
    return coreInventory:removeItem(playerid, item, amount)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function CoreInventory:addItem(xPlayer, item, amount, slot, metadata)
    local playerid = tgiLib.getSource(xPlayer)
    return coreInventory:addItem(playerid, item, amount, metadata)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function CoreInventory:addItemToStash(stashName, item, amount, slot, metadata)
    return coreInventory:addItem(stashName, item, amount, metadata, "stash")
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function CoreInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return coreInventory:removeItem(stashName, item, amount, "stash")
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param itemName string item name
---@return table
function CoreInventory:getStashItemByName(stashName, itemName)
    local item = coreInventory:getItem(stashName, itemName)
    return item and item or { amount = 0 }
end

---Label of an item
---@param item string item name
---@return string
function CoreInventory:itemName(item)
    local itemData = itemList[item]
    return itemData and itemData.label or string.format("Item Not Found! %s", item)
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function CoreInventory:itemExists(item)
    return itemList[item] ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param itemName string item name
---@return table
function CoreInventory:getItemByName(xPlayer, itemName)
    local playerid = tgiLib.getSource(xPlayer)
    local item = coreInventory:getItem(playerid, itemName)
    return item and item or { amount = 0 }
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function CoreInventory:getItemBySlot(xPlayer, slot)
    local playerid = tgiLib.getSource(xPlayer)
    local item = coreInventory:getItemBySlot(playerid, slot)
    return item and item or { amount = 0 }
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function CoreInventory:search(xPlayer, search, item, metadata)
    local items = tgiLib.getPlayerItems(xPlayer)
    return inventory.search(items, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param _ string
---@param slot number
---@param metadata table
---@return boolean
function CoreInventory:SetMetadata(xPlayer, _, slot, metadata)
    local src = tgiLib.getSource(xPlayer)
    return coreInventory:setMetadata(src, slot, metadata)
end

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function CoreInventory:canCarryItems(xPlayer, items)
    -- this inventory has no combined check: each item on its own
    for i = 1, #items do
        if not coreInventory:canCarry(tgiLib.getSource(xPlayer), items[i].name, items[i].amount) then return false end
    end
    return true
end

CoreInventory:new():expose()
