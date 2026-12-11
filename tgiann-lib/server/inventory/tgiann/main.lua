if not config["tgiann-inventory"] then return end

---Inventory functions for tgiann-inventory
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

---Console error for a tgiann-inventory function the framework lacks (its installation steps were skipped)
---@param functionName string
local function installationIncomplete(functionName)
    lib.print.error(string.format("Function Not Found! [%s]", functionName))
    lib.print.error("Installation incomplete! https://docs.tgiann.com/scripts/tgiann-inventory/guides/installation")
end

---Every item the inventory knows, by name
---@return table<string, table>
function TgiannInventory:Items()
    return tgiannInventory:Items()
end

---Every item the player carries
---@param xPlayer table the framework's player object
---@return table
function TgiannInventory:getPlayerItems(xPlayer)
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:GetPlayerItems(src)
end

---Takes an item from the player
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@return boolean
function TgiannInventory:removeItem(xPlayer, item, amount, slot)
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:RemoveItem(src, item, amount, slot)
end

---Gives the player an item
---@param xPlayer table the framework's player object
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean false for an item the inventory does not know (its AddItem errors on one)
function TgiannInventory:addItem(xPlayer, item, amount, slot, metadata)
    if not isKnown(item) then return false end
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:AddItem(src, item, amount, slot, metadata)
end

---Puts an item into a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean false for an item the inventory does not know
function TgiannInventory:addItemToStash(stashName, item, amount, slot, metadata)
    if not isKnown(item) then return false end
    return exports["tgiann-inventory"]:AddItemToSecondaryInventory("stash", stashName, item, amount, slot, metadata)
end

---Takes an item out of a stash
---@param stashName string stash id
---@param item string item name
---@param amount integer
---@param slot? integer slot (any slot when nil)
---@param metadata? table item metadata
---@return boolean
function TgiannInventory:removeItemFromStash(stashName, item, amount, slot, metadata)
    return exports["tgiann-inventory"]:RemoveItemFromSecondaryInventory("stash", stashName, item, amount, slot, metadata)
end

---First stack of an item in a stash ({ amount = 0 } when there is none)
---@param stashName string stash id
---@param item string item name
---@return table
function TgiannInventory:getStashItemByName(stashName, item)
    return exports["tgiann-inventory"]:GetItemByNameFromSecondaryInventory("stash", stashName, item)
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

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param xPlayer table the framework's player object
---@param item string item name
---@return table
function TgiannInventory:getItemByName(xPlayer, item)
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:GetItemByName(src, item)
end

---The item in a slot of the player's inventory
---@param xPlayer table the framework's player object
---@param slot integer
---@return table?
function TgiannInventory:getItemBySlot(xPlayer, slot)
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:GetItemBySlot(src, slot)
end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param xPlayer any
---@param search "slots" | "count"
---@param item any
---@param metadata table | string | number | boolean
---@return any
function TgiannInventory:search(xPlayer, search, item, metadata)
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:Search(src, search, item, metadata)
end

---Replaces the metadata of the item in a slot
---@param xPlayer any
---@param item string
---@param slot number
---@param metadata table
---@return boolean
function TgiannInventory:SetMetadata(xPlayer, item, slot, metadata)
    local src = tgiLib.getSource(xPlayer)
    return tgiannInventory:SetItemData(src, item, slot, metadata)
end

---Writes the player's items into the framework's player data
---@param xPlayer table the framework's player object
---@param itemType string
---@param items table
function TgiannInventory:SetPlayerInventoryItems(xPlayer, itemType, items)
    -- ai-core keeps no copy of the items: its inventory layer reads tgiann-inventory itself
    if config.framework == "aicore" then return end
    if config.framework == "qb" then
        if not xPlayer.Functions.SetPlayerInventoryItems then
            return lib.print.error("'SetPlayerInventoryItems' function was not found. Make sure the 'QBCore:Server:PlayerLoaded' event is triggered when your character is loaded or try reinstalling your qb-core/qbx-core")
        end

        xPlayer.Functions.SetPlayerInventoryItems(itemType, items)
    else
        if not xPlayer.SetPlayerInventoryItems then return installationIncomplete("SetPlayerInventoryItems") end
        xPlayer.SetPlayerInventoryItems(itemType, items)
    end
end

