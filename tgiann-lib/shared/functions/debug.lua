---SpamError loops by the resource that asked for them and by message: they end when that resource stops
---@type table<string, table<string, { stopped: boolean }>>
local spamLoops = {}

---Repeats the error in the console every 3 seconds until the calling resource stops (once per message)
---@param err string
tgiLib.SpamError = function(err)
    local invoking = GetInvokingResource()
    local owner = invoking or cache.resource
    local errMsg = string.format("%s: %s", invoking or "tgiann-lib", err)
    spamLoops[owner] = spamLoops[owner] or {}
    if spamLoops[owner][errMsg] then return end
    local loop = { stopped = false }
    spamLoops[owner][errMsg] = loop
    CreateThread(function()
        while not loop.stopped do
            CreateThread(function()
                assert(false, errMsg)
            end)
            Wait(3000)
        end
    end)
end

AddEventHandler("onResourceStop", function(resource)
    local loops = spamLoops[resource]
    if not loops then return end
    spamLoops[resource] = nil
    for _, loop in pairs(loops) do loop.stopped = true end
end)
