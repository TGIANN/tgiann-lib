---Questions sent to other scripts that answer later with the question's id (the admin panel bridge,
---client/adminPanel/bridge.lua): each waits on a promise until the answer, its timeout, or until the script it went
---to stops.
---@class PendingReplies : OxClass
---@field lastId integer
---@field waiting table<integer, { p: table, target: string }> id -> promise + the resource asked
PendingReplies = Class("PendingReplies")

function PendingReplies:constructor()
    self.lastId = 0
    self.waiting = {}
end

---Opens a question to `target`
---@param target string resource asked
---@param timeoutMs? integer answered with `timeoutResult` when no answer came by then
---@param timeoutResult? table
---@return integer id the id the answer must carry
---@return table promise resolved with the answer
function PendingReplies:open(target, timeoutMs, timeoutResult)
    self.lastId = self.lastId + 1
    local id = self.lastId
    local p = promise.new()
    self.waiting[id] = { p = p, target = target }
    if timeoutMs then
        SetTimeout(timeoutMs, function()
            if self.waiting[id] then
                self.waiting[id] = nil
                p:resolve(timeoutResult)
            end
        end)
    end
    return id, p
end

---The answer to a question; an unknown or already answered id is ignored
---@param id any
---@param result any
function PendingReplies:resolve(id, result)
    local r = self.waiting[id]
    if not r then return end
    self.waiting[id] = nil
    r.p:resolve(result)
end

---A script stopped: what it was asked is answered now with `result`
---@param target string
---@param result any
function PendingReplies:dropTarget(target, result)
    for id, r in pairs(self.waiting) do
        if r.target == target then
            self.waiting[id] = nil
            r.p:resolve(result)
        end
    end
end
