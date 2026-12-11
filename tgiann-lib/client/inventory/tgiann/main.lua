if not config["tgiann-inventory"] then return end

---Client inventory functions for tgiann-inventory
---@class TgiannInventory : Bridge
TgiannInventory = Class("TgiannInventory", Bridge)
local inventoryName = configCore.frameworkConfig.tgiannInventoryScriptName
local tgiannInventory = exports[inventoryName]

---@type table<string, true>? lowercase names the inventory knows; read once, kept by its own itemList event
local knownNames

---@param list table? the inventory's item list by name
local function setKnownNames(list)
    local names = {}
    for name in pairs(list) do names[name] = true end
    knownNames = names
end

-- local event of tgiann-inventory: after its start and after every item edit in its admin panel
AddEventHandler("tgiann-inventory:itemList", function(list)
    if type(list) == "table" then setKnownNames(list) end
end)

AddEventHandler("onResourceStop", function(resource)
    if resource == inventoryName then knownNames = nil end
end)

-- the inventory rebuilt its items from its admin panel data (it fires no itemList for that): read the names again
AddEventHandler("tgiann-lib:adminPanel:ready", function(resource)
    if resource == inventoryName then knownNames = nil end
end)

---@param item any
---@return boolean
local function isKnown(item)
    if type(item) ~= "string" then return false end
    if not knownNames then
        if GetResourceState(inventoryName) ~= "started" then return false end
        local list = tgiannInventory:Items()
        if type(list) ~= "table" then return false end
        setKnownNames(list)
    end
    ---@cast knownNames table<string, true>
    return knownNames[item:lower()] == true
end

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

---Whether the inventory knows the item
---@param item string item name
---@return boolean
function TgiannInventory:itemExists(item)
    return isKnown(item)
end

---Label of an item
---@param item string item name
---@return string
function TgiannInventory:itemName(item)
    if not self:itemExists(item) then return string.format("Item Not Found! %s", item) end
    return tgiannInventory:Items(item).label
end

---Definition (label, weight...) of an item
---@param item string item name
---@return table?
function TgiannInventory:item(item)
    if not self:itemExists(item) then return nil end
    return tgiannInventory:Items(item)
end

-- item hooks: fired on every add/remove including weapons, the item carries the direction;
-- the new total is not reported (query tgiLib.getPlayerItems() if you need it)
RegisterNetEvent("tgiann-inventory:itemAddRemoveLog")
AddEventHandler("tgiann-inventory:itemAddRemoveLog", function(item)
    if type(item) ~= "table" or not item.name then return end
    tgiLib.itemHooks.emit(item.name, nil, item.itemAddRemoveLog == "added")
end)

TgiannInventory:new():expose()
