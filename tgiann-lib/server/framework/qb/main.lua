if config.framework ~= "qb" then return end

if GetResourceState(configCore.frameworkConfig.qbScriptName) ~= "started" then
    return tgiLib.SpamError(string.format("Start tgiann-lib after %s/qbx_core", configCore.frameworkConfig.qbScriptName))
end

local frameworkLoaded, frameworkObject = pcall(function()
    return exports[configCore.frameworkConfig.qbScriptName]:GetCoreObject()
end)
if not frameworkLoaded then
    return tgiLib.SpamError("Your QBCore or QBOX script is broken, please check your script. Check the part where your script starts in the console for errors. If your script has broken files, you will get this error.")
end
-- customer files (vehicle properties, inventory bridges) read this name
---@diagnostic disable-next-line: lowercase-global
myFramework = frameworkObject

---@class QbFramework : Bridge
QbFramework = Class("QbFramework", Bridge)

---@param object table QBCore's (or Qbox's) core object
function QbFramework:constructor(object)
    self:super(object)
    self.aliases = {
        core = object,
        getFrameworkPlayer = object.Functions.GetPlayer,
        GetPlayers = object.Functions.GetPlayers,
        getPlayerById = object.Functions.GetPlayerByCitizenId,
        getPlayerByIdOffline = object.Functions.GetOfflinePlayerByCitizenId,
        CommandsAdd = object.Commands.Add,
        CreateUseableItem = object.Functions.CreateUseableItem,
        GetFWPlayers = object.Functions.GetQBPlayers,
    }
end

-- money types qb-core does not define, each warned once
local warnedAccounts = {}

---The player's balance of a money type, nil (with one console warning per name) when qb-core has no such type
---@param xPlayer table the framework's player object
---@param tpye string
---@return number?
local function getBalance(xPlayer, tpye)
    local balance = xPlayer.PlayerData.money[tpye]
    if balance == nil and type(tpye) == "string" and not warnedAccounts[tpye] then
        warnedAccounts[tpye] = true
        lib.print.warn(("The framework has no '%s' money type: add it to QBConfig.Money.MoneyTypes in qb-core/config.lua (Qbox: config.money.moneyTypes in qbx_core). Until then its balance is 0 and payments with it fail."):format(tpye))
    end
    return balance
end

---Adds money to an account
---@param xPlayer table the framework's player object
---@param tpye string account: "cash", "bank"...
---@param amount integer
---@param reason? string the framework's money log text (default: the calling resource)
---@return boolean added false when the framework refused it (an unknown money type)
function QbFramework:addMoney(xPlayer, tpye, amount, reason)
    getBalance(xPlayer, tpye)
    return xPlayer.Functions.AddMoney(tpye, amount, reason or GetInvokingResource())
end

---Takes money from an account when the balance covers it
---@param xPlayer table the framework's player object
---@param tpye string account: "cash", "bank"...
---@param amount integer
---@param reason? string
---@return boolean
function QbFramework:removeMoney(xPlayer, tpye, amount, reason)
    local balance = getBalance(xPlayer, tpye)
    if not balance or balance < amount then return false end
    return xPlayer.Functions.RemoveMoney(tpye, amount, reason or GetInvokingResource())
end

---Sets the balance of an account
---@param xPlayer table the framework's player object
---@param tpye string account: "cash", "bank"...
---@param amount integer
---@param reason? string
---@return boolean set false when the framework refused it (an unknown money type)
function QbFramework:setMoney(xPlayer, tpye, amount, reason)
    getBalance(xPlayer, tpye)
    return xPlayer.Functions.SetMoney(tpye, amount, reason or GetInvokingResource())
end

---Balance of an account
---@param xPlayer table the framework's player object
---@param tpye string account: "cash", "bank"...
---@return number
function QbFramework:getMoney(xPlayer, tpye)
    return getBalance(xPlayer, tpye) or 0
end

