if config.framework ~= "esx" then return end

if GetResourceState(configCore.frameworkConfig.esxScriptName) ~= "started" then
    return tgiLib.SpamError(string.format("Start tgiann-lib after %s", configCore.frameworkConfig.esxScriptName))
end

local frameworkLoaded, frameworkObject = pcall(function()
    return exports[configCore.frameworkConfig.esxScriptName]:getSharedObject()
end)
if not frameworkLoaded then
    return tgiLib.SpamError("Your es_extented script is broken, please check your script. Check the part where your script starts in the console for errors. If your script has broken files, you will get this error.")
end
-- customer files (vehicle properties, inventory bridges) read this name
---@diagnostic disable-next-line: lowercase-global
myFramework = frameworkObject

---@class EsxFramework : Bridge
EsxFramework = Class("EsxFramework", Bridge)

---@param object table es_extended's shared object
function EsxFramework:constructor(object)
    self:super(object)
    self.aliases = {
        core = object,
        getFrameworkPlayer = object.GetPlayerFromId,
        GetPlayers = object.GetPlayers,
        getPlayerById = object.GetPlayerFromIdentifier,
    }
end

---ESX keeps no offline player object
---@param citizenId string character id (citizenid / identifier)
---@return table?
---@diagnostic disable-next-line: unused-local
function EsxFramework:getPlayerByIdOffline(citizenId)
    return nil
end

---Makes an item usable: cb(source, item) runs when a player uses it
---@param itemName string item name
---@param cb function
function EsxFramework:CreateUseableItem(itemName, cb)
    myFramework.RegisterUsableItem(itemName, function(source, item, itemData)
        if type(item) == "table" then itemData = item end
        if itemData?.metadata then itemData.info = itemData.metadata end
        if not itemData then itemData = { name = item } end
        cb(source, itemData)
    end)
end

-- account names es_extended does not define, each warned once
local warnedAccounts = {}

---The player's account, nil (with one console warning per name) when es_extended has no such account
---@param xPlayer table the framework's player object
---@param type string account name as es_extended knows it ("money", "bank"...)
---@return table?
local function getAccount(xPlayer, type)
    local account = xPlayer.getAccount(type)
    if not account and _G.type(type) == "string" and not warnedAccounts[type] then
        warnedAccounts[type] = true
        lib.print.warn(("es_extended has no '%s' account: add it to Config.Accounts in es_extended/shared/config/main.lua. Until then its balance is 0 and payments with it fail."):format(type))
    end
    return account
end

---Adds money to an account
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@param amount integer
---@param reason? string the framework's money log text (default: the calling resource)
---@return boolean added false when es_extended has no such account (it would raise an error)
function EsxFramework:addMoney(xPlayer, type, amount, reason)
    if amount == 0 then return true end
    -- es_extended raises an error for an amount that is not a positive number
    if math.type(amount) == nil or amount ~= amount or amount < 0 or amount == math.huge then return false end
    if type == "cash" then type = "money" end
    if not getAccount(xPlayer, type) then return false end
    xPlayer.addAccountMoney(type, amount, reason or GetInvokingResource())
    return true
end

---Takes money from an account when the balance covers it
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@param amount integer
---@param reason? string
---@return boolean
function EsxFramework:removeMoney(xPlayer, type, amount, reason)
    if amount == 0 then return true end
    -- es_extended skips amounts <= 0 without charging, so a negative / NaN / inf amount would report a paid bill
    if math.type(amount) == nil or amount ~= amount or amount < 0 or amount == math.huge then return false end
    if type == "cash" then type = "money" end
    local account = getAccount(xPlayer, type)
    if account and account.money >= amount then
        xPlayer.removeAccountMoney(type, amount, reason or GetInvokingResource())
        return true
    else
        return false
    end
end

