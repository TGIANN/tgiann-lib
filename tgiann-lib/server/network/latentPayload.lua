-- Big payloads a client sends with tgiLib.SendLatentPayload arrive here in pieces and are put back together. Only an
-- event a server script registered with tgiLib.OnLatentPayload is accepted, so a client cannot trigger anything else.

-- The pieces are put together by LatentPayloads (server/classes/latentPayloadAssembler.lua).

local SWEEP_MS = 30000

---@type number? drops payloads that stopped arriving, runs only while some are open
local sweepInterval

local function sweep()
    LatentPayloads:sweep(os.time())
    if next(LatentPayloads.transfers) then return end
    ClearInterval(sweepInterval --[[@as number]])
    sweepInterval = nil
end

---Receives the big payloads a client sends to `eventName` with tgiLib.SendLatentPayload.
---@param eventName string
---@param fn fun(src: number, payload: string, meta: any)
function tgiLib.OnLatentPayload(eventName, fn)
    LatentPayloads:on(eventName, fn)
end

RegisterNetEvent("tgiann-lib:server:latentPayload", function(eventName, id, index, total, part, meta)
    LatentPayloads:receive(source, eventName, id, index, total, part, meta)
    if not sweepInterval and next(LatentPayloads.transfers) then sweepInterval = SetInterval(sweep, SWEEP_MS) end
end)

AddEventHandler("playerDropped", function()
    LatentPayloads:forget(source)
end)

