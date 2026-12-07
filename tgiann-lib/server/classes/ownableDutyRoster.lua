-- The duty state of server/playerOwnable/duty.lua (see there for the exports and events)

---Whether a business's worker starts on duty
---@return boolean
local function defaultOn()
    return configCore.playerOwnable.defaultOnDuty ~= false
end

---@param citizenId any
local function cidKey(citizenId)
    return citizenId ~= nil and tostring(citizenId) or nil
end

---@param citizenId string
---@return integer? source, table? xPlayer
local function onlinePlayer(citizenId)
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if not xPlayer then return end
    return tgiLib.getSource(xPlayer), xPlayer
end

---The framework job of this business when the player has it right now
---@param roster OwnableDutyRoster
---@param keyName string
---@param xPlayer table
---@return boolean
local function hasBusinessJob(roster, keyName, xPlayer)
    local panel = roster.getPanel(keyName)
    if not panel or not panel.changeJob then return false end
    local job = tgiLib.GetJobData(xPlayer)
    return job ~= nil and job.name == panel.changeJob.name
end

---@class OwnableDutyRoster : OxClass
---@field onDuty table<string, table<string, true>> keyName -> citizenIds on duty
---@field ready table<string, true> citizenIds whose memberships got their duty this session
---@field getPanel fun(keyName: string): table? set by main.lua (the business object, nil while the override is active)
OwnableDutyRoster = Class("OwnableDutyRoster")

function OwnableDutyRoster:constructor()
    self.onDuty = {}
    self.ready = {}
    self.getPanel = function() end
end

---@param keyName string
---@param citizenId string
---@param state boolean
---@param fromJob? boolean the change came from the framework job duty (do not write it back)
function OwnableDutyRoster:set(keyName, citizenId, state, fromJob)
    local cid = cidKey(citizenId)
    if not cid then return end
    local list = self.onDuty[keyName] or {}
    if (list[cid] == true) == state then return end
    list[cid] = state or nil
    self.onDuty[keyName] = next(list) and list or nil
    local src, xPlayer = onlinePlayer(cid)
    if src then TriggerClientEvent("tgiann-lib:company:dutyChanged", src, keyName, state) end
    if xPlayer and not fromJob and tgiLib.setJobDuty and hasBusinessJob(self, keyName, xPlayer) then tgiLib.setJobDuty(xPlayer, state) end
    TriggerEvent("tgiann-lib:server:ownableDutyChanged", keyName, src, cid, state)
end

---Off duty everywhere, nothing sent (the player left)
---@param citizenId string
function OwnableDutyRoster:forget(citizenId)
    local cid = cidKey(citizenId)
    if not cid then return end
    self.ready[cid] = nil
    for keyName, list in pairs(self.onDuty) do
        if list[cid] then
            list[cid] = nil
            if not next(list) then self.onDuty[keyName] = nil end
            TriggerEvent("tgiann-lib:server:ownableDutyChanged", keyName, nil, cid, false)
        end
    end
end

---First time this session: every business of the player gets the default duty
---@param citizenId string
function OwnableDutyRoster:prepare(citizenId)
    local cid = cidKey(citizenId)
    if not cid or self.ready[cid] then return end
    self.ready[cid] = true
    for keyName in pairs(GetPlayerControlPanelKeyNames(cid, true)) do
        self:set(keyName, cid, defaultOn())
    end
end

---The player's own duty map for the client snapshot
---@param citizenId string
---@return table<string, true>
function OwnableDutyRoster:mine(citizenId)
    local cid = cidKey(citizenId)
    local out = {}
    for keyName, list in pairs(self.onDuty) do
        if cid and list[cid] then out[keyName] = true end
    end
    return out
end

---Membership changes (post hook events of main.lua)
---@param event string
---@param payload table
function OwnableDutyRoster:onOwnableChanged(event, payload)
    local keyName = payload.keyName
    if event == "businessBought" then
        if onlinePlayer(payload.owner) then self:set(keyName, payload.owner, defaultOn()) end
    elseif event == "businessOwnerChanged" then
        self:set(keyName, payload.previousOwner, false)
        if onlinePlayer(payload.owner) then self:set(keyName, payload.owner, defaultOn()) end
    elseif event == "businessEmployeeAdded" then
        if onlinePlayer(payload.citizenId) then self:set(keyName, payload.citizenId, defaultOn()) end
    elseif event == "businessEmployeeRemoved" then
        self:set(keyName, payload.citizenId, false)
    elseif event == "businessClosed" then
        for _, cid in ipairs(payload.citizenIds or {}) do self:set(keyName, cid, false) end
    end
end

---@param keyName string
---@param citizenId any
---@return boolean
function OwnableDutyRoster:isOnDuty(keyName, citizenId)
    local list = self.onDuty[keyName]
    return list ~= nil and list[cidKey(citizenId)] == true
end

---The online players on duty in the business
---@param keyName string
---@return integer[]
function OwnableDutyRoster:onDutySources(keyName)
    local out = {}
    for cid in pairs(self.onDuty[keyName] or {}) do
        local src = onlinePlayer(cid)
        if src then out[#out + 1] = src end
    end
    return out
end

OwnableDuty = OwnableDutyRoster:new()
