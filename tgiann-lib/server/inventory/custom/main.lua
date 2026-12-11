-- All the code in the file is included as an example. You should edit these exports according to your own script.

if not configCore.custom.customInventory then return end

---Inventory functions for your own inventory script: edit the methods for it
---@class CustomInventory : Bridge
CustomInventory = Class("CustomInventory", Bridge)
local myInventory = exports["my-inventory-script"]

---@class CustomInventoryItem
---@field label string
---@field name string
---@field weight number

---@class CustomInventoryPlayerItem : CustomInventoryItem
---@field amount number
---@field slot number
---@field info table ## Metadata/info about the item

---Every item the inventory knows, by name
---@return table<string, CustomInventoryItem>
function CustomInventory:Items()
    return myInventory:Items()
end

---Every item the player carries
---@param xPlayer any
---@return table<string | number, CustomInventoryItem>
function CustomInventory:getPlayerItems(xPlayer)
    local src = tgiLib.getSource(xPlayer)
    return myInventory:GetPlayerItems(src)
end

---Takes an item from the player
---@param xPlayer any
---@param item string
---@param amount number
---@param slot number
---@return boolean
function CustomInventory:removeItem(xPlayer, item, amount, slot)
    local src = tgiLib.getSource(xPlayer)
    return myInventory:RemoveItem(src, item, amount, slot)
end

---Gives the player an item
---@param xPlayer any
---@param item string
---@param amount number
---@param slot number
---@param metadata table
---@return boolean
function CustomInventory:addItem(xPlayer, item, amount, slot, metadata)
    local src = tgiLib.getSource(xPlayer)
    return myInventory:AddItem(src, item, amount, slot, metadata)
end

---Puts an item into a stash
---@param stashName string
---@param item string
---@param amount number
---@param slot number
---@param metadata table
---@return boolean
function CustomInventory:addItemToStash(stashName, item, amount, slot, metadata)
    return myInventory:AddItemToSecondaryInventory("stash", stashName, item, amount, slot, metadata)
end

---Takes an item out of a stash
---@param stashName string
---@param item string
---@param amount number
---@param slot number
---@param metadata table
---@return boolean
function CustomInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return myInventory:RemoveItemFromSecondaryInventory("stash", stashName, item, amount, slot, metadata)
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string
---@param item string
---@return CustomInventoryPlayerItem|nil
function CustomInventory:getStashItemByName(stashName, item)
    return myInventory:GetItemByNameFromSecondaryInventory("stash", stashName, item)
end

---Whether the inventory knows the item
---@param item string
---@return boolean
function CustomInventory:itemExists(item)
    return type(item) == "string" and myInventory:Items(item) ~= nil
end

---Label of an item
---@param item string
---@return string
function CustomInventory:itemName(item)
    local itemData = myInventory:Items(item)
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer any
---@param item string
---@return CustomInventoryPlayerItem|nil
function CustomInventory:getItemByName(xPlayer, item)
    local src = tgiLib.getSource(xPlayer)
    return myInventory:GetItemByName(src, item)
end

---The item in a slot of the player's inventory
---@param xPlayer any
---@param slot number
---@return CustomInventoryPlayerItem|nil
function CustomInventory:getItemBySlot(xPlayer, slot)
    local src = tgiLib.getSource(xPlayer)
    return myInventory:GetItemBySlot(src, slot)
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function CustomInventory:search(xPlayer, search, item, metadata)
    local items = tgiLib.getPlayerItems(xPlayer)
    return inventory.search(items, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param item string
---@param slot number
---@param metadata table
---@return boolean
function CustomInventory:SetMetadata(xPlayer, item, slot, metadata)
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
---@diagnostic disable-next-line: unused-local
function CustomInventory:canCarryItems(xPlayer, items)
    -- edit for your inventory: a combined weight / space check of the items
    return true
end

CustomInventory:new():expose()
