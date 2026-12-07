---@return boolean
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.HasJobAndGrade = function(table)
    local data = tgiLib.GetJobData()
    local playerJob = data.name
    local playerGrade = data.grade
    return tgiLib.HasJobOrGangGrade(table, playerJob, playerGrade)
end
