-- Big payloads (pictures, clips, imports) travel to the server as latent events. The server counts the latent packets
-- of one player across every resource and drops the player over 150 packets a second ("latent event packet overflow");
-- a packet carries 2047 bytes, so the rate below stays well under that ceiling and the transfers of different scripts
-- wait for each other instead of adding up.
tgiLib.latentBps = 150000

-- the server still has to read and answer the payload after the last packet (only part of the answer, not of the pace)
local MARGIN_MS = 500

-- the queue itself is LatentSends (client/classes/latentSendQueue.lua)

---Sends a big payload to the server slowly enough that the player is not dropped for it, after the transfers that are
---already waiting.
---@param eventName string
---@param ... any payload
---@return integer ms the time the payload needs to arrive, the queue in front of it included (use it for a timeout)
function tgiLib.TriggerLatentServerEvent(eventName, ...)
    local ms = math.ceil(#msgpack.pack({ ... }) / tgiLib.latentBps * 1000)
    local waiting = LatentSends:push(table.pack(eventName, tgiLib.latentBps, ...), ms)
    return waiting + ms + MARGIN_MS
end

-- A payload the server has to read in one go (a picture, a clip, an import) travels in pieces instead of a single
-- transfer: the game's sender catches up after a frame hitch, and a caught up big transfer is the packet burst the
-- server drops the player for. A piece stays under that burst even when it is flushed at once, and the pause after it
-- keeps the average far below the limit. The server side registers the event with tgiLib.OnLatentPayload.
local CHUNK_SIZE = 49152 -- 24 packets of 2047 bytes, far under the 175 packet burst the server allows
-- a piece's own time on the wire and half of it idle after: the steady packet rate stays a third under the limit
-- (the server also counts 75 latent packets a second), and the pieces never pile up in front of the queue
local CHUNK_PACE = 1.5
local MAX_PAYLOAD = 8 * 1024 * 1024

local payloadId = 0

---Sends a big string to the server in pieces and returns once the last piece is on its way.
---@param eventName string the event the server registered with tgiLib.OnLatentPayload
---@param payload string
---@param meta? any small value that travels with every piece (a key, a file name)
---@return boolean sent
function tgiLib.SendLatentPayload(eventName, payload, meta)
    if type(eventName) ~= "string" or type(payload) ~= "string" then return false end
    if #payload == 0 or #payload > MAX_PAYLOAD then return false end

    payloadId += 1
    local id = payloadId
    local total = math.ceil(#payload / CHUNK_SIZE)
    local cycle = math.ceil(CHUNK_SIZE / tgiLib.latentBps * 1000 * CHUNK_PACE)
    for index = 1, total do
        local part = payload:sub((index - 1) * CHUNK_SIZE + 1, index * CHUNK_SIZE)
        tgiLib.TriggerLatentServerEvent("tgiann-lib:server:latentPayload", eventName, id, index, total, part, meta)
        Wait(cycle)
    end
    return true
end
