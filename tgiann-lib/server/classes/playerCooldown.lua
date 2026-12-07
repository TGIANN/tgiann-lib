---One accepted call per player at most every `ms` milliseconds (spam guard of a net event); a rejected call does not
---restart the wait. Forget the player when they leave.
---@class PlayerCooldown : OxClass
---@field ms integer
---@field last table<integer, integer> source -> GetGameTimer() of the last accepted call
PlayerCooldown = Class("PlayerCooldown")

---@param ms integer
function PlayerCooldown:constructor(ms)
    self.ms = ms
    self.last = {}
end

---Whether the player may act now; when they may, the wait starts again
---@param src integer
---@return boolean
function PlayerCooldown:take(src)
    local now = GetGameTimer()
    local last = self.last[src]
    if last and now - last < self.ms then return false end
    self.last[src] = now
    return true
end

---@param src integer
function PlayerCooldown:forget(src)
    self.last[src] = nil
end
