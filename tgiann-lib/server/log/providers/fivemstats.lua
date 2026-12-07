-- FiveM Stats batches and stores the logs itself; it adds the players' identifiers from playerSource / targetSource

---@param entry LogEntry
LogProviders.fivemstats = function(entry)
    local resource = configCore.logs.fivemstats.resource
    if not IsResourceStarted(resource) then return end

    local metadata = table.clone(entry.metadata)
    metadata.channel = entry.channel
    metadata.playerSource = entry.source
    metadata.targetSource = entry.target

    exports[resource]:Log(entry.dataset, entry.level, entry.message, metadata, entry.resource)
end
