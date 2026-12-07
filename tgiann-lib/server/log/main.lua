-- tgiann-lib log system: scripts name their channels, core decides where logs go (configs/logConfig.lua)

---@type table<string, fun(entry: LogEntry)> filled by server/log/providers/*.lua
LogProviders = {}

--- Names the log channels of the calling script; call once from its server config
--- `tgiLib.LogChannels({ chatMessage = { discord = "https://discord.com/api/webhooks/...", dataset = "chat" } })`
---@param channels table<string, LogChannel>
function tgiLib.LogChannels(channels)
    if type(channels) ~= "table" then return end
    CoreLogger:setChannels(GetInvokingResource() or cache.resource, channels)
end

--- Sends a log of the calling script to every provider turned on in configs/logConfig.lua
--- `tgiLib.Log("chatMessage", "[ooc] hello", { source = src })`
---@param channel string a channel of tgiLib.LogChannels; unknown channels still reach the providers that need no webhook
---@param message any
---@param options? LogOptions
function tgiLib.Log(channel, message, options)
    CoreLogger:dispatch(GetInvokingResource() or cache.resource, tostring(channel), message, options)
end

AddEventHandler("onResourceStop", function(resource)
    CoreLogger:forget(resource)
end)

-- Scripts that still use TriggerEvent("tgiann-lib:discordLog", webhook, message, player, target).
-- A server event only: players must not make the server post to any url they like.
AddEventHandler("tgiann-lib:discordLog", function(webhook, message, player, target)
    CoreLogger:dispatch(GetInvokingResource() or cache.resource, "log", message, { source = player, target = target }, webhook)
end)
