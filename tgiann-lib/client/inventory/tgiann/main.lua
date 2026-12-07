if not config["tgiann-inventory"] then return end

---Client inventory functions for tgiann-inventory
---@class TgiannInventory : Bridge
TgiannInventory = Class("TgiannInventory", Bridge)
local tgiannInventory = exports[configCore.frameworkConfig.tgiannInventoryScriptName]

---Every item the inventory knows, by name
---@return table<string, table>
function TgiannInventory:Items()
    return tgiannInventory:Items()
end

---Every item this client's player carries
---@return table
function TgiannInventory:getPlayerItems()
    return tgiannInventory:GetPlayerItems()
end

---Label of an item
---@param item string item name
---@return string
function TgiannInventory:itemName(item)
    local itemData = tgiannInventory:Items(item)
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function TgiannInventory:item(item)
    local itemData = tgiannInventory:Items(item)
    return itemData
end

-- item hooks: fired on every add/remove including weapons, the item carries the direction;
-- the new total is not reported (query tgiLib.getPlayerItems() if you need it)
RegisterNetEvent("tgiann-inventory:itemAddRemoveLog")
AddEventHandler("tgiann-inventory:itemAddRemoveLog", function(item)
    if type(item) ~= "table" or not item.name then return end
    tgiLib.itemHooks.emit(item.name, nil, item.itemAddRemoveLog == "added")
end)

TgiannInventory:new():expose()
