-- server: money of a character by citizenid on every framework, online (the framework's money calls) or not
-- (ai-core: its ledger; QBCore / ESX: the money JSON of players / users). `reason` defaults to the calling resource.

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

---Changes the money JSON of an offline QBCore / ESX character; it only lands when nobody changed it in between and
---never goes below zero
---@param citizenId string
---@param account string
---@param delta number
---@return number|false balance
local function changeOffline(citizenId, account, delta)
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
    local raw = MySQL.scalar.await(("SELECT `%s` FROM `%s` WHERE `%s` = ? LIMIT 1"):format(column, tableName, idColumn), { citizenId })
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
    reason = reason or GetInvokingResource()
    if config.framework == "aicore" then
        return AiLib.money.transfer({ source = tgiLib.getSource(xFrom), account = account }, { source = tgiLib.getSource(xTo), account = account }, amount, reason) == true
    end
    if not tgiLib.removeMoney(xFrom, account, amount, reason) then return false end
    tgiLib.addMoney(xTo, account, amount, reason)
    return true
end
