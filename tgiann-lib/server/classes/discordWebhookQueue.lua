local MAX_QUEUE = 500    -- embeds waiting per webhook; more are dropped (with one warning) until it drains
local MAX_ATTEMPTS = 5   -- failed posts (no answer, 5xx) of one embed before it is dropped
local RETRY_SECONDS = 10 -- wait after a failed post

---Posts embeds to one Discord webhook in order, one request at a time, waiting out Discord's rate limit (429
---retry_after) and retrying failed posts. A deleted or wrong webhook (401 / 403 / 404) stops the queue for good with one
---console warning. Never blocks the caller. Used by the discord log provider (server/log/providers/discord.lua).
---@class DiscordWebhookQueue : OxClass
---@field webhookUrl string
---@field label string shown in warnings instead of the link, which holds the webhook's token
---@field queue table[] embeds waiting, the first one is being posted
---@field processing boolean
---@field dead boolean
---@field attempts integer failed posts of the first embed
---@field overflowWarned boolean
---@field refusedWarned boolean a refused log (400 / 413) was reported, later ones are dropped quietly
---@field nextRequestableTime number os.time() before which nothing is posted
DiscordWebhookQueue = Class("DiscordWebhookQueue")

---@param webhookUrl string
---@param label string where the webhook is used, e.g. "resource/channel"
function DiscordWebhookQueue:constructor(webhookUrl, label)
    self.queue = {}
    self.processing = false
    self.dead = false
    self.attempts = 0
    self.overflowWarned = false
    self.refusedWarned = false
    self.nextRequestableTime = os.time()
    self.webhookUrl = webhookUrl
    self.label = label
end

---Whether Discord's rate limit allows a post now
---@return boolean
function DiscordWebhookQueue:canMakeRequest()
    return os.time() >= self.nextRequestableTime
end

---@param embeds table
function DiscordWebhookQueue:send(embeds)
    if self.dead then return end
    if #self.queue >= MAX_QUEUE then
        if not self.overflowWarned then
            self.overflowWarned = true
            self:_warn(("%d logs are waiting for Discord, new ones are dropped until they are sent"):format(MAX_QUEUE))
        end
        return
    end
    self.queue[#self.queue + 1] = embeds
    self:processQueue()
end

---Starts posting the queue unless it already runs
function DiscordWebhookQueue:processQueue()
    if self.processing then return end
    self.processing = true
    SetTimeout(0, function() self:_next() end)
end

---@private
function DiscordWebhookQueue:_next()
    if self.dead or #self.queue == 0 then
        if self.dead then self.queue = {} end
        self.overflowWarned = false
        self.processing = false
        return
    end
    if not self:canMakeRequest() then
        SetTimeout(500, function() self:_next() end)
        return
    end
    self:executeRequest(self.queue[1])
end

---Posts the first embed; the answer decides what happens to it, then the queue moves on
---@param embeds table
function DiscordWebhookQueue:executeRequest(embeds)
    PerformHttpRequest(self.webhookUrl, function(errorCode, _, _, errorData)
        self:_answer(errorCode, errorData)
        SetTimeout(100, function() self:_next() end)
    end, 'POST', json.encode({
        username = configCore.logs.discord.name,
        embeds = { embeds },
        avatar_url = configCore.logs.discord.avatar
    }), {
        ['Content-Type'] = 'application/json'
    })
end

---@private
---@param errorCode integer
---@param errorData? string
function DiscordWebhookQueue:_answer(errorCode, errorData)
    if errorCode == 200 or errorCode == 204 then
        self:_dropFirst()
    elseif errorCode == 429 then
        local jsonPart = errorData and errorData:match("HTTP 429:%s*(%{.*%})")
        local data = jsonPart and json.decode(jsonPart)
        local retryAfter = data and data.retry_after or 5
        self.nextRequestableTime = os.time() + retryAfter + 0.5
    elseif errorCode == 401 or errorCode == 403 or errorCode == 404 then
        self.dead = true
        self:_warn(("Discord answered HTTP %d: the webhook was deleted or its link is wrong. Its logs are dropped; put a working link in the log config and restart the server"):format(errorCode))
    elseif errorCode == 400 or errorCode == 413 then
        self:_dropFirst()
        if not self.refusedWarned then
            self.refusedWarned = true
            self:_warn(("Discord refused a log (HTTP %d), it was dropped; later refused logs are dropped without a warning"):format(errorCode))
        end
    else
        self.attempts = self.attempts + 1
        self.nextRequestableTime = os.time() + RETRY_SECONDS
        if self.attempts >= MAX_ATTEMPTS then
            self:_dropFirst()
            self:_warn(("Discord could not be reached (HTTP %s) %d times, a log was dropped"):format(errorCode, MAX_ATTEMPTS))
        end
    end
end

---@private
function DiscordWebhookQueue:_dropFirst()
    table.remove(self.queue, 1)
    self.attempts = 0
end

---@private
---@param message string
function DiscordWebhookQueue:_warn(message)
    local webhookId = self.webhookUrl:match("/webhooks/(%d+)/") or "?"
    lib.print.warn(("Discord log webhook %s (%s): %s"):format(webhookId, self.label, message))
end
