-- A small progress ring at a world position (a hand, an object), drawn by the NUI. Call it every frame while it should
-- show, like UiDrawText3D: it goes away about 100 ms after the last call. The ring is keyed per resource.
--
-- exports["tgiann-lib"]:UiDrawProgress3D(coords, { progress = 0.4, mode = "fill" }, "myRing")
--   progress 0..1
--   mode "wait" (a white ring that runs down, e.g. the time left), "fill" (the accent ring filling up),
--        "done" (a short accent pulse; call it for about 400 ms)
--   size? ring size in vh, default 3

---@class UiProgress3DData
---@field progress number 0..1
---@field mode? "wait"|"fill"|"done"
---@field size? number vh

local HIDE_AFTER_MS = 100 -- a ring not drawn again for this long is removed

-- an entry's `sent` is what was last sent: only changes go to the NUI
local rings = TimedDrawSet:new(HIDE_AFTER_MS, function(key)
    SendUiMessage("progress3d-remove", key)
end)

---Draws a progress ring at a world position for this frame
---@param coord vector3
---@param data UiProgress3DData
---@param key? string
---@return boolean drawn false when the pause menu is open or the point is off screen
local function uiDrawProgress3D(coord, data, key)
    local fullKey = ("%s_%s"):format(GetInvokingResource() or cache.resource, key or "1")
    if IsPauseMenuActive() then return false end
    local offScreen, x, y = GetHudScreenPositionFromWorldPosition(coord.x, coord.y, coord.z)
    if offScreen then return false end
    local progress = math.min(math.max(tonumber(data.progress) or 0.0, 0.0), 1.0)
    local mode = data.mode or "fill"
    local size = tonumber(data.size) or 3.0
    local entry = rings:touch(fullKey)
    local sig = ("%.4f|%.4f|%.3f|%s|%.2f"):format(x, y, progress, mode, size)
    if entry.sent == sig then return true end
    entry.sent = sig
    SendUiMessage("progress3d-set", { key = fullKey, x = x, y = y, progress = progress, mode = mode, size = size })
    return true
end

Export("UiDrawProgress3D", uiDrawProgress3D)
