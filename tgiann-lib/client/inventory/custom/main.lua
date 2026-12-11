-- All the code in the file is included as an example. You should edit these exports according to your own script.

if not configCore.custom.customInventory then return end

---Client inventory functions for your own inventory script: edit the methods for it
---@class CustomInventory : Bridge
CustomInventory = Class("CustomInventory", Bridge)
local myInventory = exports["my-inventory-script"]

---Every item the inventory knows, by name
---@return CustomInventoryItem[]
function CustomInventory:Items()
    return myInventory:Items()
end

---Every item this client's player carries
---@return CustomInventoryPlayerItem[]
function CustomInventory:getPlayerItems()
    return myInventory:GetPlayerItems()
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

---Definition (label, weight...) of an item
---@param item string
---@return CustomInventoryItem|nil
function CustomInventory:item(item)
    local itemData = myInventory:Items(item)
    return itemData
end

-- Item hooks: report item changes so the tgiLib:Client:OnItemAdded / OnItemRemoved
-- events keep working for tgiann scripts. Either forward your inventory's own events:
--     tgiLib.itemHooks.emit(itemName, totalCount, added) -- totalCount = new total, nil if unknown
-- or push a full snapshot after every change and let the diff emit the events:
--     tgiLib.itemHooks.diffSnapshot(myInventory:GetPlayerItems())

CustomInventory:new():expose()
