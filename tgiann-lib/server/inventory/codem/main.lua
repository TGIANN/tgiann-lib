if not config["codem-inventory"] then return end

---Inventory functions for codem-inventory
---@class CodemInventory : Bridge
CodemInventory = Class("CodemInventory", Bridge)

local inventoryName = configCore.frameworkConfig.codemInventoryScriptName
local codemInventory = exports[inventoryName]

---@type table<string, table>? the inventory's item list, read once (its items come from its config)
local itemCache

AddEventHandler("onResourceStop", function(resource)
    if resource == inventoryName then itemCache = nil end
end)

---Every item the inventory knows, by name
---@return table<string, table>
function CodemInventory:Items()
    return codemInventory:GetItemList()
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function CodemInventory:getPlayerItems(xPlayer)
    return codemInventory:GetInventory(tgiLib.getCid(xPlayer), tgiLib.getSource(xPlayer))
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@return boolean
function CodemInventory:removeItem(xPlayer, item, amount, slot)
    return codemInventory:RemoveItem(tgiLib.getSource(xPlayer), item, amount, slot)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function CodemInventory:addItem(xPlayer, item, amount, slot, metadata)
    return codemInventory:AddItem(tgiLib.getSource(xPlayer), item, amount, slot, metadata)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function CodemInventory:addItemToStash(stashName, item, amount, slot, metadata)
    lib.print.error("Your inventory does not support adding and deleting stash items.")
    return false
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function CodemInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    lib.print.error("Your inventory does not support adding and deleting stash items.")
    return false
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param itemName string item name
---@return table
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function CodemInventory:getStashItemByName(stashName, itemName)
    lib.print.error("Your inventory does not support adding and deleting stash items.")
    return { amount = 0 }
end

---Label of an item
---@param item string item name
---@return string
function CodemInventory:itemName(item)
    if not self:itemExists(item) then return string.format("Item Not Found! %s", item) end
    return codemInventory:GetItemLabel(item)
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function CodemInventory:itemExists(item)
    if type(item) ~= "string" then return false end
    if not itemCache then
        if GetResourceState(inventoryName) ~= "started" then return false end
        local list = codemInventory:GetItemList()
        if type(list) ~= "table" then return false end
        itemCache = list
    end
    return itemCache[item] ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param itemname string item name
---@param slot? integer slot (any slot when nil)
---@return table
function CodemInventory:getItemByName(xPlayer, itemname, slot)
    return codemInventory:GetItemByName(tgiLib.getSource(xPlayer), itemname, slot)
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function CodemInventory:getItemBySlot(xPlayer, slot)
    local item = codemInventory:GetItemBySlot(tgiLib.getSource(xPlayer), slot)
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
function CodemInventory:search(xPlayer, search, item, metadata)
    local items = tgiLib.getPlayerItems(xPlayer)
    return inventory.search(items, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param _ string
---@param slot number
---@param metadata table
---@return boolean
function CodemInventory:SetMetadata(xPlayer, _, slot, metadata)
    local src = tgiLib.getSource(xPlayer)
    return codemInventory:SetItemMetadata(src, slot, metadata)
end

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
---@diagnostic disable-next-line: unused-local
function CodemInventory:canCarryItems(xPlayer, items)
    -- codem-inventory has no carry check
    return true
end

CodemInventory:new():expose()
