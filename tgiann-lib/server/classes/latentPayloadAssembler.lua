---Puts back together the big payloads clients send in pieces with tgiLib.SendLatentPayload (server/network/latentPayload.lua).
---Only an event a server script registered is accepted; per player a few payloads may be half arrived at once, and the
---half arrived bytes are capped per player and for the whole server.
local MAX_PAYLOAD = 8 * 1024 * 1024
local MAX_PIECES = 512
local MAX_OPEN = 4                       -- payloads one player may have half arrived
local MAX_TRACKED = 16                   -- payloads one player may have in flight, the refused ones included
local MAX_PLAYER_BYTES = MAX_PAYLOAD     -- half arrived bytes one player may hold, all its payloads together
local MAX_TOTAL_BYTES = 64 * 1024 * 1024 -- half arrived bytes of all players together
local TRANSFER_TIMEOUT = 120             -- seconds a half arrived payload waits for its next piece
local TRANSFER_MAX_SECONDS = 600         -- seconds a payload may take from its first piece to its last
local MAX_META = 1024                    -- bytes of the small value that travels with a payload (a key, a file name)

---Bytes a payload's meta takes, huge for anything that is not a small plain value
---@param meta any
---@return number
local function metaSize(meta)
    local kind = type(meta)
    if meta == nil or kind == "number" or kind == "boolean" then return 0 end
    if kind == "string" then return #meta end
    if kind == "table" then
        local ok, encoded = pcall(json.encode, meta)
        return ok and #encoded or math.huge
    end
    return math.huge
end

---@class LatentPayloadAssembler : OxClass
---@field handlers table<string, fun(src: number, payload: string, meta: any)>
---@field transfers table<number, table<number, { parts: table<number, string>, total: number, left: number, size: number, event: string, meta: any, at: number, started: number, refused: boolean }>>
---@field playerBytes table<number, number> half arrived bytes per player
---@field totalBytes number half arrived bytes of all players
LatentPayloadAssembler = Class("LatentPayloadAssembler")

function LatentPayloadAssembler:constructor()
    self.handlers = {}
    self.transfers = {}
    self.playerBytes = {}
    self.totalBytes = 0
end

---@param eventName string
---@param fn fun(src: number, payload: string, meta: any)
function LatentPayloadAssembler:on(eventName, fn)
    self.handlers[eventName] = fn
end

---One piece from a client; the handler runs when every piece arrived. Pieces come in any order: the game sends them side
---by side, so a small last piece can overtake the big one before it
---@param src number
function LatentPayloadAssembler:receive(src, eventName, id, index, total, part, meta)
    local handler = type(eventName) == "string" and self.handlers[eventName]
    if not handler then return end
    if type(id) ~= "number" or math.type(index) ~= "integer" or math.type(total) ~= "integer" or type(part) ~= "string" then return end
    if #part == 0 then return end -- the client never sends an empty piece; one would only keep a payload open
    if total < 1 or total > MAX_PIECES or index < 1 or index > total then return end

    local open = self.transfers[src]
    local transfer = open and open[id]
    if not transfer then
        if metaSize(meta) > MAX_META then return end
        local accepted, tracked = 0, 0
        if open then
            for _, other in pairs(open) do
                tracked += 1
                if not other.refused then accepted += 1 end
            end
            if tracked >= MAX_TRACKED then return end
        else
            open = {}
            self.transfers[src] = open
        end
        local now = os.time()
        transfer = { parts = {}, total = total, left = total, size = 0, event = eventName, meta = meta, at = now, started = now, refused = accepted >= MAX_OPEN }
        open[id] = transfer
    elseif not transfer.refused and (transfer.event ~= eventName or transfer.total ~= total or transfer.parts[index]) then
        self:_refuse(src, transfer)
    end
    if transfer.refused then return self:_skip(src, id, transfer) end

    local size = #part
    local playerBytes = self.playerBytes[src] or 0
    if transfer.size + size > MAX_PAYLOAD or playerBytes + size > MAX_PLAYER_BYTES
        or self.totalBytes + size > MAX_TOTAL_BYTES then
        self:_refuse(src, transfer)
        return self:_skip(src, id, transfer)
    end
    transfer.size += size
    self.playerBytes[src] = playerBytes + size
    self.totalBytes += size
    transfer.parts[index] = part
    transfer.left -= 1
    transfer.at = os.time()
    if transfer.left > 0 then return end

    self:_drop(src, id)
    handler(src, table.concat(transfer.parts), transfer.meta)
end

---@param src number
function LatentPayloadAssembler:forget(src)
    local open = self.transfers[src]
    if not open then return end
    for id in pairs(open) do self:_drop(src, id) end
    self.transfers[src] = nil
end

---Drops the payloads that stopped arriving
---@param now number os.time()
function LatentPayloadAssembler:sweep(now)
    for src, open in pairs(self.transfers) do
        for id, transfer in pairs(open) do
            if now - transfer.at > TRANSFER_TIMEOUT or now - transfer.started > TRANSFER_MAX_SECONDS then self:_drop(src, id) end
        end
        if not next(open) then self.transfers[src] = nil end
    end
end

---Frees what arrived of a payload. It stays known until its other pieces have passed, so they do not open it again
---@private
---@param src number
---@param transfer table
function LatentPayloadAssembler:_refuse(src, transfer)
    self:_release(src, transfer)
    transfer.refused = true
    transfer.parts = {}
end

---A piece of a refused payload
---@private
---@param src number
---@param id number
---@param transfer table
function LatentPayloadAssembler:_skip(src, id, transfer)
    transfer.at = os.time()
    transfer.left -= 1
    if transfer.left <= 0 then self:_drop(src, id) end
end

---Takes a payload's bytes off the counters
---@private
---@param src number
---@param transfer table
function LatentPayloadAssembler:_release(src, transfer)
    self.totalBytes -= transfer.size
    local left = (self.playerBytes[src] or 0) - transfer.size
    self.playerBytes[src] = left > 0 and left or nil
    transfer.size = 0
end

---@private
---@param src number
---@param id number
function LatentPayloadAssembler:_drop(src, id)
    local open = self.transfers[src]
    local transfer = open and open[id]
    if not transfer then return end
    open[id] = nil
    self:_release(src, transfer)
    if not next(open) then self.transfers[src] = nil end
end

LatentPayloads = LatentPayloadAssembler:new()
