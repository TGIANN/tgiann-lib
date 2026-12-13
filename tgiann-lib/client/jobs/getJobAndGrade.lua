---@return JobData
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.GetJobData = function()
    if config.framework == "aicore" then
        if not PlayerData then PlayerData = GetPlayerData() end
        return AiCoreClient.JobData() or { name = "unknown", label = "Unknown", grade = 0, gradeLabel = "Unknown", onDuty = false, isBoss = false }
    end

    local playerJobData = PlayerData?.job
    if not playerJobData then
        PlayerData = GetPlayerData()
        playerJobData = PlayerData?.job
    end
    if not playerJobData then
        return {
            name = "unknown",
            label = "Unknown",
            grade = 0,
            gradeLabel = "Unknown",
            onDuty = false,
            isBoss = false,
        }
    end

    if config.framework == "esx" then
        return {
            name       = PlayerData.job.name,
            label      = PlayerData.job.label,
            grade      = tonumber(PlayerData.job.grade) or 0,
            gradeLabel = PlayerData.job.grade_label,
            onDuty     = PlayerData.job.onDuty,
            isBoss     = PlayerData.job.grade_name == "boss"
        }
    else
        return {
            name = PlayerData.job.name,
            label = PlayerData.job.label,
            grade = tonumber(PlayerData.job.grade.level) --[[@as number]],
            gradeLabel = PlayerData.job.grade.name,
            onDuty = PlayerData.job.onduty,
            isBoss = PlayerData.job.isboss,
        }
    end
end
