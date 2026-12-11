if config.framework ~= "esx" then return end
if not config.defaultInventory then return end

---Inventory functions for es_extended's own inventory
---@class EsxInventory : Bridge
EsxInventory = Class("EsxInventory", Bridge)

CreateThread(function()
    Wait(2000)
    while not next(myFramework.Items) do
        lib.print.error("ESX item list is empty, will try to get item list again 2 seconds later")
        Wait(2000)
        myFramework = exports[configCore.frameworkConfig.esxScriptName]:getSharedObject()
    end
    lib.print.info("ESX item list loaded")
    GlobalState.tgiannDefaultESXITems = myFramework.Items
end)

---Every item the inventory knows, by name
---@return table<string, table>
function EsxInventory:Items()
    return GlobalState.tgiannDefaultESXITems
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function EsxInventory:getPlayerItems(xPlayer)
    return xPlayer.getInventory()
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@return boolean
function EsxInventory:removeItem(xPlayer, item, amount)
    local _amount = amount or 1
    local itemData = xPlayer.getInventoryItem(item)
    if itemData and itemData.count >= _amount then
        xPlayer.removeInventoryItem(itemData.name, _amount)
        return true
    else
        return false
    end
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function EsxInventory:addItemToStash(stashName, item, amount, slot, metadata)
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
function EsxInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    lib.print.error("Your inventory does not support adding and deleting stash items.")
    return false
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param itemName string item name
---@return table
---@diagnostic disable-next-line: duplicate-set-field, unused-local
function EsxInventory:getStashItemByName(stashName, itemName)
    lib.print.error("Your inventory does not support adding and deleting stash items.")
    return { amount = 0 }
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function EsxInventory:addItem(xPlayer, item, amount, slot, metadata)
    xPlayer.addInventoryItem(item, amount, slot, metadata)
    return true
end

---Label of an item
---@param item string item name
---@return string
function EsxInventory:itemName(item)
    -- ESX prints a warning for an unknown name
    if not self:itemExists(item) then return string.format("Item Not Found! %s", item) end
    return myFramework.GetItemLabel(item)
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function EsxInventory:itemExists(item)
    return myFramework.Items[item] ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param item string item name
---@return table
function EsxInventory:getItemByName(xPlayer, item)
    local itemData = xPlayer.getInventoryItem(item)
    if itemData then
        itemData.amount = itemData.count
        return itemData
    else
        return { amount = 0 }
    end
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function EsxInventory:search(xPlayer, search, item, metadata)
    local items = tgiLib.getPlayerItems(xPlayer)
    return inventory.search(items, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param item string
---@param slot number
---@param metadata table
---@return boolean
function EsxInventory:SetMetadata(xPlayer, item, slot, metadata)
    local removed = tgiLib.removeItem(xPlayer, item, 1, slot)
    if removed then
        return tgiLib.addItem(xPlayer, item, 1, slot, metadata)
    end
    return false
end

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function EsxInventory:canCarryItems(xPlayer, items)
    -- ESX's weight: carried + the items' total under the player's limit
    local weight = xPlayer.getWeight()
    for i = 1, #items do
        local definition = tgiLib.core.Items[items[i].name]
        if not definition then return false end
        weight = weight + (definition.weight or 0) * items[i].amount
    end
    return weight <= xPlayer.getMaxWeight()
end

EsxInventory:new():expose()
