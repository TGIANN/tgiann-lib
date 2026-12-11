if config.framework ~= "aicore" then return end
if not config.defaultInventory then return end

---Client inventory functions for ai-core's inventory (ai-lib)
---@class AiCoreInventory : Bridge
AiCoreInventory = Class("AiCoreInventory", Bridge)
-- ai-core's inventory layer through ai-lib; item definitions come from ai-core's client mirror

---Every item the inventory knows, by name
---@return table<string, table>
function AiCoreInventory:Items()
    return AiLib.inventory.itemDefinitions()
end

---The player's items by slot from the inventory's client list; inventories without one are asked on the server
---(waits: call from a thread)
---@return table
function AiCoreInventory:getPlayerItems()
    local items = AiLib.inventory.itemsBySlot()
    if not items then return lib.callback.await("tgiann-lib:aicore:getPlayerItems", false) end
    for _, stack in pairs(items) do
        stack.amount = stack.count
        stack.info = stack.metadata
    end
    return items
end

---Label of an item
---@param item string item name
---@return string
function AiCoreInventory:itemName(item)
    local definition = AiLib.inventory.itemDefinition(item)
    if definition then
        return definition.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function AiCoreInventory:itemExists(item)
    return type(item) == "string" and AiLib.inventory.itemDefinition(item) ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function AiCoreInventory:item(item)
    return AiLib.inventory.itemDefinition(item)
end

-- item hooks: ai-core sends each change of an item total of the active inventory
AiLib.inventory.onCount(function(item, count, previous)
    tgiLib.itemHooks.emit(item, count, count > previous)
end)

AiCoreInventory:new():expose()
