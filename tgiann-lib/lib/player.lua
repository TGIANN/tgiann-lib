-- tgiLib.getPlayer(source) in a script (server): the player as a TgiPlayer. Loaded into every script by init.lua.
--
--     local player = tgiLib.getPlayer(source)
--     if not player then return end
--     if player:getMoney("cash") >= price then player:removeMoney("cash", price) end
--     local xPlayer = player:getFrameworkPlayer() -- the framework's own object, only for what the lib has no method for
--
-- The instance holds only source and cid; every method goes to the lib with it and the lib looks the framework's
-- player up there, so the framework object is never copied through the export. Keep it for one handler, not across
-- a character change (cid stays the old one). tgiLib.X(player, ...) works too, and tgiLib.X(xPlayer, ...) with a
-- framework player as before.

-- the bridges of the frameworks take different arguments (ESX has no gangs, standalone notif takes a server id)
---@diagnostic disable: redundant-parameter

---@class TgiPlayer
---@field source integer server id
---@field cid string character id (citizenid / identifier)
---@field tgiPlayer true
local TgiPlayer = {}

-- A key the class does not have (`player.PlayerData`, `player.getGroup()`) is read from the framework's player, so
-- code written for the framework object keeps working, with one warning per key: it copies the whole framework object
-- through the export on every read. Write `player:getFrameworkPlayer().X` (or a lib method) there.
local warned = {}
local meta = {
    __index = function(self, key)
        local method = TgiPlayer[key]
        if method ~= nil then return method end
        local framework = tgiLib.getFrameworkPlayerOf(self)
        local value = framework and framework[key]
        if value ~= nil and not warned[key] then
            warned[key] = true
            -- a script may load tgiann-lib without ox_lib
            local warn = lib and lib.print and lib.print.warn or print
            warn(("TgiPlayer.%s comes from the framework's player (tgiann-lib), use player:getFrameworkPlayer().%s"):format(tostring(key), tostring(key)))
        end
        return value
    end,
}

---Server id of the player
---@return integer
function TgiPlayer:getSource() return self.source end

---Character id (citizenid / identifier)
---@return string
function TgiPlayer:getCid() return self.cid end

---The framework's own player object (ESX xPlayer, QBCore / Qbox Player), nil when the player left or another
---character is loaded on the server id now
---@return table?
function TgiPlayer:getFrameworkPlayer() return tgiLib.getFrameworkPlayerOf(self) end

---Balance of an account
---@param account string "cash", "bank"...
---@return number
function TgiPlayer:getMoney(account) return tgiLib.getMoney(self, account) end

---Adds money to an account
---@param account string "cash", "bank"...
---@param amount integer
---@param reason? string the framework's money log text (default: the calling resource)
function TgiPlayer:addMoney(account, amount, reason) return tgiLib.addMoney(self, account, amount, reason) end

---Takes money from an account when the balance covers it
---@param account string "cash", "bank"...
---@param amount integer
---@param reason? string the framework's money log text (default: the calling resource)
---@return boolean
function TgiPlayer:removeMoney(account, amount, reason) return tgiLib.removeMoney(self, account, amount, reason) end

---Sets the balance of an account
---@param account string "cash", "bank"...
---@param amount integer
---@param reason? string
function TgiPlayer:setMoney(account, amount, reason) return tgiLib.setMoney(self, account, amount, reason) end

---The framework's player data
---@return table
function TgiPlayer:getPlayerData() return tgiLib.getPlayerData(self) end

---Shows a notification on the player's screen
---@param text string
---@param msgType? string "primary" when nil
---@param time? integer ms, 5000 when nil
function TgiPlayer:notif(text, msgType, time) return tgiLib.notif(self, text, msgType, time) end

---The framework's own job table of the player
---@return table
function TgiPlayer:getJob() return tgiLib.getJob(self) end

---Sets the player's job
---@param name string job name
---@param grade? integer job grade (0 when nil)
function TgiPlayer:setJob(name, grade) return tgiLib.setJob(self, name, grade) end

