if config.framework ~= "qb" then return end
if not config.defaultInventory then return end

---Inventory functions for qb-inventory / Qbox's inventory
---@class QbInventory : Bridge
QbInventory = Class("QbInventory", Bridge)

---Every item the inventory knows, by name
---@return table<string, table>
function QbInventory:Items()
    return myFramework.Shared.Items
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function QbInventory:getPlayerItems(xPlayer)
    return xPlayer.PlayerData.items
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@return boolean
function QbInventory:removeItem(xPlayer, item, amount, slot)
    return xPlayer.Functions.RemoveItem(item, amount, slot)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function QbInventory:addItem(xPlayer, item, amount, slot, metadata)
    return xPlayer.Functions.AddItem(item, amount, slot, metadata)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function QbInventory:addItemToStash(stashName, item, amount, slot, metadata)
    return exports["qb-inventory"]:AddItem(stashName, item, amount, slot, metadata)
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function QbInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return exports["qb-inventory"]:RemoveItem(stashName, item, amount, slot, metadata)
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param item string item name
---@return table
function QbInventory:getStashItemByName(stashName, item)
    local stash = exports["qb-inventory"]:GetInventory(stashName)
    if not stash then return { amount = 0 } end
    return exports["qb-inventory"]:GetFirstSlotByItem(stash.items, item)
end

---Label of an item
---@param item string item name
---@return string
function QbInventory:itemName(item)
    local itemData = myFramework.Shared.Items[item]
    return itemData and itemData.label or string.format("Item Not Found! %s", item)
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function QbInventory:itemExists(item)
    return myFramework.Shared.Items[item] ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param itemName string item name
---@return table
function QbInventory:getItemByName(xPlayer, itemName)
    local item = xPlayer.Functions.GetItemByName(itemName)
    return item and item or { amount = 0 }
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function QbInventory:getItemBySlot(xPlayer, slot)
    return xPlayer.Functions.GetItemBySlot(slot)
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function QbInventory:search(xPlayer, search, item, metadata)
    local items = tgiLib.getPlayerItems(xPlayer)
    return inventory.search(items, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param item string
---@param slot number
---@param metadata table
---@return boolean
function QbInventory:SetMetadata(xPlayer, item, slot, metadata)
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
function QbInventory:canCarryItems(xPlayer, items)
    -- this inventory has no combined check: each item on its own
    for i = 1, #items do
        if not exports["qb-inventory"]:CanAddItem(tgiLib.getSource(xPlayer), items[i].name, items[i].amount) then return false end
    end
    return true
end

QbInventory:new():expose()
