-- ox_lib sends to the service of its convars (ox:logger); extra arguments become "key:value" tags

---@param entry LogEntry
LogProviders.ox = function(entry)
    lib.logger(
        entry.source or entry.resource,
        entry.channel,
        entry.message,
        ("resource:%s"):format(entry.resource),
        ("level:%s"):format(entry.level),
        ("dataset:%s"):format(entry.dataset)
    )
end
