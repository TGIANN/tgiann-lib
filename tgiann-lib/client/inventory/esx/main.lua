if config.framework ~= "esx" then return end
if not config.defaultInventory then return end

---Client inventory functions for es_extended's own inventory
---@class EsxInventory : Bridge
EsxInventory = Class("EsxInventory", Bridge)

---Every item the inventory knows, by name
---@return table<string, table>
function EsxInventory:Items()
    return GlobalState.tgiannDefaultESXITems
end

---Every item this client's player carries
---@return table
function EsxInventory:getPlayerItems()
    return lib.callback.await("tgiann-lib:getPlayerESXInventory", false)
end

---Label of an item
---@param item string item name
---@return string
function EsxInventory:itemName(item)
    local itemData = GlobalState.tgiannDefaultESXITems[item]
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function EsxInventory:itemExists(item)
    local items = GlobalState.tgiannDefaultESXITems
    return items ~= nil and items[item] ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function EsxInventory:item(item)
    local itemData = GlobalState.tgiannDefaultESXITems[item]
    return itemData
end

-- item hooks: es_extended fires these on every add/remove (qs-inventory on esx included), count = new total
RegisterNetEvent("esx:addInventoryItem")
AddEventHandler("esx:addInventoryItem", function(itemName, totalCount)
    tgiLib.itemHooks.emit(itemName, totalCount, true)
end)

RegisterNetEvent("esx:removeInventoryItem")
AddEventHandler("esx:removeInventoryItem", function(itemName, totalCount)
    tgiLib.itemHooks.emit(itemName, totalCount, false)
end)

EsxInventory:new():expose()
