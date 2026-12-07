---Latent events to the server, sent one after another with a pause as long as each one needs on the wire, so the
---transfers of every script together stay under the server's latent packet limit (client/network/latentEvent.lua).
---@class LatentSendQueue : OxClass
---@field items { args: table, ms: integer }[] waiting transfers; the first one is on the wire
---@field sending boolean
LatentSendQueue = Class("LatentSendQueue")

function LatentSendQueue:constructor()
    self.items = {}
    self.sending = false
end

---Queues a transfer behind the ones already waiting
---@param args table table.pack(eventName, bps, ...) for TriggerLatentServerEvent
---@param ms integer time the transfer needs on the wire
---@return integer waiting ms of the transfers in front of it
function LatentSendQueue:push(args, ms)
    local waiting = 0
    for i = 1, #self.items do waiting += self.items[i].ms end
    self.items[#self.items + 1] = { args = args, ms = ms }
    -- CreateThread starts the function on the next tick: marked here, a second call in the same frame would start a
    -- second sender that sends the same transfer again
    if not self.sending then
        self.sending = true
        CreateThread(function() self:_drain() end)
    end
    return waiting
end

---@private
function LatentSendQueue:_drain()
    while self.items[1] do
        -- the transfer stays in the queue while it runs, so the next caller counts it into its own wait
        local item = self.items[1]
        TriggerLatentServerEvent(table.unpack(item.args, 1, item.args.n))
        Wait(item.ms)
        table.remove(self.items, 1)
    end
    self.sending = false
end

LatentSends = LatentSendQueue:new()
