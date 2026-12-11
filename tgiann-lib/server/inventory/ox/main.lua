if not config.ox_inventory then return end

---Inventory functions for ox_inventory
---@class OxInventory : Bridge
OxInventory = Class("OxInventory", Bridge)
local oxInventory = exports[configCore.frameworkConfig.oxInventoryScriptName]

---Every item the inventory knows, by name
---@return table<string, table>
function OxInventory:Items()
    return oxInventory:Items()
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function OxInventory:getPlayerItems(xPlayer)
    local src = tgiLib.getSource(xPlayer)
    return oxInventory:GetInventoryItems(src)
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@return boolean
function OxInventory:removeItem(xPlayer, item, amount, slot)
    return oxInventory:RemoveItem(tgiLib.getSource(xPlayer), item, amount or 1, nil, slot)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OxInventory:addItem(xPlayer, item, amount, slot, metadata)
    return oxInventory:AddItem(tgiLib.getSource(xPlayer), item, amount, metadata, slot)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OxInventory:addItemToStash(stashName, item, amount, slot, metadata)
    return oxInventory:AddItem(stashName, item, amount, metadata, slot)
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function OxInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return oxInventory:RemoveItem(stashName, item, amount or 1, metadata, slot)
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param itemName string item name
---@return table
function OxInventory:getStashItemByName(stashName, itemName)
    local item = oxInventory:GetSlotWithItem(stashName, itemName)
    if item then
        item.amount = item.count
        item.info = item.metadata
        return item
    end
    return { amount = 0 }
end

---Label of an item
---@param item string item name
---@return string
function OxInventory:itemName(item)
    local itemData = oxInventory:Items(item)
    return itemData and itemData.label or string.format("Item Not Found! %s", item)
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function OxInventory:itemExists(item)
    return type(item) == "string" and oxInventory:Items(item) ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param itemname string item name
---@return table
function OxInventory:getItemByName(xPlayer, itemname)
    local item = oxInventory:GetSlotWithItem(tgiLib.getSource(xPlayer), itemname)
    if not item then return { amount = 0 } end
    item.amount = item.count
    item.info = item.metadata
    return item
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function OxInventory:getItemBySlot(xPlayer, slot)
    local item = oxInventory:GetSlot(tgiLib.getSource(xPlayer), slot)
    if not item then return end
    item.amount = item.count
    item.info = item.metadata
    return item
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function OxInventory:search(xPlayer, search, item, metadata)
    local src = tgiLib.getSource(xPlayer)
    return oxInventory:Search(src, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param _ string
---@param slot number
---@param metadata table
---@return boolean
function OxInventory:SetMetadata(xPlayer, _, slot, metadata)
    local src = tgiLib.getSource(xPlayer)
    return oxInventory:SetMetadata(src, slot, metadata)
end

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function OxInventory:canCarryItems(xPlayer, items)
    local definitions = oxInventory:Items()
    local weight = 0
    for i = 1, #items do
        local definition = definitions[items[i].name]
        if not definition then return false end
        weight = weight + (definition.weight or 0) * items[i].amount
    end
    return oxInventory:CanCarryWeight(tgiLib.getSource(xPlayer), weight) == true
end

OxInventory:new():expose()
