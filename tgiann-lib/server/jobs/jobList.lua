---Jobs of the framework. Qbox exports.qbx_core:GetJobs(), QBCore Shared.Jobs, ESX GetJobs().
---Read on every call: ESX can refresh its jobs while the server runs.

---@param job any
---@return { value: string, label: string }[]
local function gradeList(job)
    local out = {}
    if type(job) ~= "table" or type(job.grades) ~= "table" then return out end
    for level, grade in pairs(job.grades) do
        local number = tonumber(level)
        if number then
            local name = type(grade) == "table" and (grade.label or grade.name) or nil
            out[#out + 1] = { value = tostring(number), label = name or tostring(number) }
        end
    end
    -- every value is tostring() of a number
    table.sort(out, function(a, b) return tonumber(a.value) --[[@as number]] < tonumber(b.value) --[[@as number]] end)
    return out
end

---@return { name: string, label: string, grades: { value: string, label: string }[] }[]
function tgiLib.GetJobList()
    local jobs
    if config.framework == "aicore" then
        jobs = tgiLib.core:GetJobDefinitions()
    elseif config.qbx then
        jobs = exports.qbx_core:GetJobs()
    elseif config.framework == "qb" then
        jobs = tgiLib.core and tgiLib.core.Shared and tgiLib.core.Shared.Jobs
    elseif config.framework == "esx" then
        jobs = tgiLib.core and tgiLib.core.GetJobs and tgiLib.core.GetJobs()
    end

    local out = {}
    for name, job in pairs(jobs or {}) do
        out[#out + 1] = { name = name, label = type(job) == "table" and job.label or name, grades = gradeList(job) }
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

---Gangs of the framework: empty on ESX, which has none.
---@return { name: string, label: string }[]
function tgiLib.GetGangList()
    local gangs
    if config.qbx then
        gangs = exports.qbx_core:GetGangs()
    elseif config.framework == "qb" then
        gangs = tgiLib.core and tgiLib.core.Shared and tgiLib.core.Shared.Gangs
    end

    local out = {}
    for name, gang in pairs(gangs or {}) do
        out[#out + 1] = { name = name, label = type(gang) == "table" and gang.label or name }
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
