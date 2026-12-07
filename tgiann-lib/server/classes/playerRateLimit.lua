---At most `limit` calls per player in a window of `ms` milliseconds; the window starts at the first call after the
---previous one ended, and rejected calls count too. Forget the player when they leave.
---@class PlayerRateLimit : OxClass
---@field limit integer
---@field ms integer
---@field windows table<integer, { t: integer, n: integer }> source -> window start (GetGameTimer()) and calls in it
PlayerRateLimit = Class("PlayerRateLimit")

---@param limit integer
---@param ms integer
function PlayerRateLimit:constructor(limit, ms)
    self.limit = limit
    self.ms = ms
    self.windows = {}
end

---Counts the call; whether it is still within the limit
---@param src integer
---@return boolean
function PlayerRateLimit:take(src)
    local now = GetGameTimer()
    local window = self.windows[src]
    if not window or now - window.t > self.ms then
        window = { t = now, n = 0 }
        self.windows[src] = window
    end
    window.n = window.n + 1
    return window.n <= self.limit
end

---@param src integer
function PlayerRateLimit:forget(src)
    self.windows[src] = nil
end
