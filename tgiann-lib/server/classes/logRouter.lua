-- The log router of server/log/main.lua: scripts name their channels, every log goes to the providers turned on in
-- configs/logConfig.lua (server/log/providers/*.lua fill LogProviders)

local LEVELS = { debug = 1, info = 2, warn = 3, error = 4 }


---@param src number
---@return table<string, string> type -> value ("license" -> "license:abc...")
local function playerIdentifiers(src)
    local player = tostring(src)
    local identifiers = {}
    for i = 0, GetNumPlayerIdentifiers(player) - 1 do
        local identifier = GetPlayerIdentifier(player, i)
        local idType = identifier and identifier:match("^(%w+):")
        if idType and (idType ~= "ip" or configCore.logs.includeIp) then
            identifiers[idType] = identifier
        end
    end
    return identifiers
end

---@param src number
---@return LogPlayer|nil
local function playerInfo(src)
    local name = GetPlayerName(src)
    if not name then return nil end

    local info = {
        serverId = src,
        name = name,
        identifiers = playerIdentifiers(src),
    }
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if xPlayer then
        info.cid = tgiLib.getCid(xPlayer)
        info.name = tgiLib.getCharacterName(xPlayer)
    end
    return info
end

---The log channels each script named, and the providers every log of theirs goes to
---@class LogRouter : OxClass
---@field channelsByResource table<string, table<string, LogChannel>> resource -> channels
LogRouter = Class("LogRouter")

function LogRouter:constructor()
    self.channelsByResource = {}
end

---@param resource string
---@param channels table<string, LogChannel>
function LogRouter:setChannels(resource, channels)
    self.channelsByResource[resource] = channels
end

---@param resource string
function LogRouter:forget(resource)
    self.channelsByResource[resource] = nil
end

---@param resource string
---@param channelName string
---@param message any
---@param options? LogOptions
---@param webhook? string the old discordLog event gives the webhook itself
function LogRouter:dispatch(resource, channelName, message, options, webhook)
    options = type(options) == "table" and options or {}
    local level = LEVELS[options.level] and options.level or "info"
    if LEVELS[level] < (LEVELS[configCore.logs.minLevel] or LEVELS.info) then return end

    local channels = self.channelsByResource[resource]
    local channel = channels and channels[channelName] or {}
    if channel.active == false then return end

    local source = tonumber(options.source)
    local target = tonumber(options.target)

    ---@type LogEntry
    local entry = {
        resource = resource,
        channel = channelName,
        level = level,
        message = tostring(message),
        time = os.time(),
        dataset = channel.dataset or resource,
        discord = webhook or channel.discord,
        source = source,
        target = target,
        player = source and playerInfo(source) or nil,
        targetPlayer = target and playerInfo(target) or nil,
        metadata = type(options.metadata) == "table" and options.metadata or {},
    }

    for name, enabled in pairs(configCore.logs.providers) do
        local provider = LogProviders[name]
        if enabled and provider then provider(entry) end
    end
end

CoreLogger = LogRouter:new()
