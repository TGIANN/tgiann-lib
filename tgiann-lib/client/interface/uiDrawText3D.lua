-- Key prompts at a world position, drawn by the NUI. Call it every frame while it should show: it goes away about
-- 100 ms after the last call. A text is keyed per resource.
--
-- exports["tgiann-lib"]:uiDrawText3D(coords, { { "E", t("ownerPanel") } }, "myKey")

local HIDE_AFTER_MS = 100 -- a text not drawn again for this long is removed

---@param key string
local function closeUiDrawText(key)
    if configCore.custom.uiDrawText3D.active then
        configCore.custom.uiDrawText3D.closeFunc(key)
    else
        SendUiMessage("remove-drawtext3d", key)
    end
end

local texts = TimedDrawSet:new(HIDE_AFTER_MS, closeUiDrawText)

---Removes a text before it times out
---@param key? string the key it was drawn with, default "1"
Export("closeUiDrawText", function(key)
    texts:remove(("%s_%s"):format(GetInvokingResource() or cache.resource, key or "1"))
end)

---Draws key prompts at a world position for this frame
---@param coord vector3
---@param data [string, string][] { key, text } pairs shown side by side
---@param key? string unique per resource, default "1"
---@return boolean drawn false when the pause menu is open or the point is off screen
function UiDrawText3D(coord, data, key)
    if IsPauseMenuActive() then return false end
    local offScreen, x, y = GetHudScreenPositionFromWorldPosition(coord.x, coord.y, coord.z)
    if offScreen then return false end

    local keyVal = ("%s_%s"):format(GetInvokingResource() or cache.resource, key or "1")
    local _, isNew = texts:touch(keyVal)
    if configCore.custom.uiDrawText3D.active then
        if isNew or configCore.custom.uiDrawText3D.triggerEveryTick then
            configCore.custom.uiDrawText3D.openFunc(keyVal, data, coord, { x = x, y = y })
        end
    else
        SendUiMessage("set-drawtext3d", { x = x, y = y, data = data, key = keyVal })
    end
    return true
end

Export("uiDrawText3D", UiDrawText3D)
Export("DrawText3D", UiDrawText3D)
