---Online players by job: how many are in each job (and on duty), and each player's current job.
---@class JobRoster : OxClass
---@field counts table<string, integer> players per job
---@field onDutyCounts table<string, integer> players on duty per job
---@field players table<integer, { jobName: string, onDuty: boolean, citizenid?: string|number, grade: number }> by source
JobRoster = Class("JobRoster")

function JobRoster:constructor()
    self.counts = {}
    self.onDutyCounts = {}
    self.players = {}
end

---@private
function JobRoster:_add(jobName, onDuty)
    if not self.counts[jobName] then self.counts[jobName] = 0 end
    self.counts[jobName] = self.counts[jobName] + 1
    if onDuty then
        if not self.onDutyCounts[jobName] then self.onDutyCounts[jobName] = 0 end
        self.onDutyCounts[jobName] = self.onDutyCounts[jobName] + 1
    end
end

---@private
function JobRoster:_remove(jobName, onDuty)
    if not self.counts[jobName] then self.counts[jobName] = 0 end
    self.counts[jobName] = self.counts[jobName] - 1
    if onDuty then
        if not self.onDutyCounts[jobName] then self.onDutyCounts[jobName] = 0 end
        self.onDutyCounts[jobName] = self.onDutyCounts[jobName] - 1
    end
end

---The player's job now (nil jobName: the player left)
---@param src integer
---@param jobName? string
---@param onDuty? boolean
---@param citizenid? string|number kept from the previous job when nil
---@param grade? number
function JobRoster:setJob(src, jobName, onDuty, citizenid, grade)
    local oldJob = self.players[src]
    if oldJob then self:_remove(oldJob.jobName, oldJob.onDuty) end

    if not jobName then
        self.players[src] = nil
        return
    end

    self:_add(jobName, onDuty)
    self.players[src] = {
        jobName = jobName,
        onDuty = onDuty,
        citizenid = citizenid or (oldJob and oldJob.citizenid),
        grade = grade or 0
    }
end

---@param src integer
---@param onDuty boolean
function JobRoster:setDuty(src, onDuty)
    local oldJob = self.players[src]
    if not oldJob then return end

    if oldJob.onDuty == onDuty then return end

    local jobName = oldJob.jobName
    if not self.onDutyCounts[jobName] then self.onDutyCounts[jobName] = 0 end
    self.onDutyCounts[jobName] = self.onDutyCounts[jobName] + (onDuty and 1 or -1)

    self.players[src].onDuty = onDuty
end

---@param src integer
function JobRoster:get(src)
    return self.players[src]
end

---Sets the player's entry without counting (ai-core counts its own players)
---@param src integer
---@param entry? { jobName: string, onDuty: boolean, citizenid?: string|number, grade: number }
function JobRoster:remember(src, entry)
    self.players[src] = entry
end

---@param jobName string|string[]
---@param onlyOnDuty? boolean
---@return integer
function JobRoster:count(jobName, onlyOnDuty)
    local jobNames = type(jobName) == 'table' and jobName or { jobName }
    local source = onlyOnDuty and self.onDutyCounts or self.counts
    local count = 0
    for i = 1, #jobNames do
        count = count + (source[jobNames[i]] or 0)
    end
    return count
end

---@param jobName string|string[]
---@param onlyOnDuty? boolean
---@return integer[] sources
function JobRoster:sources(jobName, onlyOnDuty)
    local jobNames = type(jobName) == 'table' and jobName or { jobName }
    local lookup = {}
    for i = 1, #jobNames do lookup[jobNames[i]] = true end

    local list = {}
    for src, data in pairs(self.players) do
        if lookup[data.jobName] and (not onlyOnDuty or data.onDuty) then
            list[#list + 1] = src
        end
    end
    return list
end

OnlineJobs = JobRoster:new()