---Sets the balance of an account
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@param amount integer
---@param reason? string
---@return boolean set false when es_extended has no such account (it would raise an error)
function EsxFramework:setMoney(xPlayer, type, amount, reason)
    -- es_extended raises an error for an amount that is not a number of zero or more
    if math.type(amount) == nil or amount ~= amount or amount < 0 or amount == math.huge then return false end
    if type == "cash" then type = "money" end
    if not getAccount(xPlayer, type) then return false end
    xPlayer.setAccountMoney(type, amount, reason or GetInvokingResource())
    return true
end

---Balance of an account
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@return number
function EsxFramework:getMoney(xPlayer, type)
    if type == "cash" then type = "money" end
    local account = getAccount(xPlayer, type)
    return account and account.money or 0
end

---The framework's player data
---@param xPlayer table the framework's player object
---@return table
function EsxFramework:getPlayerData(xPlayer)
    return xPlayer
end

---Registers a chat command through the framework; cb(source, args) gets the arguments in order
---@param command string
---@param desc string help text
---@param args { name: string, help: string }[]
---@param needArgs boolean every argument is required
---@param cb function
---@param perm? string permission group (everyone when nil)
function EsxFramework:CommandsAdd(command, desc, args, needArgs, cb, perm)
    if args and next(args) then for i = 1, #args do args[i].type = "any" end end
    ---@diagnostic disable-next-line: unused-local
    myFramework.RegisterCommand(command, perm or "user", function(xPlayer, newArgs, showError)
        local oldArgs = {}
        for i = 1, #args do oldArgs[i] = newArgs[args[i].name] end
        cb(xPlayer.source, oldArgs)
    end, false, {
        help = desc,
        validate = needArgs,
        arguments = args
    })
end

---Shows a notification on the player's screen (source 0 prints it to the console)
---@param xPlayer table|integer player object or server id
---@param text string
---@param msgType? string "primary" when nil
---@param time? integer ms, 5000 when nil
function EsxFramework:notif(xPlayer, text, msgType, time)
    if type(xPlayer) == "number" and xPlayer == 0 then return print(text) end
    if not msgType then msgType = "primary" end
    if not time then time = 5000 end
    TriggerClientEvent("tgiann-lib:client:notif", type(xPlayer) == "table" and xPlayer.source or xPlayer, text, msgType, time)
end

---Server id of the player
---@param xPlayer table the framework's player object
---@return integer
function EsxFramework:getSource(xPlayer)
    return xPlayer.source
end

---Character id (citizenid / identifier)
---@param xPlayer table the framework's player object
---@return string
function EsxFramework:getCid(xPlayer)
    return xPlayer.identifier
end

---The framework's own job table of the player
---@param xPlayer table the framework's player object
---@return table
function EsxFramework:getJob(xPlayer)
    return xPlayer.job
end

---Sets the player's job
---@param xPlayer table the framework's player object
---@param name string job name
---@param grade? integer job grade (0 when nil)
function EsxFramework:setJob(xPlayer, name, grade)
    xPlayer.setJob(name, grade or 0)
end

---Registers a callback fired whenever a player's job changes.
---@param cb fun(citizenId: string, jobName: string, grade: number)
function EsxFramework:RegisterJobChangeHandler(cb)
    AddEventHandler('esx:setJob', function(source, job)
        if not job then return end
        local xPlayer = myFramework.GetPlayerFromId(source)
        if not xPlayer then return end
        cb(xPlayer.identifier, job.name, tonumber(job.grade) or 0)
    end)
end

---Sets the job of a character that is not online (in the database)
---@param citizenId string character id (citizenid / identifier)
---@param name string job name
---@param grade? integer job grade (0 when nil)
function EsxFramework:setJobOffline(citizenId, name, grade)
    MySQL.update.await('UPDATE users SET job = ?, job_grade = ? WHERE identifier = ?', { name, grade or 0, citizenId })
end

---ESX has no gangs
---@return table?
function EsxFramework:getGang()
    return nil
end

---First and last name of the character
---@param xPlayer table the framework's player object
---@return string
function EsxFramework:getCharacterName(xPlayer)
    local result = MySQL.single.await('SELECT * FROM users WHERE identifier = ?', { xPlayer.identifier })
    return (result?.firstname or "") .. " " .. (result?.lastname or "")
