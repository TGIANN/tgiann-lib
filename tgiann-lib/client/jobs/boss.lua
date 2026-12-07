---Whether the player is the boss of their job
---@param job? string only true when the player's job is this one
---@return boolean
tgiLib.isBoss = function(job)
    local jobData = tgiLib.GetJobData()
    if job and jobData.name ~= job then return false end

    return jobData.isBoss
end

---@class TgiBossMenu
---@field resource string
---@field open fun(job: string, resource: string)

-- Boss menu scripts, the first one running opens. Add yours here: resource name and how it opens for a job
---@type TgiBossMenu[]
local bossMenus = {
    { resource = "ai-management", open = function(_, res) exports[res]:OpenBossMenu("job") end }, -- ai-core
    { resource = "qbx_management", open = function(_, res) exports[res]:OpenBossMenu("job") end },
    { resource = "wasabi_multijob", open = function(job, res) exports[res]:openBossMenu(job) end },
    { resource = "Ricky-BossMenu", open = function(job, res) exports[res]:OpenBossMenu(job) end },
    { resource = "qb-management", open = function() TriggerEvent("qb-bossmenu:client:OpenMenu") end },
    { resource = "esx_society", open = function(job) TriggerEvent("esx_society:openBossMenu", job, function() end, { wash = false }) end },
}

---@type string[]
local menuNames = {}
---@type table<string, TgiBossMenu>
local menuByName = {}
for i = 1, #bossMenus do
    menuNames[i] = bossMenus[i].resource
    menuByName[bossMenus[i].resource] = bossMenus[i]
end

---Opens the boss menu of the player's job when the player is its boss
tgiLib.OpenBossMenu = function()
    if not tgiLib.isBoss() then return end
    local job = tgiLib.GetJobData().name
    local running = FirstStartedResource(menuNames)
    if running then return menuByName[running].open(job, running) end
    -- none of them: other boss menus listen to the framework's own event
    if config.framework == "esx" then
        TriggerEvent("esx_society:openBossMenu", job, function() end, { wash = false })
    else
        TriggerEvent("qb-bossmenu:client:OpenMenu")
    end
end
