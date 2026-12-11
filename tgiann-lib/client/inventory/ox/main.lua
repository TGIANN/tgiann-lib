if not config.ox_inventory then return end

---Client inventory functions for ox_inventory
---@class OxInventory : Bridge
OxInventory = Class("OxInventory", Bridge)
local oxInventory = exports[configCore.frameworkConfig.oxInventoryScriptName]

---Every item the inventory knows, by name
---@return table<string, table>
function OxInventory:Items()
    return oxInventory:Items()
end

---Every item this client's player carries
---@return table
function OxInventory:getPlayerItems()
    return oxInventory:GetPlayerItems()
end

---Label of an item
---@param item string item name
---@return string
function OxInventory:itemName(item)
    local itemData = oxInventory:Items(item)
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function OxInventory:itemExists(item)
    return type(item) == "string" and oxInventory:Items(item) ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function OxInventory:item(item)
    local itemData = oxInventory:Items(item)
    return itemData
end

-- item hooks: ox reports the new total on every amount change (may also fire while the inventory loads)
local itemCounts = {}
AddEventHandler("ox_inventory:itemCount", function(itemName, totalCount)
    local prev = itemCounts[itemName] or 0
    itemCounts[itemName] = totalCount
    if totalCount == prev then return end
    tgiLib.itemHooks.emit(itemName, totalCount, totalCount > prev)
end)

OxInventory:new():expose()
