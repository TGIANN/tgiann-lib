if not config.framework then return end


---tgiann-lib's own server event of a player's job, duty or online change, the same on every framework, so other
---resources can react at once
---@param src number
---@param citizenid string|number|nil
---@param jobName string|nil
---@param onDuty boolean
---@param online boolean
---@param oldJobName? string the job before, when the job changed
---@param grade? number  Job grade (rank) level
local function emitJobState(src, citizenid, jobName, onDuty, online, oldJobName, grade)
    if not citizenid then return end

    local data = {
        citizenid = citizenid,
        jobName = jobName,
        oldJobName = oldJobName,
        onDuty = onDuty and true or false,
        online = online and true or false,
        grade = grade or 0,
    }

    TriggerEvent("tgiLib:server:jobStateChanged", src, data)
end

-- QB - QBOX
-- qb-core / qbx_core fire it on the server (TriggerEvent): never a net event, a client could fake any player and job
AddEventHandler("QBCore:Server:PlayerLoaded", function(xPlayer)
    if config.framework == "aicore" then return end -- ai-core's bridge fires these too: counted from ai-core's own events below
    local playerData = xPlayer.PlayerData
    local grade = (playerData.job.grade and playerData.job.grade.level) or 0
    OnlineJobs:setJob(playerData.source, playerData.job.name, playerData.job.onduty, playerData.citizenid, grade)
    emitJobState(playerData.source, playerData.citizenid, playerData.job.name, playerData.job.onduty, true, nil, grade)
end)

AddEventHandler("QBCore:Server:OnJobUpdate", function(src, job)
    if config.framework == "aicore" then return end -- ai-core's bridge fires these too: counted from ai-core's own events below
    local old = OnlineJobs:get(src)
    local cid = old and old.citizenid
    local oldJobName = old and old.jobName
    local grade = (job.grade and job.grade.level) or 0
    OnlineJobs:setJob(src, job.name, job.onduty, cid, grade)
    emitJobState(src, cid, job.name, job.onduty, true, oldJobName, grade)
end)

AddEventHandler("QBCore:Server:SetDuty", function(src, onDuty)
    if config.framework == "aicore" then return end -- ai-core's bridge fires these too: counted from ai-core's own events below
    OnlineJobs:setDuty(src, onDuty)
    local oldJob = OnlineJobs:get(src)
    if oldJob then
        emitJobState(src, oldJob.citizenid, oldJob.jobName, onDuty, true, oldJob.jobName, oldJob.grade)
    end
end)

-- ESX
AddEventHandler("esx:playerLoaded", function(src, xPlayer)
    if config.framework == "aicore" then return end -- ai-core's bridge fires these too: counted from ai-core's own events below
    local grade = xPlayer.job.grade or 0
    OnlineJobs:setJob(src, xPlayer.job.name, true, xPlayer.identifier, grade)
    emitJobState(src, xPlayer.identifier, xPlayer.job.name, true, true, nil, grade)
end)

AddEventHandler("esx:setJob", function(src, job)
    if config.framework == "aicore" then return end -- ai-core's bridge fires these too: counted from ai-core's own events below
    local old = OnlineJobs:get(src)
    local cid = old and old.citizenid
    local oldJobName = old and old.jobName
    local grade = job.grade or 0
    OnlineJobs:setJob(src, job.name, true, cid, grade)
    emitJobState(src, cid, job.name, true, true, oldJobName, grade)
end)

-- ai-core: counts and job players come from ai-lib's online mirror (every membership, real duty); the shared event
-- carries the current job other scripts see (on duty, else last on duty, else the first)
if config.framework == "aicore" then
    ---@param change { source: integer, citizenid: string, duty?: string, online: boolean }
    local function onJobState(change)
        local src = change.source
        local old = OnlineJobs:get(src)
        if not change.online then
            OnlineJobs:remember(src, nil)
            if old then emitJobState(src, old.citizenid, old.jobName, false, false, old.jobName, old.grade) end
            return
        end
        local current = AiLib.jobs.current(src)
        if not current then return end
        local onDuty = change.duty == current.job
        if old and old.jobName == current.job and old.onDuty == onDuty and old.grade == current.grade then return end
        OnlineJobs:remember(src, { jobName = current.job, onDuty = onDuty, citizenid = change.citizenid, grade = current.grade })
        emitJobState(src, change.citizenid, current.job, onDuty, true, old and old.jobName, current.grade)
    end

    AiLib.online.onJobState(onJobState)
    -- the characters already loaded when tgiann-lib (re)starts
    for _, src in ipairs(AiLib.online.sources()) do
        local character = AiLib.online.character(src)
        if character then onJobState({ source = src, citizenid = tostring(character.citizenid), duty = AiLib.jobs.duty(src), online = true }) end
    end
end

AddEventHandler('playerDropped', function()
    if config.framework == "aicore" then return end -- ai-lib's unload above
    local src = source
    local oldJob = OnlineJobs:get(src)
    local cid = oldJob and oldJob.citizenid
    local jobName = oldJob and oldJob.jobName
    local grade = oldJob and oldJob.grade
    OnlineJobs:setJob(src, nil)
    -- oldJobName = jobName: a drop is no job change (nothing is removed), only offline
    emitJobState(src, cid, jobName, false, false, jobName, grade)
end)

---Number of online players in the job(s)
---@param jobName string|string[]
---@param onlyOnDuty? boolean
---@return integer
function tgiLib.GetJobCount(jobName, onlyOnDuty)
    if config.framework == "aicore" then return AiLib.online.jobCount(jobName, onlyOnDuty) end
    return OnlineJobs:count(jobName, onlyOnDuty)
end

Export('getJobCount', tgiLib.GetJobCount)

---Server ids of the online players in the job(s)
---@param jobName string|string[]
---@param onlyOnDuty? boolean only the ones on duty
---@return number[] sources
function tgiLib.GetJobPlayers(jobName, onlyOnDuty)
    if config.framework == "aicore" then return AiLib.online.jobPlayers(jobName, onlyOnDuty) end
    return OnlineJobs:sources(jobName, onlyOnDuty)
end

Export('getJobPlayers', tgiLib.GetJobPlayers)

