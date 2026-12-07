lib.callback.register("tgiann-lib:getServerTime", function()
    return os.time()
end)

local dependentScripts = { "tgiann-housing", "tgiann-motel", "tgiann-food-jobs" }

---Whether a script that reads GlobalState.osTime is installed
---@return boolean
local function hasDependentScript()
    for i = 1, #dependentScripts do
        if GetResourceState(dependentScripts[i]) ~= "missing" then return true end
    end
    return false
end

if not hasDependentScript() then return end

GlobalState.tgiLibOsTime = os.time()

local interval = math.max(math.floor(tonumber(configCore.osTimeSyncInterval) or 60), 1) * 1000

CreateThread(function()
    while true do
        Wait(interval)
        GlobalState.tgiLibOsTime = os.time()
    end
end)
