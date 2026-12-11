if config.framework ~= "aicore" then return end
if not config.defaultInventory then return end

---Inventory functions for ai-core's inventory (ai-lib)
---@class AiCoreInventory : Bridge
AiCoreInventory = Class("AiCoreInventory", Bridge)
-- ai-core's inventory layer through ai-lib: the inventory ai-core picked (ai-inventory, ox_inventory, qb-inventory, ...)

---ai-core stack -> the item shape tgiann scripts read (amount / info next to count / metadata)
---@param stack table|nil { name, label, count, slot, metadata }
local function toItem(stack)
    if not stack then return nil end
    stack.amount = stack.count
    stack.info = stack.metadata
    return stack
end

---@param inv number|string player source or stash name
---@return table<number, table> items by slot
local function itemsBySlot(inv)
    local items = AiLib.inventory.itemsBySlot(inv)
    for _, stack in pairs(items) do toItem(stack) end
    return items
end

---@param inv number|string
---@param name string
local function firstStack(inv, name)
    return toItem(AiLib.inventory.firstStack(inv, name)) or { amount = 0 }
end

---Every item the inventory knows, by name
---@return table<string, table>
function AiCoreInventory:Items()
    return AiLib.inventory.getItemDefinitions()
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function AiCoreInventory:getPlayerItems(xPlayer)
    return itemsBySlot(tgiLib.getSource(xPlayer))
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@return boolean
function AiCoreInventory:removeItem(xPlayer, item, amount, slot)
    return AiLib.inventory.removeItem(tgiLib.getSource(xPlayer), item, amount or 1, nil, slot)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function AiCoreInventory:addItem(xPlayer, item, amount, slot, metadata)
    return AiLib.inventory.addItem(tgiLib.getSource(xPlayer), item, amount or 1, metadata, slot)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function AiCoreInventory:addItemToStash(stashName, item, amount, slot, metadata)
    return AiLib.inventory.addItem(stashName, item, amount or 1, metadata, slot)
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function AiCoreInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return AiLib.inventory.removeItem(stashName, item, amount or 1, metadata, slot)
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param itemName string item name
---@return table
function AiCoreInventory:getStashItemByName(stashName, itemName)
    return firstStack(stashName, itemName)
end

---Label of an item
---@param item string item name
---@return string
function AiCoreInventory:itemName(item)
    local definition = AiLib.inventory.getItemDefinition(item)
    return definition and definition.label or "Item Not Found; " .. item
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function AiCoreInventory:itemExists(item)
    return type(item) == "string" and AiLib.inventory.getItemDefinition(item) ~= nil
end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param itemName string item name
---@return table
function AiCoreInventory:getItemByName(xPlayer, itemName)
    return firstStack(tgiLib.getSource(xPlayer), itemName)
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function AiCoreInventory:getItemBySlot(xPlayer, slot)
    return itemsBySlot(tgiLib.getSource(xPlayer))[slot]
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function AiCoreInventory:search(xPlayer, search, item, metadata)
    return inventory.search(tgiLib.getPlayerItems(xPlayer), search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param _ string
---@param slot number
---@param metadata table
---@return boolean
function AiCoreInventory:SetMetadata(xPlayer, _, slot, metadata)
    return AiLib.inventory.setItemMetadata(tgiLib.getSource(xPlayer), slot, metadata)
end

-- client tgiLib.getPlayerItems for inventories without a client item list (ai-core's GetItems answers nil)
lib.callback.register("tgiann-lib:aicore:getPlayerItems", function(source)
    return itemsBySlot(source)
end)

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function AiCoreInventory:canCarryItems(xPlayer, items)
    -- ai-core's inventory layer: weight and space shared (an inventory without a combined check is asked per item)
    local list = {}
    for i = 1, #items do list[i] = { name = items[i].name, count = items[i].amount, metadata = items[i].info } end
    return AiLib.inventory.canCarryItems(tgiLib.getSource(xPlayer), list) == true
end

AiCoreInventory:new():expose()
