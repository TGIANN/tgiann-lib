if config.framework ~= "aicore" then return end

if GetResourceState(configCore.frameworkConfig.aiCoreScriptName) ~= "started" then
    return tgiLib.SpamError(string.format("Start tgiann-lib after %s", configCore.frameworkConfig.aiCoreScriptName))
end

local aiCore = exports[configCore.frameworkConfig.aiCoreScriptName]
-- customer files (vehicle properties, inventory bridges) read this name
---@diagnostic disable-next-line: lowercase-global
myFramework = aiCore

---A loaded ai-core character as tgiann scripts hold it, read from ai-core on each call (ai-core keeps the players).
---ai-core's citizenid is the character id as text.
---@class AiCorePlayer
---@field source number
---@field charId number
---@field citizenid string
---@field identifier string same as citizenid (the ESX name scripts read)
---@field PlayerData table QBCore shaped, built on each read

-- set below jobData / gangData: the handle's QBCore style PlayerData
local handleMeta = {}

---@param src integer
---@param character { id: number, citizenid: string }
---@return AiCorePlayer
local function handleOf(src, character)
    local cid = tostring(character.citizenid)
    return setmetatable({ source = src, charId = character.id, citizenid = cid, identifier = cid }, handleMeta)
end

---@param src any
---@return AiCorePlayer|nil
local function playerOf(src)
    src = tonumber(src)
    local character = src and AiLib.online.character(src)
    return character and handleOf(src, character) or nil
end

---ai-lib's cached job / gang definition (dropped when the panel or a script changes it)
---@param file "jobs" | "gangs"
---@param name string
---@return { label: string, grades: { label: string, boss: boolean }[] }|nil
local function definitionOf(file, name)
    return file == "jobs" and AiLib.definitions.job(name) or AiLib.definitions.gang(name)
end

---@param xPlayer AiCorePlayer
---@return JobData
local function jobData(xPlayer)
    local current = AiLib.jobs.current(xPlayer.source) or { job = tgiLib.GetUnemployedJob().name, grade = 0 }
    local definition = definitionOf("jobs", current.job)
    local grade = definition and definition.grades[current.grade + 1]
    return {
        name = current.job,
        label = definition and definition.label or current.job,
        grade = current.grade,
        gradeLabel = grade and grade.label or tostring(current.grade),
        onDuty = AiLib.jobs.duty(xPlayer.source) == current.job,
        isBoss = grade and grade.boss == true or false,
    }
end

---@param xPlayer AiCorePlayer
---@return GangData
local function gangData(xPlayer)
    local active = AiLib.jobs.activeGang(xPlayer.source)
    local grade = active and AiLib.online.gangGrade(xPlayer.source, active)
    if not grade then return { name = "unknown", label = "Unknown", grade = 0, gradeLabel = "Unknown" } end
    local definition = definitionOf("gangs", active)
    local gradeDefinition = definition and definition.grades[grade + 1]
    return {
        name = active,
        label = definition and definition.label or active,
        grade = grade,
        gradeLabel = gradeDefinition and gradeDefinition.label or tostring(grade),
    }
end

-- xPlayer.PlayerData: the character in QBCore's shape (ai-core's qb-core bridge builds the same one), read from
-- ai-core on each access, so the scripts' non-ESX paths read it as they read QBCore's
---QBCore's job (ai-core's qb-core bridge shape)
---@param xPlayer AiCorePlayer
---@return table
local function qbJob(xPlayer)
    local job = jobData(xPlayer)
    return { name = job.name, label = job.label, onduty = job.onDuty, isboss = job.isBoss, grade = { name = job.gradeLabel, level = job.grade } }
end

