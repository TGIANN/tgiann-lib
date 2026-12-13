-- Admin lib panel host. A script that includes @tgiann-lib/adminPanel/* opens its panel here with
-- the local event "tgiann-lib:adminPanel:open"; the NUI (src/admin) draws it from the script's schema.
-- Every action of the panel is relayed to that script ("tgiann-lib:adminPanel:call:<resource>"), which
-- validates, saves and answers through "tgiann-lib:adminPanel:reply". Data is never saved by core.

local openResource = nil ---@type string|nil
-- the resource whose tabs are on screen: the host or one of its members (schema.host); calls go to it
local activeResource = nil ---@type string|nil
local picking = false

---host resource -> member resources that show their tabs in its panel (members announce themselves on start)
---@type table<string, table<string, true>>
local members = {}

AddEventHandler("tgiann-lib:adminPanel:member", function(resource, host)
    if type(resource) ~= "string" or type(host) ~= "string" or resource == host then return end
    members[host] = members[host] or {}
    members[host][resource] = true
end)

---The open panel shows this resource (its host or one of the host's members).
---@param resource any
---@return boolean
local function inPanel(resource)
    if not openResource or type(resource) ~= "string" then return false end
    return resource == openResource or (members[openResource] or {})[resource] == true
end

-- questions to the scripts of the panel, answered through "tgiann-lib:adminPanel:reply"
local replies = PendingReplies:new()

AddEventHandler("tgiann-lib:adminPanel:reply", function(id, result)
    replies:resolve(id, result)
end)

---Asks the script on screen (or `target`) and waits for its answer.
---@param action string
---@param data table|nil
---@param timeoutMs number|nil
---@param target? string
---@return table
local function call(action, data, timeoutMs, target)
    target = target or activeResource or openResource
    if not openResource or not target then return { ok = false } end
    local id, p = replies:open(target, timeoutMs, { ok = false, errKey = "ADMIN_ERR_TIMEOUT" })
    TriggerEvent("tgiann-lib:adminPanel:call:" .. target, id, action, data)
    return Citizen.Await(p)
end

---The host and every member of the open panel.
---@return string[]
local function panelResources()
    local list = { openResource }
    for member in pairs(members[openResource] or {}) do list[#list + 1] = member end
    return list
end

---Closes the open panel in every script it shows, all at once (a hung script costs one timeout, not one each).
local function closeScripts()
    local list = panelResources()
    if #list == 0 then return end
    local left, done = #list, promise.new()
    for _, res in ipairs(list) do
        CreateThread(function()
            call("close", nil, 5000, res)
            left = left - 1
            if left == 0 then done:resolve(true) end
        end)
    end
    Citizen.Await(done)
end

Export("AdminPanelLang", function()
    return GetLang()
end)

AddEventHandler("tgiann-lib:adminPanel:open", function(resource, snapshot)
    if type(resource) ~= "string" or type(snapshot) ~= "table" then return end
    -- the snapshot of a panel already open (a reload after a refused write) keeps the members as they are
    local reload = openResource == resource
    if openResource and not reload then
        -- one panel at a time: the previous script's panel closes first
        closeScripts()
    end
    openResource = resource
    if not reload then activeResource = resource end
    if type(snapshot.schema) == "string" then snapshot.schema = json.decode(snapshot.schema) end
    SetNuiFocus(true, true)
    SendUiMessage("adminPanel:open", snapshot)
    if reload then return end
    -- every member sends its own snapshot (its server checks the admin and sends only its admin files)
    for member in pairs(members[resource] or {}) do
        CreateThread(function() call("refresh", nil, 5000, member) end)
    end
end)

-- a member's snapshot: its tabs join the open panel of its host
AddEventHandler("tgiann-lib:adminPanel:memberSnapshot", function(resource, snapshot)
    if type(resource) ~= "string" or resource == openResource then return end
    if not inPanel(resource) or type(snapshot) ~= "table" then
        -- its host's panel closed before the snapshot came: the member ran its open hooks, it closes them again
        TriggerEvent("tgiann-lib:adminPanel:call:" .. resource, 0, "close")
        return
    end
    if type(snapshot.schema) == "string" then snapshot.schema = json.decode(snapshot.schema) end
    SendUiMessage("adminPanel:member", snapshot)
end)

AddEventHandler("tgiann-lib:adminPanel:patch", function(resource, patch)
    if not inPanel(resource) then return end
    SendUiMessage("adminPanel:patch", { resource = resource, patch = patch })
end)

AddEventHandler("tgiann-lib:adminPanel:toast", function(resource, text, tone)
    if not inPanel(resource) or type(text) ~= "string" then return end
    SendUiMessage("adminPanel:toast", { text = text, tone = tone == "error" and "error" or "info" })
end)

AddEventHandler("tgiann-lib:adminPanel:lookup", function(resource, name, key, value)
    if not inPanel(resource) then return end
    SendUiMessage("adminPanel:lookup", { resource = resource, name = name, key = key, value = value })
end)

---Closes the open admin panel
local function close()
    if not openResource then return end
    closeScripts()
    openResource = nil
    activeResource = nil
    SetNuiFocus(false, false)
end

-- the admin opened a tab of another resource of the panel: calls go to that script from now on
RegisterNuiCallback("adminPanel:switch", function(data, cb)
    local resource = type(data) == "table" and data.resource or nil
    if not inPanel(resource) then return cb({ ok = false }) end
    activeResource = resource
    cb({ ok = true })
end)

RegisterNuiCallback("adminPanel:close", function(_, cb)
    cb({ ok = true })
    CreateThread(close)
end)

-- patch, refresh, focus, teleport: answered by the script
RegisterNuiCallback("adminPanel:call", function(data, cb)
    local blocked = { pick = true, close = true, worldEdit = true, action = true }
    if type(data) ~= "table" or type(data.action) ~= "string" or blocked[data.action] then return cb({ ok = false }) end
    -- the resource that was on screen when the panel made the call (a save may land after a switch); one that left
    -- the panel meanwhile is not answered by another script with a file of the same name
    if data.resource ~= nil and not inPanel(data.resource) then return cb({ ok = false }) end
    cb(call(data.action, data.data, 30000, data.resource))
end)

RegisterNuiCallback("adminPanel:playerPos", function(_, cb)
    local c = GetEntityCoords(cache.ped)
    local found, groundZ = GetGroundZFor_3dCoord(c.x, c.y, c.z, false)
    cb({ x = c.x, y = c.y, z = found and groundZ or c.z - 1.0, w = GetEntityHeading(cache.ped) })
end)

-- the panel asks before it sends a model or an anim dict: the server cannot know what the game has
RegisterNuiCallback("adminPanel:check", function(data, cb)
    if type(data) ~= "table" or type(data.value) ~= "string" then return cb({ ok = false }) end
    if data.kind == "model" then
        local hash = tonumber(data.value) or joaat(data.value)
        return cb({ ok = IsModelInCdimage(hash) and IsModelValid(hash) })
    end
    if data.kind == "animDict" then return cb({ ok = DoesAnimDictExist(data.value) }) end
    cb({ ok = false })
end)

-- freecam placement: the panel hides, the script supplies the ghost and runs the creator
RegisterNuiCallback("adminPanel:pick", function(data, cb)
    if not openResource or picking or type(data) ~= "table" then return cb({ ok = false }) end
    picking = true
    SetNuiFocus(false, false)
    SendUiMessage("adminPanel:minimize", true)
    local result = call("pick", data)
    picking = false
    if openResource then
        SetNuiFocus(true, true)
        SendUiMessage("adminPanel:minimize", false)
    end
    cb(result)
end)

-- interactive world editor of the script (screen on a bench, a point): the panel hides meanwhile
RegisterNuiCallback("adminPanel:worldEdit", function(data, cb)
    if not openResource or picking or type(data) ~= "table" then return cb({ ok = false }) end
    picking = true
    SetNuiFocus(false, false)
    SendUiMessage("adminPanel:minimize", true)
    local result = call("worldEdit", data)
    picking = false
    if openResource then
        SetNuiFocus(true, true)
        SendUiMessage("adminPanel:minimize", false)
    end
    cb(result)
end)

-- a script action (a button, a bulk action, an import); hide = true runs it with the panel hidden (world work).
-- The script may take the NUI focus for its own page meanwhile and gives it back before it answers.
RegisterNuiCallback("adminPanel:action", function(data, cb)
    if not openResource or picking or type(data) ~= "table" or type(data.action) ~= "string" then return cb({ ok = false }) end
    picking = true
    local hide = data.hide == true
    if hide then
        SetNuiFocus(false, false)
        SendUiMessage("adminPanel:minimize", true)
    end
    local result = call("action", data)
    picking = false
    if hide and openResource then
        SetNuiFocus(true, true)
        SendUiMessage("adminPanel:minimize", false)
    end
    cb(result)
end)

-- FiveM puts the frame that takes the NUI focus at z-index 99999 and renumbers the others by focus order: another
-- resource's page taking the focus would cover the open panel. The panel's page asks for this when it loses the focus;
-- the lib's frame goes back above every page. Not while a pick, world edit or action runs: the panel is hidden then and
-- its full-screen frame on top would take the clicks of the page the script shows
local PANEL_Z = 100000
RegisterNuiCallback("adminPanel:raise", function(_, cb)
    if openResource and not picking then SetNuiZindex(PANEL_Z) end
    cb({ ok = true })
end)

AddEventHandler("onClientResourceStop", function(resource)
    if resource == cache.resource then
        if openResource then SetNuiFocus(false, false) end
        return
    end
    -- what it was asked is answered now, so a pick or world edit it ran gives the panel back
    replies:dropTarget(resource, { ok = false })
    -- a member stopped: it announces itself again when it starts
    for _, list in pairs(members) do
        if list[resource] and inPanel(resource) then
            if activeResource == resource then activeResource = openResource end
            SendUiMessage("adminPanel:memberGone", resource)
        end
        list[resource] = nil
    end
    if resource ~= openResource then return end
    openResource = nil
    activeResource = nil
    picking = false
    SetNuiFocus(false, false)
    SendUiMessage("adminPanel:close", true)
end)
