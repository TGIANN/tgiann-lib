-- Fivemanage log provider; the batching is FivemanageLogBatch (server/classes/fivemanageLogBatch.lua)
local batch = FivemanageLogBatch:new()

---@param entry LogEntry
LogProviders.fivemanage = function(entry)
    if configCore.logs.fivemanage.apiKey == "" then return end

    local metadata = table.clone(entry.metadata)
    metadata.channel = entry.channel
    metadata.player = entry.player
    metadata.target = entry.targetPlayer

    batch:add(entry.dataset, {
        level = entry.level,
        message = entry.message,
        resource = entry.resource,
        metadata = metadata,
    })
end

AddEventHandler("onResourceStop", function(resource)
    if resource == cache.resource then batch:flush() end
end)
