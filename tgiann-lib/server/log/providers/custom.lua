-- Your own log service (configs/logConfig.lua custom)

---@param entry LogEntry
LogProviders.custom = function(entry)
    configCore.logs.custom(entry)
end