---The framework's player data
---@param xPlayer table the framework's player object
---@return table
function QbFramework:getPlayerData(xPlayer)
    return xPlayer.PlayerData
end

---Shows a notification on the player's screen (source 0 prints it to the console)
---@param xPlayer table|integer player object or server id
---@param text string
---@param msgType? string "primary" when nil
---@param time? integer ms, 5000 when nil
function QbFramework:notif(xPlayer, text, msgType, time)
    if type(xPlayer) == "number" and xPlayer == 0 then return print(text) end
    if not msgType then msgType = "primary" end
    if not time then time = 5000 end
    TriggerClientEvent("tgiann-lib:client:notif", type(xPlayer) == "table" and xPlayer.PlayerData.source or xPlayer, text, msgType, time)
end

---Server id of the player
---@param xPlayer table the framework's player object
---@return integer
function QbFramework:getSource(xPlayer)
    return xPlayer.PlayerData.source
end

---Character id (citizenid / identifier)
---@param xPlayer table the framework's player object
---@return string
function QbFramework:getCid(xPlayer)
    return xPlayer.PlayerData.citizenid
end

---The framework's own job table of the player
---@param xPlayer table the framework's player object
---@return table
function QbFramework:getJob(xPlayer)
    return xPlayer.PlayerData.job
end

---Sets the player's job
---@param xPlayer table the framework's player object
---@param name string job name
---@param grade? integer job grade (0 when nil)
function QbFramework:setJob(xPlayer, name, grade)
    xPlayer.Functions.SetJob(name, grade or 0)
end

---Sets whether the player is on duty
---@param xPlayer table the framework's player object
---@param onDuty boolean
function QbFramework:setJobDuty(xPlayer, onDuty)
    xPlayer.Functions.SetJobDuty(onDuty)
end

---Registers a callback fired whenever a player's primary job changes.
---@param cb fun(citizenId: string, jobName: string, grade: number)
function QbFramework:RegisterJobChangeHandler(cb)
    AddEventHandler('QBCore:Server:OnJobUpdate', function(source, job)
        if not job then return end
        local xPlayer = myFramework.Functions.GetPlayer(source)
        if not xPlayer then return end
        cb(xPlayer.PlayerData.citizenid, job.name, tonumber(job.grade and job.grade.level) or 0)
    end)
end

---Sets the job of a character that is not online (in the database)
---@param citizenId string character id (citizenid / identifier)
---@param name string job name
---@param grade? integer job grade (0 when nil)
function QbFramework:setJobOffline(citizenId, name, grade)
    local xOffline = myFramework.Functions.GetOfflinePlayerByCitizenId(citizenId)
    if not xOffline then return end
    xOffline.Functions.SetJob(name, grade or 0)
    xOffline.Functions.Save()
end

---The framework's own gang table of the player (nil without gangs)
---@param xPlayer table the framework's player object
---@return table?
function QbFramework:getGang(xPlayer)
    return xPlayer.PlayerData.gang
end

---First and last name of the character
---@param xPlayer table the framework's player object
---@return string
function QbFramework:getCharacterName(xPlayer)
    return xPlayer.PlayerData.charinfo.firstname .. " " .. xPlayer.PlayerData.charinfo.lastname
end

