if not config.core_inventory then return end

---Client inventory functions for core_inventory
---@class CoreInventory : Bridge
CoreInventory = Class("CoreInventory", Bridge)
local coreInventory = exports[configCore.frameworkConfig.coreInventoryScriptName]
local itemList = nil

---Every item the inventory knows, by name
---@return table<string, table>
function CoreInventory:Items()
    if itemList == nil then
        itemList = lib.callback.await("tgicann-core:inventory:core_inventory:getItemsList", false)
    end
    return itemList
end

---Every item this client's player carries
---@return table
function CoreInventory:getPlayerItems()
    return coreInventory:getInventory()
end

---Label of an item
---@param item string item name
---@return string
function CoreInventory:itemName(item)
    local itemData = tgiLib.Items()[item]
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function CoreInventory:itemExists(item)
    return self:Items()[item] ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function CoreInventory:item(item)
    local itemData = tgiLib.Items()[item]
    return itemData
end

-- item hooks: core_inventory pushes the player "content" inventory to the client on every
-- change, the snapshot diff emits add/remove events (first sync only seeds the snapshot)
RegisterNetEvent("core_inventory:client:sync")
AddEventHandler("core_inventory:client:sync", function(inventory, data)
    if type(inventory) ~= "string" or type(data) ~= "table" then return end
    if inventory:match("^([^%-]+)") ~= "content" then return end
    tgiLib.itemHooks.diffSnapshot(data.content)
end)

CoreInventory:new():expose()
