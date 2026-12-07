if config.framework ~= "aicore" then return end

if GetResourceState(configCore.frameworkConfig.aiCoreScriptName) ~= "started" then
    return tgiLib.SpamError(string.format("Start tgiann-lib after %s", configCore.frameworkConfig.aiCoreScriptName))
end

local aiCore = exports[configCore.frameworkConfig.aiCoreScriptName]
-- customer files (vehicle properties, inventory bridges) read this name
---@diagnostic disable-next-line: lowercase-global
myFramework = aiCore

---Client functions of ai-core
---@class AiCoreFramework : Bridge
AiCoreFramework = Class("AiCoreFramework", Bridge)

---@param object table
function AiCoreFramework:constructor(object)
    self:super(object)
    self.aliases = {
        core = object,
    }
end

---Job / gang definitions as ai-core's client holds them, read once and dropped when one changes.
---@type table<string, table<string, { label: string, grades: { label: string, boss: boolean }[] }>>
local definitions = {}
AddEventHandler("ai-core:client:definitions", function(file) definitions[file] = nil end)

---@param file "jobs" | "gangs"
---@param name string
local function definitionOf(file, name)
    definitions[file] = definitions[file] or aiCore:GetDefinitions(file) or {}
    return definitions[file][name]
end

AiCoreClient = {}

-- the keys of ai-core's player data channel
local KEYS = { "character", "money", "jobs", "duty", "job", "gangs", "activeGang", "metadata" }

-- ai-core's AiPlayerData of this client (character, money, jobs, duty, job, gangs, activeGang, metadata).
-- Scripts get PlayerData instead: the same data in QBCore's shape (ai-core's qb-core bridge builds the same one), so
-- their non-ESX paths read it as they read QBCore's.
---@type table|nil
local aiData = nil

---@return JobData|nil
function AiCoreClient.JobData()
    local current = aiData and aiData.job
    if not current then return nil end
    local definition = definitionOf("jobs", current.job)
    local grade = definition and definition.grades[current.grade + 1]
    return {
        name = current.job,
        label = definition and definition.label or current.job,
        grade = current.grade,
        gradeLabel = grade and grade.label or tostring(current.grade),
        onDuty = aiData.duty == current.job,
        isBoss = grade and grade.boss == true or false,
    }
end

---@return GangData|nil
function AiCoreClient.GangData()
    local active = aiData and aiData.activeGang
    if not active then return nil end
    for _, membership in ipairs(aiData.gangs or {}) do
        if membership.gang == active then
            local definition = definitionOf("gangs", active)
            local grade = definition and definition.grades[membership.grade + 1]
            return {
                name = active,
                label = definition and definition.label or active,
                grade = membership.grade,
                gradeLabel = grade and grade.label or tostring(membership.grade),
            }
        end
    end
    return nil
end

---First and last name of this client's character
---@return string
function AiCoreFramework:getCharacterName()
    local character = aiData and aiData.character
    if not character then return "unknown unknown" end
    return character.firstname .. " " .. character.lastname
end
---Character id of this client (citizenid / identifier)
---@return string
function AiCoreFramework:getCid()
    local character = aiData and aiData.character
    return character and character.citizenid
end

---Current balance of an ai-core account on this client ("cash", "bank", or any other account name)
---@param account string
---@return number
function AiCoreFramework:getMoney(account)
    local money = aiData and aiData.money
    return money and money[account] or 0
end

---QBCore's job of the player data (ai-core's qb-core bridge shape)
---@return table
local function qbJob()
    local job = AiCoreClient.JobData()
    if not job then return { name = tgiLib.GetUnemployedJob().name, label = tgiLib.GetUnemployedJob().name, onduty = false, isboss = false, grade = { name = "", level = 0 } } end
    return { name = job.name, label = job.label, onduty = job.onDuty, isboss = job.isBoss, grade = { name = job.gradeLabel, level = job.grade } }
end

---@return table
local function qbGang()
    local gang = AiCoreClient.GangData()
    if not gang then return { name = "none", label = "No Gang", isboss = false, grade = { name = "none", level = 0 } } end
    return { name = gang.name, label = gang.label, isboss = false, grade = { name = gang.gradeLabel, level = gang.grade } }
end

---Fills PlayerData (the table scripts hold stays the same one) from ai-core's data
local function refresh()
    if not aiData or not aiData.character then
        PlayerData = nil
        return
    end
    local c = aiData.character
    PlayerData = PlayerData or {}
    PlayerData.source = cache.serverId
    PlayerData.citizenid = c.citizenid
    PlayerData.identifier = c.citizenid
    PlayerData.cid = c.slot
    PlayerData.charinfo = { firstname = c.firstname, lastname = c.lastname, birthdate = c.birthdate, gender = c.sex == "female" and 1 or 0, nationality = c.nationality or "" }
    PlayerData.money = aiData.money or {}
    PlayerData.metadata = aiData.metadata or {}
    PlayerData.job = qbJob()
    PlayerData.gang = qbGang()
    PlayerData.character = c
    PlayerData.items = PlayerData.items or {}
end

---PlayerData of this client in QBCore's shape (read from ai-core when tgiann-lib has none yet)
---@return table|nil
function AiCoreClient.PlayerData()
    if not aiData and aiCore:IsPlayerLoaded() then aiData = aiCore:GetPlayerData() end
    refresh()
    return PlayerData
end

AddEventHandler("ai-core:client:playerLoaded", function(data)
    aiData = data
    PlayerData = nil
    refresh()
    for _, key in ipairs(KEYS) do AiLib.playerData.get(key) end
    TriggerEvent("tgiLib:Client:OnPlayerLoaded", PlayerData)
end)
AddEventHandler("ai-core:client:playerUnloaded", function()
    aiData = nil
    PlayerData = nil
    TriggerEvent("tgiLib:Client:OnPlayerLogout")
end)

-- ai-core's player data channel through ai-lib (one snapshot, then changes; money / metadata arrive merged)
for _, key in ipairs(KEYS) do
    AiLib.playerData.onChange(key, function(value)
        if not aiData then return end
        local old = aiData[key]
        aiData[key] = value
        refresh()
        if key == "money" and type(value) == "table" then
            for account, amount in pairs(value) do
                if type(old) ~= "table" or old[account] ~= amount then TriggerEvent("tgiLib:Client:OnMoneyChange", account, amount) end
            end
        end
        TriggerEvent("tgiLib:Client:SetPlayerData", PlayerData)
        -- QBCore's job shape, as tgiLib:Client:OnJobUpdate carries on qb
        if key == "job" or key == "duty" then TriggerEvent("tgiLib:Client:OnJobUpdate", PlayerData.job) end
    end)
end

-- after every file ran (client/exports.lua declares PlayerData): a restart of tgiann-lib mid game. ai-lib's copy is
-- filled too, its money / metadata patches merge into it
CreateThread(function()
    if not aiCore:IsPlayerLoaded() then return end
    aiData = aiCore:GetPlayerData()
    refresh()
    for _, key in ipairs(KEYS) do AiLib.playerData.get(key) end
end)

AiCoreFramework:new(aiCore):expose()