---First half of each name followed by ".."
---@param xPlayer table the framework's player object
---@return string
function QbFramework:getCharacterCensoredName(xPlayer)
    local firstname = string.sub(xPlayer.PlayerData.charinfo.firstname, 1, math.floor(#xPlayer.PlayerData.charinfo.firstname / 2)) .. ".."
    local lastname = string.sub(xPlayer.PlayerData.charinfo.lastname, 1, math.floor(#xPlayer.PlayerData.charinfo.lastname / 2)) .. ".."
    return firstname .. " " .. lastname
end

---First name of the character
---@param xPlayer table the framework's player object
---@return string
function QbFramework:getCharacterFristname(xPlayer)
    return xPlayer.PlayerData.charinfo.firstname
end

---Last name of the character
---@param xPlayer table the framework's player object
---@return string
function QbFramework:getCharacterLastname(xPlayer)
    return xPlayer.PlayerData.charinfo.lastname
end

---Characters (online or offline) whose name contains the text, or whose citizenid is the text.
---@param text string
---@param limit integer
---@return { citizenId: string, name: string }[]
function QbFramework:SearchCharacters(text, limit)
    local like = "%" .. text:gsub("[\\%%_]", "\\%0") .. "%"
    local rows = MySQL.query.await([[SELECT citizenid,
            JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')) AS firstname,
            JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname')) AS lastname
        FROM players
        WHERE (CONCAT_WS(' ', JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.firstname')), JSON_UNQUOTE(JSON_EXTRACT(charinfo, '$.lastname'))) LIKE ? OR citizenid = ?)]]
        -- Kora keeps deleted characters (deleted_at set)
        .. (config.kora and " AND deleted_at IS NULL" or "") .. " LIMIT ?", { like, text, limit })
    local out = {}
    for i, row in ipairs(rows or {}) do out[i] = { citizenId = row.citizenid, name = ("%s %s"):format(row.firstname or "", row.lastname or "") } end
    return out
end

---Every item of the player as the framework keeps them
---@param xPlayer table the framework's player object
---@return table
function QbFramework:getPlayerAllItems(xPlayer)
    return xPlayer.PlayerData.items
end

---The player's job in the common shape
---@param xPlayer table the framework's player object
---@return JobData
function QbFramework:GetJobData(xPlayer)
    local playerGrade = tonumber(xPlayer.PlayerData.job.grade.level) --[[@as number]]

    return {
        name = xPlayer.PlayerData.job.name,
        label = xPlayer.PlayerData.job.label,
        grade = playerGrade,
        gradeLabel = xPlayer.PlayerData.job.grade.name,
        onDuty = xPlayer.PlayerData.job.onduty,
        isBoss = xPlayer.PlayerData.job.isboss,
    }
end

---The player's gang in the common shape
---@param xPlayer table the framework's player object
---@return GangData
function QbFramework:GetGangData(xPlayer)
    if not xPlayer.PlayerData.gang then
        return {
            name = "unknown",
            label = "Unknown",
            grade = 0,
            gradeLabel = "unknown",
        }
    end

    local playerGangGrade = tonumber(xPlayer.PlayerData.gang.grade.level) --[[@as number]]

    return {
        name = xPlayer.PlayerData.gang.name,
        label = xPlayer.PlayerData.gang.label,
        grade = playerGangGrade,
        gradeLabel = xPlayer.PlayerData.gang.grade.name,
    }
end

---Whether the player's job passes the job filter
---@param xPlayer table the framework's player object
---@param table string|string[]|table<string, boolean|integer|integer[]> job filter: a name, names, or name = true / min grade / grades
---@return boolean
function QbFramework:HasJobAndGrade(xPlayer, table)
    local jobData = tgiLib.GetJobData(xPlayer)
    return tgiLib.HasJobOrGangGrade(table, jobData.name, jobData.grade)
end

---Whether the player's gang passes the gang filter
---@param xPlayer table the framework's player object
---@param table string|string[]|table<string, boolean|integer|integer[]> job filter: a name, names, or name = true / min grade / grades
---@return boolean
function QbFramework:HasGangAndGrade(xPlayer, table)
    local gangData = tgiLib.GetGangData(xPlayer)
    return tgiLib.HasJobOrGangGrade(table, gangData.name, gangData.grade)
end

QbFramework:new(myFramework):expose()

RegisterNetEvent('hospital:server:SetDeathStatus', function(isDead)
    TriggerClientEvent("tgiLib:Client:playerdead", source, isDead)
end)

RegisterNetEvent('hospital:server:SetLaststandStatus', function(bool)
    if bool then
        TriggerClientEvent("tgiLib:Client:playerdead", source, bool)
    end
end)
