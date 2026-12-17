-- mystash8 batches and stores the logs itself; it adds the players' names and identifiers from source / target

---@param entry LogEntry
LogProviders.mystash8 = function(entry)
    if not IsResourceStarted("mystash8") then return end

    local metadata = table.clone(entry.metadata)
    metadata.channel = entry.channel
    metadata.source = entry.source or metadata.source
    metadata.target = entry.target or metadata.target

    exports.mystash8:Log(entry.dataset, entry.level, entry.message, metadata, entry.resource)
end