---Sets the on duty state of the player's job
---@param onDuty boolean
function TgiPlayer:setJobDuty(onDuty) return tgiLib.setJobDuty(self, onDuty) end

---The framework's own gang table of the player
---@return table
function TgiPlayer:getGang() return tgiLib.getGang(self) end

---First and last name of the character
---@return string
function TgiPlayer:getCharacterName() return tgiLib.getCharacterName(self) end

---The character's name with the last name shortened
---@return string
function TgiPlayer:getCharacterCensoredName() return tgiLib.getCharacterCensoredName(self) end

---First name of the character
---@return string
function TgiPlayer:getCharacterFristname() return tgiLib.getCharacterFristname(self) end

---Last name of the character
---@return string
function TgiPlayer:getCharacterLastname() return tgiLib.getCharacterLastname(self) end

---Every item of the player as the framework keeps them
---@return table
function TgiPlayer:getPlayerAllItems() return tgiLib.getPlayerAllItems(self) end

---The player's job in the common shape
---@return JobData
function TgiPlayer:GetJobData() return tgiLib.GetJobData(self) end

---The player's gang in the common shape
---@return GangData
function TgiPlayer:GetGangData() return tgiLib.GetGangData(self) end

---Whether the player's job passes the job filter
---@param filter string|string[]|table<string, boolean|integer|integer[]> a name, names, or name = true / min grade / grades
---@return boolean
function TgiPlayer:HasJobAndGrade(filter) return tgiLib.HasJobAndGrade(self, filter) end

---Whether the player's gang passes the gang filter
---@param filter string|string[]|table<string, boolean|integer|integer[]> a name, names, or name = true / min grade / grades
---@return boolean
function TgiPlayer:HasGangAndGrade(filter) return tgiLib.HasGangAndGrade(self, filter) end

---Every item the player carries
---@return table
function TgiPlayer:getPlayerItems() return tgiLib.getPlayerItems(self) end

---Gives the player an item
---@param item string item name
---@param amount integer
---@param slot? integer
---@param metadata? table
---@return boolean
function TgiPlayer:addItem(item, amount, slot, metadata) return tgiLib.addItem(self, item, amount, slot, metadata) end

---Takes an item from the player
---@param item string item name
---@param amount integer
---@param slot? integer any slot when nil
---@return boolean
function TgiPlayer:removeItem(item, amount, slot) return tgiLib.removeItem(self, item, amount, slot) end

---First stack of an item the player carries ({ amount = 0 } when there is none)
---@param item string item name
---@return table
function TgiPlayer:getItemByName(item) return tgiLib.getItemByName(self, item) end

---The item in a slot of the player's inventory
---@param slot integer
---@return table?
function TgiPlayer:getItemBySlot(slot) return tgiLib.getItemBySlot(self, slot) end

---Searches the player's items: "count" gives the amount, "slots" the stacks holding the item
---@param mode "slots"|"count"
---@param item any
---@param metadata? table|string|number|boolean
---@return any
function TgiPlayer:search(mode, item, metadata) return tgiLib.search(self, mode, item, metadata) end

---Replaces the metadata of the item in a slot
---@param item string
---@param slot number
---@param metadata table
---@return boolean
function TgiPlayer:SetMetadata(item, slot, metadata) return tgiLib.SetMetadata(self, item, slot, metadata) end

---Writes the player's items into the framework's player data
---@param itemType string
---@param items table
function TgiPlayer:SetPlayerInventoryItems(itemType, items) return tgiLib.SetPlayerInventoryItems(self, itemType, items) end

---Whether all the items fit together (one trade, one reward)
---@param items { name: string, amount: integer, info?: table }[]
---@return boolean
function TgiPlayer:canCarryItems(items) return tgiLib.canCarryItems(self, items) end

---The loaded player on a server id, nil when it has no character
---@param source integer|string|nil server id (nil, as from a failed tonumber, gives nil)
---@return TgiPlayer?
function tgiLib.getPlayer(source)
    local ref = tgiLib.getPlayerRef(source)
    return ref and setmetatable(ref, meta)
end
