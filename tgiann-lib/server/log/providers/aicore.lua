-- ai-core's log system (its admin panel picks Discord, Fivemanage, FiveM Stats, console); only on ai-core servers.
-- ai-core names logs by the calling resource (tgiann-lib), so the channel carries the script: "tgiann-phone:calls"

---@param entry LogEntry
LogProviders.aicore = function(entry)
    if config.framework ~= "aicore" then return end
    AiLib.aiLog(("%s:%s"):format(entry.resource, entry.channel), entry.message, {
        level = entry.level,
        source = entry.source,
        target = entry.target,
        metadata = entry.metadata,
    })
end