handleMeta.__index = function(xPlayer, key)
    if key ~= "PlayerData" then return nil end
    local data = aiCore:GetPlayerData(xPlayer.source) or {}
    local c = data.character or {}
    local gang = gangData(xPlayer)
    return {
        source = xPlayer.source,
        citizenid = xPlayer.citizenid,
        cid = c.slot,
        charinfo = { firstname = c.firstname, lastname = c.lastname, birthdate = c.birthdate, gender = c.sex == "female" and 1 or 0, nationality = c.nationality or "" },
        money = data.money or {},
        metadata = data.metadata or {},
        job = qbJob(xPlayer),
        gang = { name = gang.name, label = gang.label, isboss = false, grade = { name = gang.gradeLabel, level = gang.grade } },
    }
end

---@param xPlayer AiCorePlayer
---@return { firstname: string, lastname: string }
local function characterOf(xPlayer)
    return AiLib.online.character(xPlayer.source) or { firstname = "", lastname = "" }
end

---@param name string
local function censor(name)
    return name ~= "" and string.sub(name, 1, math.floor(#name / 2)) .. ".." or ""
end

---@class AiCoreFramework : Bridge
AiCoreFramework = Class("AiCoreFramework", Bridge)

---@param object table the ai-core exports
function AiCoreFramework:constructor(object)
    self:super(object)
    -- the shared helpers above, published as they are
    self.aliases = {
        core = object,
        getFrameworkPlayer = playerOf,
        getJob = qbJob, -- the framework's own job like on qb / esx: QBCore's shape (tgiLib.GetJobData is the common one)
        getGang = gangData,
        GetJobData = jobData,
        GetGangData = gangData,
    }
end

---The framework's loaded players
---@return table
function AiCoreFramework:GetPlayers()
    return AiLib.online.sources()
end
---Server ids of the loaded players
---@return table
function AiCoreFramework:GetFWPlayers()
    local list = {}
    for src, character in pairs(AiLib.online.characters()) do list[src] = handleOf(src, character) end
    return list
end
---Online player object of a character
---@param citizenId string character id (citizenid / identifier)
---@return table?
function AiCoreFramework:getPlayerById(citizenId)
    return playerOf(AiLib.online.sourceOf(tostring(citizenId)))
end
---A loaded character, else a handle of the stored one ({ charId, citizenid, offline = true }) or nil when none exists.
---@param citizenId string character id (citizenid / identifier)
---@return table?
function AiCoreFramework:getPlayerByIdOffline(citizenId)
    local online = tgiLib.getPlayerById(citizenId)
    if online then return online end
    local charId = math.tointeger(tonumber(citizenId))
    local character = charId and AiLib.characters.get(charId)
    if not character then return nil end
    local cid = tostring(character.info.citizenid)
    return { charId = character.info.id, citizenid = cid, identifier = cid, offline = true }
end

---Makes an item usable: cb(source, item) runs when a player uses it
---@param itemName string item name
---@param cb function
function AiCoreFramework:CreateUseableItem(itemName, cb)
    AiLib.inventory.registerUsableItem(itemName, function(source, item)
        cb(source, {
            name = item.name,
            slot = item.slot,
            amount = item.count,
            count = item.count,
            metadata = item.metadata,
            info = item.metadata,
        })
    end)
end

-- ai-lib's commands: ACE checked (tgiann's admin levels = ai-core's admin ace), listed in ai-core's panel
---Registers a chat command through the framework; cb(source, args) gets the arguments in order
---@param command string
---@param desc string help text
---@param args { name: string, help: string }[]
---@param needArgs boolean every argument is required
---@param cb function
---@param perm? string permission group (everyone when nil)
function AiCoreFramework:CommandsAdd(command, desc, args, needArgs, cb, perm)
    local params = {}
    for i = 1, #(args or {}) do
        params[i] = { name = args[i].name, help = args[i].help, type = "string", optional = not needArgs }
    end
    AiLib.addCommand(command, { help = desc, params = params, restricted = perm ~= nil and perm ~= "user" }, function(source, parsed)
        local ordered = {}
        for i = 1, #params do ordered[i] = parsed[params[i].name] end
        cb(source, ordered)
    end)
end

---Adds money to an account
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@param amount integer
---@param reason? string the ledger row's text (default: the calling resource)
---@return boolean added false when ai-core refused it
function AiCoreFramework:addMoney(xPlayer, type, amount, reason)
    return AiLib.money.add(xPlayer.source, type, amount, reason or GetInvokingResource()) ~= false
end
---Takes money from an account when the balance covers it
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@param amount integer
---@param reason? string
---@return boolean
function AiCoreFramework:removeMoney(xPlayer, type, amount, reason)
    if amount == 0 then return true end
    return AiLib.money.remove(xPlayer.source, type, amount, reason or GetInvokingResource()) == true
end
---Sets the balance of an account
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@param amount integer
---@param reason? string
---@return boolean set false when ai-core refused it
function AiCoreFramework:setMoney(xPlayer, type, amount, reason)
    return AiLib.money.set(xPlayer.source, type, amount, reason or GetInvokingResource()) ~= false
end
---Balance of an account
---@param xPlayer table the framework's player object
---@param type string account: "cash", "bank"...
---@return number
function AiCoreFramework:getMoney(xPlayer, type)
    return AiLib.money.get(xPlayer.source, type) or 0
end
-- QBCore's shape like on qb (ai-core's own data: exports["ai-core"]:GetPlayerData(source))
---The framework's player data
---@param xPlayer table the framework's player object
---@return table
function AiCoreFramework:getPlayerData(xPlayer)
    return xPlayer.PlayerData
end

---Shows a notification on the player's screen (source 0 prints it to the console)
---@param xPlayer table|integer player object or server id
---@param text string
---@param msgType? string "primary" when nil
---@param time? integer ms, 5000 when nil
function AiCoreFramework:notif(xPlayer, text, msgType, time)
    if type(xPlayer) == "number" and xPlayer == 0 then return print(text) end
    TriggerClientEvent("tgiann-lib:client:notif", type(xPlayer) == "table" and xPlayer.source or xPlayer, text, msgType or "primary", time or 5000)
end

---Server id of the player
---@param xPlayer table the framework's player object
---@return integer
function AiCoreFramework:getSource(xPlayer)
    return xPlayer.source
end
---Character id (citizenid / identifier)
---@param xPlayer table the framework's player object
---@return string
function AiCoreFramework:getCid(xPlayer)
    return xPlayer.citizenid
end

---"unemployed" takes the player out of the current job (ai-core keeps several jobs and never stores unemployed)
---@param xPlayer table the framework's player object
---@param name string job name
---@param grade? integer job grade (0 when nil)
function AiCoreFramework:setJob(xPlayer, name, grade)
    if name == tgiLib.GetUnemployedJob().name then
        local current = AiLib.jobs.current(xPlayer.source)
        if current then AiLib.jobs.remove(xPlayer.source, current.job) end
        return
    end
    AiLib.jobs.set(xPlayer.source, name, grade or 0)
end
---Sets whether the player is on duty
---@param xPlayer table the framework's player object
---@param onDuty boolean
function AiCoreFramework:setJobDuty(xPlayer, onDuty)
    AiLib.jobs.setDuty(xPlayer.source, onDuty and jobData(xPlayer).name or nil)
end
---Sets the job of a character that is not online (in the database)
---@param citizenId string character id (citizenid / identifier)
---@param name string job name
---@param grade? integer job grade (0 when nil)
function AiCoreFramework:setJobOffline(citizenId, name, grade)
    local online = tgiLib.getPlayerById(citizenId)
    if online then return tgiLib.setJob(online, name, grade) end
    local charId = math.tointeger(tonumber(citizenId))
    if not charId then return end
    if name ~= tgiLib.GetUnemployedJob().name then
        return AiLib.characters.setJob(charId, name, grade or 0)
    end
    -- the stored character's current job: the last one on duty, else the first
    local character = AiLib.characters.get(charId)
    if not character or not character.jobs[1] then return end
    local job = character.jobs[1].job
    for _, membership in ipairs(character.jobs) do
        if membership.job == character.metadata.lastDutyJob then job = membership.job end
    end
    AiLib.characters.removeJob(charId, job)
end

---Registers a callback fired whenever a player's current job (the one other scripts see) changes.
---@param cb fun(citizenId: string, jobName: string, grade: number)
function AiCoreFramework:RegisterJobChangeHandler(cb)
    ---@type table<number, string>
    local last = {}
    ---Reports the player's job when its name or grade changed
    ---@param src integer
    local function changed(src)
        local xPlayer = playerOf(src)
        if not xPlayer then return end
        local job = jobData(xPlayer)
        local key = job.name .. ":" .. job.grade
        if last[src] == key then return end
        last[src] = key
        cb(xPlayer.citizenid, job.name, job.grade)
    end
    AddEventHandler("ai-core:jobsChanged", changed)
    AddEventHandler("ai-core:dutyChanged", changed)
    AddEventHandler("ai-core:playerUnloaded", function(src) last[src] = nil end)
end

---First and last name of the character
---@param xPlayer table the framework's player object
---@return string
function AiCoreFramework:getCharacterName(xPlayer)
    local character = characterOf(xPlayer)
    return character.firstname .. " " .. character.lastname
end
---First half of each name followed by ".."
---@param xPlayer table the framework's player object
---@return string
function AiCoreFramework:getCharacterCensoredName(xPlayer)
    local character = characterOf(xPlayer)
    return censor(character.firstname) .. " " .. censor(character.lastname)
end
---First name of the character
---@param xPlayer table the framework's player object
---@return string
function AiCoreFramework:getCharacterFristname(xPlayer)
    return characterOf(xPlayer).firstname
end
---Last name of the character
---@param xPlayer table the framework's player object
---@return string
function AiCoreFramework:getCharacterLastname(xPlayer)
    return characterOf(xPlayer).lastname
end

---Characters (online or offline) by ai-core's search: first / last name prefixes ("first last" too), citizenid,
---fivem / license / discord id.
---@param text string
---@param limit integer
---@return { citizenId: string, name: string }[]
function AiCoreFramework:SearchCharacters(text, limit)
    local page = AiLib.characters.search(text)
    local out = {}
    for _, character in ipairs(page.characters or {}) do
        if #out >= limit then break end
        out[#out + 1] = { citizenId = character.citizenid, name = ("%s %s"):format(character.firstname, character.lastname) }
    end
    return out
end

---Every item of the player as the framework keeps them
---@param xPlayer table the framework's player object
---@return table
function AiCoreFramework:getPlayerAllItems(xPlayer)
    return AiLib.inventory.getItems(xPlayer.source)
end


---Whether the player's job passes the job filter
---@param xPlayer table the framework's player object
---@param table string|string[]|table<string, boolean|integer|integer[]> job filter: a name, names, or name = true / min grade / grades
---@return boolean
function AiCoreFramework:HasJobAndGrade(xPlayer, table)
    local job = jobData(xPlayer)
    return tgiLib.HasJobOrGangGrade(table, job.name, job.grade)
end

---Whether the player's gang passes the gang filter
---@param xPlayer table the framework's player object
---@param table string|string[]|table<string, boolean|integer|integer[]> job filter: a name, names, or name = true / min grade / grades
---@return boolean
function AiCoreFramework:HasGangAndGrade(xPlayer, table)
    local gang = gangData(xPlayer)
    return tgiLib.HasJobOrGangGrade(table, gang.name, gang.grade)
end

AiCoreFramework:new(aiCore):expose()

-- client tgiLib.ToggleDuty: on / off duty in the current job
RegisterNetEvent("tgiann-lib:server:toggleDuty")
AddEventHandler("tgiann-lib:server:toggleDuty", function()
    local xPlayer = playerOf(source)
    if not xPlayer then return end
    local job = jobData(xPlayer)
    AiLib.jobs.setDuty(xPlayer.source, (not job.onDuty) and job.name or nil)
end)