end

---First half of each name followed by ".."
---@param xPlayer table the framework's player object
---@return string
function EsxFramework:getCharacterCensoredName(xPlayer)
    local result = MySQL.single.await('SELECT * FROM users WHERE identifier = ?', { xPlayer.identifier })
    local firstname = result?.firstname and string.sub(result.firstname, 1, math.floor(#result.firstname / 2)) .. ".." or ""
    local lastname = result?.lastname and string.sub(result.lastname, 1, math.floor(#result.lastname / 2)) .. ".." or ""
    return firstname .. " " .. lastname
end

---First name of the character
---@param xPlayer table the framework's player object
---@return string
function EsxFramework:getCharacterFristname(xPlayer)
    local result = MySQL.single.await('SELECT * FROM users WHERE identifier = ?', { xPlayer.identifier })
    return result and result.firstname or ""
end

---Last name of the character
---@param xPlayer table the framework's player object
---@return string
function EsxFramework:getCharacterLastname(xPlayer)
    local result = MySQL.single.await('SELECT * FROM users WHERE identifier = ?', { xPlayer.identifier })
    return result and result.lastname or ""
end

---Characters (online or offline) whose name contains the text, or whose identifier is the text.
---@param text string
---@param limit integer
---@return { citizenId: string, name: string }[]
function EsxFramework:SearchCharacters(text, limit)
    local like = "%" .. text:gsub("[\\%%_]", "\\%0") .. "%"
    local rows = MySQL.query.await("SELECT identifier, firstname, lastname FROM users WHERE CONCAT_WS(' ', firstname, lastname) LIKE ? OR identifier = ? LIMIT ?", { like, text, limit })
    local out = {}
    for i, row in ipairs(rows or {}) do out[i] = { citizenId = row.identifier, name = ("%s %s"):format(row.firstname or "", row.lastname or "") } end
    return out
end

---Every item of the player as the framework keeps them
---@param xPlayer table the framework's player object
---@return table
function EsxFramework:getPlayerAllItems(xPlayer)
    return xPlayer.getInventory()
end

---Server ids of the loaded players
---@return table
function EsxFramework:GetFWPlayers()
    return GetPlayers()
end

---The player's job in the common shape
---@param xPlayer table the framework's player object
---@return JobData
function EsxFramework:GetJobData(xPlayer)
    local playerGrade = tonumber(xPlayer.job.grade) --[[@as number]]

    return {
        name = xPlayer.job.name,
        label = xPlayer.job.label,
        grade = playerGrade,
        gradeLabel = xPlayer.job.grade_label,
        onDuty = xPlayer.job.onDuty,
        isBoss = xPlayer.job.grade_name == "boss",
    }
end

---ESX has no gangs
---@return GangData
function EsxFramework:GetGangData()
    return {
        name = "unknown",
        label = "Unknown",
        grade = 0,
        gradeLabel = "Unknown",
    }
end

---Whether the player's job passes the job filter
---@param xPlayer table the framework's player object
---@param table string|string[]|table<string, boolean|integer|integer[]> job filter: a name, names, or name = true / min grade / grades
---@return boolean
function EsxFramework:HasJobAndGrade(xPlayer, table)
    local jobData = tgiLib.GetJobData(xPlayer)
    return tgiLib.HasJobOrGangGrade(table, jobData.name, jobData.grade)
end

---ESX has no gangs
---@return boolean
function EsxFramework:HasGangAndGrade()
    return false
end

EsxFramework:new(myFramework):expose()

lib.callback.register("tgiann-lib:esx:getCharacterName", function(source)
    local xPlayer = tgiLib.getFrameworkPlayer(source)
    if xPlayer then
        return tgiLib.getCharacterName(xPlayer)
    else
        return "Player Not Loaded"
    end
end)

lib.callback.register("tgiann-lib:getPlayerESXInventory", function(source)
    local xPlayer = myFramework.GetPlayerFromId(source)
    if not xPlayer then return {} end
    return xPlayer.getInventory()
end)
