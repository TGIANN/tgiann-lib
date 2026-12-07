local LEVEL_COLORS = {
    debug = 9807270,
    info = 5793266,
    warn = 16705372,
    error = 15548997,
}

local MAX_FIELD = 1020

---@type table<string, DiscordWebhookQueue> webhook url -> its queue
local webhookQueues = {}

---@param webhookUrl string
---@param label string where it is first used, shown in warnings instead of the link
---@return DiscordWebhookQueue
local function getWebhookQueue(webhookUrl, label)
    local queue = webhookQueues[webhookUrl]
    if not queue then
        queue = DiscordWebhookQueue:new(webhookUrl, label)
        webhookQueues[webhookUrl] = queue
    end
    return queue
end

---@param text string
---@param chunkSize integer
---@return string[]
local function splitByChunk(text, chunkSize)
    local s = {}
    for i = 1, #text, chunkSize do
        s[#s + 1] = text:sub(i, i + chunkSize - 1)
    end
    return s
end

local IDENTIFIER_ORDER = { "license", "license2", "discord", "steam", "fivem", "xbl", "live", "ip" }

---@param player LogPlayer
local function playerText(player)
    local lines = {
        player.name,
        ("Server ID: %s"):format(player.serverId),
        player.cid and ("CID: %s"):format(player.cid) or "[character not loaded]",
    }
    local shown = {}
    for _, idType in ipairs(IDENTIFIER_ORDER) do
        local identifier = player.identifiers[idType]
        if identifier then
            lines[#lines + 1] = identifier
            shown[idType] = true
        end
    end
    for idType, identifier in pairs(player.identifiers) do
        if not shown[idType] then lines[#lines + 1] = identifier end
    end
    return table.concat(lines, "\n")
end

---@param entry LogEntry
LogProviders.discord = function(entry)
    if not entry.discord or entry.discord == "" then return end

    local webhookQueue = getWebhookQueue(entry.discord, ("%s/%s"):format(entry.resource, entry.channel))
    local metadata = next(entry.metadata) and json.encode(entry.metadata) or nil

    for _, chunk in ipairs(splitByChunk(entry.message, MAX_FIELD)) do
        local fields = {}
        if entry.player then
            fields[#fields + 1] = { name = "Player", value = playerText(entry.player), inline = false }
        end
        if entry.targetPlayer then
            fields[#fields + 1] = { name = "Target Player", value = playerText(entry.targetPlayer), inline = false }
        end
        fields[#fields + 1] = { name = "Log", value = chunk, inline = false }
        if metadata then
            fields[#fields + 1] = { name = "Data", value = metadata:sub(1, MAX_FIELD), inline = false }
        end

        webhookQueue:send({
            color = LEVEL_COLORS[entry.level],
            title = entry.channel ~= "log" and entry.channel or nil,
            fields = fields,
            author = { name = entry.resource },
            timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ", entry.time),
        })
    end
end