---Whether all the items fit together (one trade, one reward)
---@param xPlayer table
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function TgiannInventory:canCarryItems(xPlayer, items)
    return tgiannInventory:CanCarryItems(tgiLib.getSource(xPlayer), items) == true
end

TgiannInventory:new():expose()

if config.framework == "esx" then
    local esxConfig = tgiLib.core.GetConfig()
    if esxConfig.PlayerFunctionOverride ~= "tgiann_inventory" then
        -- es_extended player methods tgiann-inventory takes over: each entry gets the player object and returns the method
        local ESXOverrides = {
            SetPlayerInventoryItems = function(self)
                return function(itemType, items)
                    self[itemType] = items
                end
            end,

            getInventory = function(self)
                ---@diagnostic disable-next-line: unused-local
                return function(minimal)
                    local inventory = exports["tgiann-inventory"]:GetPlayerItems(self.source)
                    if not inventory then return {} end
                    for _, v in pairs(inventory) do
                        v.count = v.amount
                    end
                    return inventory
                end
            end,

            ---@diagnostic disable-next-line: unused-local
            getLoadout = function(self)
                return function()
                    return {}
                end
            end,

            getInventoryItem = function(self)
                return function(name, metadata)
                    local item = exports["tgiann-inventory"]:GetItemByName(self.source, name, metadata)
                    if not item then return { count = 0 } end
                    item.count = item.amount
                    return item
                end
            end,

            addInventoryItem = function(self)
                return function(name, count, metadata, slot)
                    return exports["tgiann-inventory"]:AddItem(self.source, name, count or 1, slot, metadata)
                end
            end,

            removeInventoryItem = function(self)
                return function(name, count, metadata, slot)
                    return exports["tgiann-inventory"]:RemoveItem(self.source, name, count, slot, metadata)
                end
            end,

            setInventoryItem = function(self)
                ---@diagnostic disable-next-line: unused-local
                return function(name, count, metadata)
                    return exports["tgiann-inventory"]:SetItem(self.source, name, count)
                end
            end,

            canCarryItem = function(self)
                ---@diagnostic disable-next-line: unused-local
                return function(name, count, metadata)
                    return exports["tgiann-inventory"]:CanCarryItem(self.source, name, count)
                end
            end,

            ---@diagnostic disable-next-line: unused-local
            canSwapItem = function(self)
                ---@diagnostic disable-next-line: unused-local
                return function(firstItem, firstItemCount, testItem, testItemCount)
                    return true
                end
            end,

            setMaxWeight = function(self)
                return function(newWeight)
                    self.maxWeight = newWeight
                    self.triggerEvent("esx:setMaxWeight", self.maxWeight)
                    exports["tgiann-inventory"]:SetMaxWeight(self.source, newWeight)
                end
            end,

            ---@diagnostic disable-next-line: unused-local
            addWeapon = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            addWeaponComponent = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            addWeaponAmmo = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            updateWeaponAmmo = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            setWeaponTint = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            getWeaponTint = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            removeWeapon = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            removeWeaponComponent = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            removeWeaponAmmo = function(self)
                return function() end
            end,

            ---@diagnostic disable-next-line: unused-local
            hasWeaponComponent = function(self)
                return function()
                    return false
                end
            end,

            ---@diagnostic disable-next-line: unused-local
            hasWeapon = function(self)
                return function()
                    return false
                end
            end,

            hasItem = function(self)
                ---@diagnostic disable-next-line: unused-local
                return function(name, metadata)
                    return exports["tgiann-inventory"]:HasItem(self.source, name)
                end
            end,

            ---@diagnostic disable-next-line: unused-local
            getWeapon = function(self)
                return function() end
            end
        }
        tgiLib.core.RegisterPlayerFunctionOverrides("tgiann_inventory", ESXOverrides)
        tgiLib.core.SetPlayerFunctionOverride("tgiann_inventory")
    end
elseif config.framework == "qb" then
    if not tgiLib.core.Functions.AddPlayerMethod then
        lib.print.error("'Functions.AddPlayerMethod' not found! Make sure you have this function in your QB or QBOX. Try reinstalling your qb-core/qbx_core")
    end
end

SetTimeout(2500, function()
    local isStarted = IsResourceStarted("tgiann-inventory")
    if isStarted then return end
    tgiLib.SpamError("tgiann-inventory resource is not started! Please check your server console for errors or ensure the resource is started in your server configuration.")
end)
