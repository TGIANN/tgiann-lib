-- server: characters by citizenid on every framework, online or not (names, job holders, job grades)

-- Kora keeps deleted characters in `players` (deleted_at set): offline reads leave them out
local LIVE = config.kora and " AND `deleted_at` IS NULL" or ""

---The job of a character without one: ai-core's panel setting (jobs > unemployed), else configCore.unemployedJob
---@return { name: string, grade: integer }
function tgiLib.GetUnemployedJob()
    if config.framework == "aicore" then return { name = AiLib.jobs.unemployed(), grade = 0 } end
    return { name = configCore.unemployedJob.name, grade = configCore.unemployedJob.grade or 0 }
end

lib.callback.register("tgiann-lib:server:unemployedJob", function()
    return tgiLib.GetUnemployedJob()
end)

---First and last names of characters by citizenid, online or not (unknown ids are left out)
---@param ids string[]
---@return table<string, { firstname: string, lastname: string }> citizenid -> names
function tgiLib.GetCharacterInfos(ids)
    local infos = {}
    if #ids == 0 then return infos end
    if config.framework == "aicore" then
        for i = 1, #ids do
            local character = AiLib.characters.get(tonumber(ids[i]))
            if character then infos[tostring(ids[i])] = { firstname = character.info.firstname, lastname = character.info.lastname } end
        end
        return infos
    end
    -- 500 ids a query
    for first = 1, #ids, 500 do
        local chunk = { table.unpack(ids, first, math.min(first + 499, #ids)) }
        if config.framework == "qb" then
            local rows = MySQL.query.await("SELECT `citizenid`, `charinfo` FROM `players` WHERE `citizenid` IN (?)" .. LIVE, { chunk })
            for i = 1, #(rows or {}) do
                local info = json.decode(rows[i].charinfo or "{}") or {}
                infos[rows[i].citizenid] = { firstname = info.firstname or "", lastname = info.lastname or "" }
            end
        elseif config.framework == "esx" then
            local rows = MySQL.query.await("SELECT `identifier`, `firstname`, `lastname` FROM `users` WHERE `identifier` IN (?)", { chunk })
            for i = 1, #(rows or {}) do
                infos[rows[i].identifier] = { firstname = rows[i].firstname or "", lastname = rows[i].lastname or "" }
            end
        end
    end
    return infos
end

---"Firstname Lastname" of characters by citizenid, online or not (unknown ids are left out)
---@param ids string[]
---@return table<string, string> citizenid -> name
function tgiLib.GetCharacterNames(ids)
    local names = {}
    for cid, info in pairs(tgiLib.GetCharacterInfos(ids)) do names[cid] = ("%s %s"):format(info.firstname, info.lastname) end
    return names
end

---"Firstname Lastname" of a character by citizenid, online or not; nil when there is none
---@param citizenId string
---@return string|nil
function tgiLib.GetCharacterNameByCid(citizenId)
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if xPlayer then return tgiLib.getCharacterName(xPlayer) end
    return tgiLib.GetCharacterNames({ tostring(citizenId) })[tostring(citizenId)]
end

---Whether any character, online or not, has one of the jobs
---@param jobNames string[]
---@return boolean
function tgiLib.HasJobMembers(jobNames)
    if #jobNames == 0 then return false end
    if config.framework == "aicore" then
        for i = 1, #jobNames do
            if AiLib.characters.hasJobMember(jobNames[i]) then return true end
        end
        return false
    elseif config.framework == "qb" then
        return MySQL.scalar.await("SELECT 1 FROM `players` WHERE JSON_UNQUOTE(JSON_EXTRACT(`job`, '$.name')) IN (?)" .. LIVE .. " LIMIT 1", { jobNames }) ~= nil
    elseif config.framework == "esx" then
        return MySQL.scalar.await("SELECT 1 FROM `users` WHERE `job` IN (?) LIMIT 1", { jobNames }) ~= nil
    end
    return false
end

---Whether a character, online or not, has a job (ai-core: one of its jobs; QBCore / ESX: its job)
---@param citizenId string
---@param jobName string
---@return boolean
function tgiLib.HasJobByCid(citizenId, jobName)
    if config.framework == "aicore" then
        local character = AiLib.characters.get(tonumber(citizenId))
        for _, membership in ipairs(character and character.jobs or {}) do
            if membership.job == jobName then return true end
        end
        return false
    end
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if xPlayer then return tgiLib.GetJobData(xPlayer).name == jobName end
    if config.framework == "qb" then
        return MySQL.scalar.await("SELECT 1 FROM `players` WHERE `citizenid` = ? AND JSON_UNQUOTE(JSON_EXTRACT(`job`, '$.name')) = ?" .. LIVE .. " LIMIT 1", { citizenId, jobName }) ~= nil
    elseif config.framework == "esx" then
        return MySQL.scalar.await("SELECT 1 FROM `users` WHERE `identifier` = ? AND `job` = ? LIMIT 1", { citizenId, jobName }) ~= nil
    end
    return false
end

---Takes a job from every character that has it, online or not (they get the unemployed job; on ai-core, which keeps
---several jobs, only this job is removed). Waits.
---@param jobName string
function tgiLib.RemoveJobHolders(jobName)
    if config.framework == "aicore" then
        local page = {}
        repeat
            page = AiLib.characters.jobMembers(jobName, page.next, 100)
            for _, member in ipairs(page.members or {}) do
                if member.source then
                    AiLib.jobs.remove(member.source, jobName)
                else
                    AiLib.characters.removeJob(member.charId, jobName)
                end
            end
        until not page.next
        return
    end

    local rows
    if config.framework == "qb" then
        rows = MySQL.query.await("SELECT `citizenid` AS `cid` FROM `players` WHERE JSON_UNQUOTE(JSON_EXTRACT(`job`, '$.name')) = ?" .. LIVE, { jobName })
    elseif config.framework == "esx" then
        rows = MySQL.query.await("SELECT `identifier` AS `cid` FROM `users` WHERE `job` = ?", { jobName })
    end
    local unemployed = tgiLib.GetUnemployedJob()
    for i = 1, #(rows or {}) do
        local xPlayer = tgiLib.getPlayerById(rows[i].cid)
        if xPlayer then
            tgiLib.setJob(xPlayer, unemployed.name, unemployed.grade)
        else
            tgiLib.setJobOffline(rows[i].cid, unemployed.name, unemployed.grade)
        end
    end
end

---The label of a job (its name when the framework does not know it)
---@param jobName string
---@return string
function tgiLib.GetJobLabel(jobName)
    local job
    if config.framework == "aicore" then
        job = AiLib.definitions.job(jobName)
    elseif config.qbx then
        job = exports.qbx_core:GetJobs()[jobName]
    elseif config.framework == "qb" then
        job = tgiLib.core.Shared.Jobs[jobName]
    elseif config.framework == "esx" then
        job = tgiLib.core.GetJobs()[jobName]
    end
    return job and job.label or jobName
end

---The grades of a job, lowest first
---@param jobName string
---@return { grade: integer, label: string }[]
function tgiLib.GetJobGrades(jobName)
    local grades = {}
    if config.framework == "aicore" then
        local job = AiLib.definitions.job(jobName)
        for i, data in ipairs(job and job.grades or {}) do grades[#grades + 1] = { grade = i - 1, label = data.label or tostring(i - 1) } end
        return grades
    end
    local job
    if config.qbx then
        job = exports.qbx_core:GetJobs()[jobName]
    elseif config.framework == "qb" then
        job = tgiLib.core.Shared.Jobs[jobName]
    elseif config.framework == "esx" then
        job = tgiLib.core.GetJobs()[jobName]
    end
    for grade, data in pairs(job and job.grades or {}) do
        grades[#grades + 1] = { grade = tonumber(data.grade or grade) or 0, label = data.label or data.name or tostring(grade) }
    end
    table.sort(grades, function(a, b) return a.grade < b.grade end)
    return grades
end
