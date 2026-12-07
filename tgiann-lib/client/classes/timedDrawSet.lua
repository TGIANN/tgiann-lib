---Things a script draws every frame (a 3D text, a progress ring): each key is shown while it keeps being drawn and is
---removed `hideAfterMs` after its last draw. The sweep runs only while a key is shown. Used by
---client/interface/uiDrawText3D.lua and uiDrawProgress3D.lua, one instance each.
---@class TimedDrawSet : OxClass
---@field entries table<string, { at: integer, sent?: string }> key -> last draw (+ what the user last sent)
---@field hideAfterMs integer
---@field onRemove fun(key: string) takes the key off the screen
---@field interval? number the sweep, nil while nothing is shown
TimedDrawSet = Class("TimedDrawSet")

---@param hideAfterMs integer a key not drawn again for this long is removed
---@param onRemove fun(key: string)
function TimedDrawSet:constructor(hideAfterMs, onRemove)
    self.entries = {}
    self.hideAfterMs = hideAfterMs
    self.onRemove = onRemove
end

---Marks a key drawn now
---@param key string
---@return { at: integer, sent?: string } entry
---@return boolean isNew the key was not shown before
function TimedDrawSet:touch(key)
    local entry = self.entries[key]
    local isNew = entry == nil
    if isNew then
        entry = { at = 0 }
        self.entries[key] = entry
    end
    entry.at = GetGameTimer()
    if not self.interval then self.interval = SetInterval(function() self:_sweep() end, self.hideAfterMs) end
    return entry, isNew
end

---Takes a key off the screen now (also when it was not shown: the NUI drops it anyway)
---@param key string
function TimedDrawSet:remove(key)
    self.onRemove(key)
    self.entries[key] = nil
end

---@private
function TimedDrawSet:_sweep()
    local now = GetGameTimer()
    for key, entry in pairs(self.entries) do
        if now > entry.at + self.hideAfterMs then self:remove(key) end
    end
    if not next(self.entries) then
        ClearInterval(self.interval --[[@as number]])
        self.interval = nil
    end
end
