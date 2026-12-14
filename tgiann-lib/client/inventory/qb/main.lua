if config.framework ~= "qb" then return end
if not config.defaultInventory then return end

---Client inventory functions for qb-inventory / Qbox's inventory
---@class QbInventory : Bridge
QbInventory = Class("QbInventory", Bridge)

---Every item the inventory knows, by name
---@return table<string, table>
function QbInventory:Items()
    return myFramework.Shared.Items
end

---Every item this client's player carries
---@return table
function QbInventory:getPlayerItems()
    return myFramework.Functions.GetPlayerData().items
end

---Label of an item
---@param item string item name
---@return string
function QbInventory:itemName(item)
    local itemData = myFramework.Shared.Items[item]
    if itemData then
        return itemData.label
    else
        return string.format("Item Not Found! %s", item)
    end
end

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function QbInventory:itemExists(item)
    return myFramework.Shared.Items[item] ~= nil
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function QbInventory:item(item)
    local itemData = myFramework.Shared.Items[item]
    return itemData
end

-- item hooks: qb keeps PlayerData.items in sync on every change (qs-inventory on qb included), tgiann-lib's framework
-- file reports it on every QBCore version; the snapshot diff turns it into per item add/remove events
AddEventHandler("tgiLib:Client:SetPlayerData", function(playerData)
    tgiLib.itemHooks.diffSnapshot(playerData and playerData.items)
end)

QbInventory:new():expose()
