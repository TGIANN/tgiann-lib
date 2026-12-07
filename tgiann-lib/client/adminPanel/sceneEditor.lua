-- Screen of the admin lib scene editor (adminPanel/client/tools/scene.lua runs in the script, the toolbar, panels and
-- lists are drawn by core's NUI). The script sends "tgiann-lib:sceneEditor:ui" (open / state / menu / toast / close);
-- what the admin clicks goes back as "tgiann-lib:sceneEditor:fromUi:<resource>". The NUI keeps the mouse while the
-- game keeps every key (KeepInput), so the camera, the gizmo and the shortcuts work beside the toolbar; a text box in
-- focus takes the keys away from the game until it loses focus.

local owner = nil ---@type string|nil

---@param on boolean
local function focus(on)
    SetNuiFocus(on, on)
    SetNuiFocusKeepInput(on)
end

local function close()
    if not owner then return end
    owner = nil
    SendUiMessage("sceneEditor:close")
    focus(false)
end

AddEventHandler("tgiann-lib:sceneEditor:ui", function(resource, action, data)
    if type(resource) ~= "string" or type(action) ~= "string" then return end
    if action == "open" then
        owner = resource
        SendUiMessage("sceneEditor:open", data)
        focus(true)
        return
    end
    if resource ~= owner then return end
    if action == "close" then return close() end
    -- a drawer closing takes its text box along: the blur that gives the keys back may never come
    if action == "dismiss" then SetNuiFocusKeepInput(true) end
    SendUiMessage("sceneEditor:" .. action, data)
end)

RegisterNuiCallback("sceneEditor:post", function(data, cb)
    cb({ ok = true })
    if not owner or type(data) ~= "table" or type(data.name) ~= "string" then return end
    -- typing in a text box: the game gets no keys (WASD, shortcuts, Enter) until the box loses focus
    if data.name == "typing" then SetNuiFocusKeepInput(not data.value) end
    if data.name == "answer" then SetNuiFocusKeepInput(true) end
    TriggerEvent("tgiann-lib:sceneEditor:fromUi:" .. owner, data.name, data.value)
end)

AddEventHandler("onClientResourceStop", function(resource)
    if resource == owner then close() end
end)
