---Logs waiting for Fivemanage, by dataset: a dataset is posted when it holds MAX_BATCH logs, everything else
---FLUSH_MS after the first waiting log (server/log/providers/fivemanage.lua).
local ENDPOINT = "https://api.fivemanage.com/api/v3/logs"
local FLUSH_MS = 2000
local MAX_BATCH = 50

---@class FivemanageLogBatch : OxClass
---@field queues table<string, table[]> dataset -> waiting logs
---@field flushScheduled boolean
---@field warned boolean a failed post was reported once
FivemanageLogBatch = Class("FivemanageLogBatch")

function FivemanageLogBatch:constructor()
    self.queues = {}
    self.flushScheduled = false
    self.warned = false
end

---@param dataset string
---@param log table
function FivemanageLogBatch:add(dataset, log)
    local queue = self.queues[dataset]
    if not queue then
        queue = {}
        self.queues[dataset] = queue
    end
    queue[#queue + 1] = log

    if #queue >= MAX_BATCH then
        self.queues[dataset] = nil
        self:_send(dataset, queue)
    elseif not self.flushScheduled then
        self.flushScheduled = true
        SetTimeout(FLUSH_MS, function() self:flush() end)
    end
end

---Sends every waiting log, one request per dataset
function FivemanageLogBatch:flush()
    self.flushScheduled = false
    for dataset, logs in pairs(self.queues) do
        self:_send(dataset, logs)
    end
    self.queues = {}
end

---@private
---@param dataset string
---@param logs table[]
function FivemanageLogBatch:_send(dataset, logs)
    PerformHttpRequest(ENDPOINT, function(status, _, _, err)
        if status >= 200 and status < 300 then return end
        if self.warned then return end
        self.warned = true
        lib.print.warn(("Fivemanage logs answered %s: %s"):format(status, tostring(err)))
    end, "POST", json.encode(logs), {
        ["Content-Type"] = "application/json",
        ["Authorization"] = configCore.logs.fivemanage.apiKey,
        ["X-Fivemanage-Dataset"] = dataset,
    })
end
