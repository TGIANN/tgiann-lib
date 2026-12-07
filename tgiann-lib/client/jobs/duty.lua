---Whether the player is on duty in their job
---@return boolean
function tgiLib.IsOnDuty()
    local jobData = tgiLib.GetJobData()
    return jobData.onDuty
end

---Toggles the player's duty in their job
---@return DutyToggleResult? result nil when the framework has no duty
function tgiLib.ToggleDuty()
    local onDuty = tgiLib.IsOnDuty()
    if onDuty == nil then return end

    if config.framework == "qb" then
        TriggerServerEvent("QBCore:ToggleDuty")
        return onDuty and DutyToggleResult.OffDuty or DutyToggleResult.OnDuty
    elseif config.framework == "aicore" then
        TriggerServerEvent("tgiann-lib:server:toggleDuty")
        return onDuty and DutyToggleResult.OffDuty or DutyToggleResult.OnDuty
    end

    return DutyToggleResult.OnDuty
end
