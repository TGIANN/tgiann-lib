-- QBCore / Qbox with tgiann-bank: its job accounts (configs job IBANs) are the job money; qb-banking and
-- qb-management are not on such a server
---@return boolean
local function useTgiannBank()
    return config.framework == "qb" and IsResourceStarted("tgiann-bank")
end

---ai-core: the job's shared "bank" account (ai-banking and tgiann-bank's link read the same one)
tgiLib.GetJobMoney = function(job)
    if config.framework == "aicore" then
        return AiLib.money.sharedGet("job", job, "bank") or 0
    elseif useTgiannBank() then
        return exports["tgiann-bank"]:GetJobAccountBalance(job)
    elseif config.framework == "qb" then
        local pcallSuccess, returnVal = pcall(function()
            return exports['qb-banking']:GetAccount(job)
        end)
        if not pcallSuccess then
            pcallSuccess, returnVal = pcall(function()
                return exports['qb-management']:GetAccount(job)
            end)

            if not pcallSuccess then
                return lib.print.error("Failed to get job account! You need the qb-banking or qb-management script")
            end
        end
        return returnVal
    elseif config.framework == "esx" then
        local pcallSuccess, returnVal = pcall(function()
            local jobLabel = "society_" .. job
            local sharedAccount = exports["esx_addonaccount"]:GetSharedAccount(jobLabel)
            if not sharedAccount then return lib.print.error(jobLabel .. " Not Found On Database addon_account and addon_account_data table") end
            return sharedAccount.money
        end)
        if not pcallSuccess then
            return lib.print.error("GetSharedAccount export not found! Please Update your esx_addonaccount script")
        end
        return returnVal
    end
end

---Takes money from the job's shared account
---@param job string
---@param amount number
---@return boolean
tgiLib.RemoveJobMoney = function(job, amount)
    if config.framework == "aicore" then
        return AiLib.money.sharedRemove("job", job, "bank", amount, GetInvokingResource()) == true
    elseif useTgiannBank() then
        return exports["tgiann-bank"]:RemoveJobMoney(job, amount) ~= false
    elseif config.framework == "qb" then
        local pcallSuccess, returnVal = pcall(function()
            return exports['qb-banking']:RemoveMoney(job, amount)
        end)
        if not pcallSuccess then
            pcallSuccess, returnVal = pcall(function()
                return exports['qb-management']:RemoveMoney(job, amount)
            end)
            if not pcallSuccess then
                lib.print.error("Failed to remove money from job account! You need the qb-banking or qb-management script")
                return false
            end
        end
        return returnVal
    elseif config.framework == "esx" then
        local pcallSuccess, returnVal = pcall(function()
            local jobLabel = "society_" .. job
            local sharedAccount = exports["esx_addonaccount"]:GetSharedAccount(jobLabel)
            if not sharedAccount then
                lib.print.error(jobLabel .. " Not Found On Database addon_account and addon_account_data table")
                return false
            end
            if sharedAccount.money < amount then return false end
            sharedAccount.removeMoney(amount)
            return true
        end)
        if not pcallSuccess then
            lib.print.error("GetSharedAccount export not found! Please Update your esx_addonaccount script")
            return false
        end
        return returnVal
    end

    return false
end

---Adds money to the job's shared account
---@param job string
---@param amount number
---@return boolean
tgiLib.AddJobMoney = function(job, amount)
    if config.framework == "aicore" then
        return AiLib.money.sharedAdd("job", job, "bank", amount, GetInvokingResource()) == true
    elseif useTgiannBank() then
        return exports["tgiann-bank"]:AddJobMoney(job, amount) ~= false
    elseif config.framework == "qb" then
        local pcallSuccess, returnVal = pcall(function()
            return exports['qb-banking']:AddMoney(job, amount)
        end)
        if not pcallSuccess then
            pcallSuccess, returnVal = pcall(function()
                return exports['qb-management']:AddMoney(job, amount)
            end)
            if not pcallSuccess then
                lib.print.error("Failed to add money to job account! You need the qb-banking or qb-management script")
                return false
            end
        end

        return returnVal
    elseif config.framework == "esx" then
        local pcallSuccess, returnVal = pcall(function()
            local jobLabel = "society_" .. job
            local sharedAccount = exports["esx_addonaccount"]:GetSharedAccount(jobLabel)
            if not sharedAccount then
                lib.print.error(jobLabel .. " Not Found On Database addon_account and addon_account_data table")
                return false
            end
            sharedAccount.addMoney(amount)
            return true
        end)
        if not pcallSuccess then
            lib.print.error("GetSharedAccount export not found! Please Update your esx_addonaccount script")
            return false
        end

        return returnVal
    end
    return false
end
