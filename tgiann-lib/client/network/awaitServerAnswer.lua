---@type table<string, promise> the shared wait of each answer event, while one is open
local waits = {}
---@type table<string, table<integer, promise>> the waits of each keyed answer event, by request id
local keyedWaits = {}
---@type table<string, boolean> answer events this script listens to, true = keyed
local listening = {}
local lastId = 0

---@param answerEvent string
---@param keyed boolean
local function listen(answerEvent, keyed)
    if listening[answerEvent] ~= nil then
        if listening[answerEvent] ~= keyed then error(("%s is awaited both keyed and shared"):format(answerEvent), 3) end
        return
    end
    listening[answerEvent] = keyed
    RegisterNetEvent(answerEvent, function(...)
        if type(source) ~= "number" then return end -- a local event, not the server
        local wait
        if keyed then
            local id = ...
            local list = keyedWaits[answerEvent]
            wait = list and list[id]
            if not wait then return end -- an answer that came after its own timeout
            list[id] = nil
            wait:resolve(table.pack(true, select(2, ...)))
        else
            wait = waits[answerEvent]
            if not wait then return end
            waits[answerEvent] = nil
            wait:resolve(table.pack(true, ...))
        end
    end)
end

---Sends a request with `send` and waits for the server's answer event. For a pair the server answers by event rather
---than by callback (a latent send, a list too big for a callback). Only the server's event counts, never a local
---TriggerEvent. It runs in the calling script (init.lua), where the answer event is registered.
---Shared (keyed false): calls for the same answer while one waits share that answer and send nothing: only for
---requests that are the same every time (a list to read). Its answer has no id, so one that comes late serves the next
---wait.
---Keyed: every call sends its own request; `send(id)` passes the id to the server, which sends it back as the answer
---event's first argument. An answer whose request already timed out is dropped.
---@param answerEvent string
---@param timeoutMs integer the wait gives up after this long
---@param send fun(id: integer?): integer? sends the request; may return how long a latent send takes, added to the timeout
---@param keyed? boolean one request per call, matched by id
---@return boolean answered false when the time ran out
---@return any ... the answer event's arguments (without the id when keyed)
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.AwaitServerAnswer = function(answerEvent, timeoutMs, send, keyed)
    keyed = keyed == true
    listen(answerEvent, keyed)
    local wait
    if keyed then
        lastId = lastId + 1
        local id = lastId
        local list = keyedWaits[answerEvent]
        if not list then
            list = {}
            keyedWaits[answerEvent] = list
        end
        local own = promise.new()
        wait = own
        list[id] = own
        local ok, extra = pcall(send, id)
        if not ok then
            list[id] = nil
            error(extra, 2)
        end
        SetTimeout(timeoutMs + (type(extra) == "number" and math.ceil(extra) or 0), function()
            if list[id] ~= own then return end
            list[id] = nil
            own:resolve(table.pack(false))
        end)
    else
        wait = waits[answerEvent]
        if not wait then
            local own = promise.new()
            wait = own
            waits[answerEvent] = own
            local ok, extra = pcall(send)
            if not ok then
                waits[answerEvent] = nil
                own:resolve(table.pack(false))
                error(extra, 2)
            end
            SetTimeout(timeoutMs + (type(extra) == "number" and math.ceil(extra) or 0), function()
                if waits[answerEvent] ~= own then return end
                waits[answerEvent] = nil
                own:resolve(table.pack(false))
            end)
        end
    end
    local result = Citizen.Await(wait)
    return table.unpack(result, 1, result.n)
end
