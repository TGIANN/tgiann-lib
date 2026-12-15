-- server: money of a character by citizenid on every framework, online (the framework's money calls) or not
-- (ai-core: its ledger; QBCore / ESX: the money JSON of players / users; Kora: its offline player, which saves through
-- Kora's own locked storage). `reason` defaults to the calling resource.

-- Kora keeps deleted characters in `players` (deleted_at set)
local LIVE = config.kora and " AND `deleted_at` IS NULL" or ""

---@param account string
---@return string|nil tableName, string|nil idColumn, string|nil moneyColumn, string|nil key
local function offlineColumn(account)
    if config.framework == "qb" then return "players", "citizenid", "money", account end
    if config.framework == "esx" then return "users", "identifier", "accounts", account == "cash" and "money" or account end
end

---The money types the framework defines (keyed by name), nil when it does not tell
---@return table?
local function frameworkMoneyTypes()
    if config.framework == "esx" then
        local esxConfig = myFramework.GetConfig and myFramework.GetConfig()
        return type(esxConfig) == "table" and esxConfig.Accounts or nil
    end
    if config.framework == "qb" then
        local money = type(myFramework.Config) == "table" and myFramework.Config.Money
        return type(money) == "table" and money.MoneyTypes or nil
    end
end

---Kora: the citizenids whose offline player is being loaded and saved by this lib
---@type table<string, true>
local koraWriting = {}

---Kora writes player rows from its own queue, so a raw UPDATE could be overwritten by a save still pending. A credit
---goes through Kora's atomic `addOfflineMoney` (one locked UPDATE); Kora has no atomic offline debit, so a debit loads
---Kora's offline player and saves it under Kora's write lock. That lock refuses a second writer ("busy"), so this
---lib's own changes to one character wait for each other.
---@param citizenId string
---@param account string
---@param delta number
---@return number|false balance
local function changeKoraOffline(citizenId, account, delta)
    while koraWriting[citizenId] do Wait(0) end
    koraWriting[citizenId] = true
    local ok, balance = pcall(function()
        if delta > 0 then
            if not exports[configCore.frameworkConfig.koraScriptName]:addOfflineMoney(citizenId, account, delta) then return false end
            return tgiLib.GetMoneyByCid(citizenId, account) or false
        end
        local xOffline = myFramework.Functions.GetOfflinePlayerByCitizenId(citizenId)
        if not xOffline then return false end
        local changed
        if delta >= 0 then
            changed = xOffline.Functions.AddMoney(account, delta)
        else
            changed = xOffline.Functions.RemoveMoney(account, -delta)
        end
        if not changed or not xOffline.Functions.Save() then return false end
        return xOffline.Functions.GetMoney(account)
    end)
    koraWriting[citizenId] = nil
    if not ok then
        lib.print.error(("offline money change for %s failed: %s"):format(citizenId, balance))
        return false
    end
    return balance
end

---Changes the money JSON of an offline QBCore / ESX character; it only lands when nobody changed it in between and
---never goes below zero
---@param citizenId string
---@param account string
---@param delta number
---@return number|false balance
local function changeOffline(citizenId, account, delta)
    if config.kora then return changeKoraOffline(citizenId, account, delta) end
    local tableName, idColumn, column, key = offlineColumn(account)
    if not tableName then return false end
    local raw = MySQL.scalar.await(("SELECT `%s` FROM `%s` WHERE `%s` = ? LIMIT 1"):format(column, tableName, idColumn), { citizenId })
    if type(raw) ~= "string" then return false end
    local money = json.decode(raw)
    if type(money) ~= "table" then return false end
    -- a money type the framework does not define would be dropped at the next login (ESX) or exist for this
    -- character only (QBCore); without the framework's list, a type the row does not hold counts as unknown
    local known = frameworkMoneyTypes()
    if known then
        if known[key] == nil then return false end
    elseif money[key] == nil then
        return false
    end
    local balance = (tonumber(money[key]) or 0) + delta
    if balance < 0 then return false end
    money[key] = balance
    local affected = MySQL.update.await(("UPDATE `%s` SET `%s` = ? WHERE `%s` = ? AND `%s` = ?"):format(tableName, column, idColumn, column), { json.encode(money), citizenId, raw })
    return (affected or 0) > 0 and balance
end

---Balance of a character's account, online or not; nil when there is no such character
---@param citizenId string
---@param account string "cash", "bank" or another account
---@return number|nil
function tgiLib.GetMoneyByCid(citizenId, account)
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if xPlayer then return tgiLib.getMoney(xPlayer, account) end
    if config.framework == "aicore" then
        local character = AiLib.characters.get(tonumber(citizenId))
        return character and (character.money[account] or 0) or nil
    end
    local tableName, idColumn, column, key = offlineColumn(account)
    if not tableName then return nil end
    local raw = MySQL.scalar.await(("SELECT `%s` FROM `%s` WHERE `%s` = ?%s LIMIT 1"):format(column, tableName, idColumn, LIVE), { citizenId })
    local money = type(raw) == "string" and json.decode(raw) or nil
    return type(money) == "table" and (tonumber(money[key]) or 0) or nil
end

---Gives a character money, online or not
---@param citizenId string
---@param account string
---@param amount number
---@param reason? string
---@return number|false balance
function tgiLib.AddMoneyByCid(citizenId, account, amount, reason)
    if not IsMoneyAmount(amount) then return false end
    reason = reason or GetInvokingResource()
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if xPlayer then
        -- false: the framework refused it (an unknown money type)
        if tgiLib.addMoney(xPlayer, account, amount, reason) == false then return false end
        return tgiLib.getMoney(xPlayer, account)
    end
    if config.framework == "aicore" then
        local character = AiLib.characters.get(tonumber(citizenId))
        if not character or not AiLib.characters.addMoney(character.info.id, account, amount, reason).ok then return false end
        return (character.money[account] or 0) + amount
    end
    return changeOffline(citizenId, account, amount)
end

---Takes money from a character, online or not; false when it does not have it
---@param citizenId string
---@param account string
---@param amount number
---@param reason? string
---@return number|false balance
function tgiLib.RemoveMoneyByCid(citizenId, account, amount, reason)
    if not IsMoneyAmount(amount) then return false end
    reason = reason or GetInvokingResource()
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if xPlayer then
        if not tgiLib.removeMoney(xPlayer, account, amount, reason) then return false end
        return tgiLib.getMoney(xPlayer, account)
    end
    if config.framework == "aicore" then
        local character = AiLib.characters.get(tonumber(citizenId))
        local balance = character and character.money[account] or 0
        if not character or balance < amount then return false end
        if not AiLib.characters.removeMoney(character.info.id, account, amount, reason).ok then return false end
        return balance - amount
    end
    return changeOffline(citizenId, account, -amount)
end

---Moves money between two loaded players (ai-core: one ledger transfer); false when the sender does not have it
---@param xFrom table
---@param xTo table
---@param account string
---@param amount number
---@param reason? string
---@return boolean
function tgiLib.TransferMoney(xFrom, xTo, account, amount, reason)
    if not IsMoneyAmount(amount) then return false end
    reason = reason or GetInvokingResource()
    if config.framework == "aicore" then
        return AiLib.money.transfer({ source = tgiLib.getSource(xFrom), account = account }, { source = tgiLib.getSource(xTo), account = account }, amount, reason) == true
    end
    if not tgiLib.removeMoney(xFrom, account, amount, reason) then return false end
    tgiLib.addMoney(xTo, account, amount, reason)
    return true
end
