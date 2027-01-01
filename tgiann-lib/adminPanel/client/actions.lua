-- tgiann-lib admin lib: answers the calls of the core panel (client/adminPanel/bridge.lua in core) for this
-- script: patches, focus, teleport, world picks and the script's world editors.
local resource = cache.resource
local run = AdminPanel.RunHook

local requests = AdminPanelRequests:new(30000)

RegisterNetEvent(AdminPanel.EventName("patchResult"))
AddEventHandler(AdminPanel.EventName("patchResult"), function(id, ok, errKey, refusedOnes)
    requests:resolve(id, { ok = ok == true, errKey = errKey, refused = refusedOnes })
end)

RegisterNetEvent(AdminPanel.EventName("remoteResult"))
AddEventHandler(AdminPanel.EventName("remoteResult"), function(id, result)
    requests:resolve(id, type(result) == "table" and result or { ok = false })
end)

RegisterNetEvent(AdminPanel.EventName("importResult"))
AddEventHandler(AdminPanel.EventName("importResult"), function(id, result)
    requests:resolve(id, type(result) == "table" and result or { ok = false })
end)

-- built-in import of the panel's own export (server/importer.lua): import = { action = "lib:import", ... }
AdminPanel.OnAction("lib:import", function(data)
    return requests:send(function(id) tgiLib.TriggerLatentServerEvent(AdminPanel.EventName("import"), id, data.file, data.values or {}) end)
end)

RegisterNetEvent(AdminPanel.EventName("deleteRecordsResult"))
AddEventHandler(AdminPanel.EventName("deleteRecordsResult"), function(id, result)
    requests:resolve(id, type(result) == "table" and result or { ok = false })
end)

-- built-in bulk delete of the ticked records (server/commit.lua): bulk = { action = "lib:delete", ... }
AdminPanel.OnAction("lib:delete", function(data)
    return requests:send(function(id) tgiLib.TriggerLatentServerEvent(AdminPanel.EventName("deleteRecords"), id, data.file, data.keys or {}) end)
end)

---@param record table|nil
---@param path string
local function valueAt(record, path)
    local v = record
    for part in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        -- "cabins.2.seat": a number part indexes a list
        local n = tonumber(part)
        v = n and v[n] ~= nil and v[n] or v[part]
    end
    return v
end

local previewFile = nil

---What the panel UI asks for, by action name: the answer goes back to the UI
---@type table<string, fun(data: table): table?>
local ACTIONS = {}

---@param file string
---@param patch table
local function refused(file, patch)
    for _, fn in ipairs(AdminPanel.hooks.refused[file] or {}) do run("refused", fn, patch) end
end

---latent upload: a long list must not overflow a regular event
ACTIONS.patch = function(data)
    local result = requests:send(function(id) tgiLib.TriggerLatentServerEvent(AdminPanel.EventName("applyPatch"), id, data) end)
    if not result.ok then refused(data.file, data) end
    return result
end

---many patches of one file in one write (a bulk on a grid header)
ACTIONS.patches = function(data)
    local result = requests:send(function(id) tgiLib.TriggerLatentServerEvent(AdminPanel.EventName("applyPatches"), id, data.file, data.patches) end)
    if not result.ok then
        for i, patch in ipairs(data.patches) do
            if not result.refused or lib.table.contains(result.refused, i) then refused(data.file, patch) end
        end
    end
    return result
end

---store = "remote": one page of rows, one fresh record (server/remote.lua)
ACTIONS.query = function(data)
    return requests:send(function(id) TriggerServerEvent(AdminPanel.EventName("remoteQuery"), id, data.file, data.query) end)
end

ACTIONS.fetch = function(data)
    return requests:send(function(id) TriggerServerEvent(AdminPanel.EventName("remoteFetch"), id, data.file, data.key) end)
end

ACTIONS.refresh = function()
    TriggerServerEvent(AdminPanel.EventName("requestAdminSnapshot"))
    return { ok = true }
end

---@param tabId string|nil
---@param info table
local function tabShown(tabId, info)
    for _, fn in ipairs(AdminPanel.hooks.tab) do run("tab", fn, tabId, info) end
end

---the tab on screen (nil while the panel is hidden by a world tool); a sidePreview tab sends where its ped stands
ACTIONS.tab = function(data)
    tabShown(type(data.tab) == "string" and data.tab or nil, { previewX = tonumber(data.previewX) })
    return { ok = true }
end

---@param v any
---@param min number
---@param max number
---@param default number
---@return number
local function clampNumber(v, min, max, default)
    v = tonumber(v)
    if not v or v ~= v then return default end
    return math.min(math.max(v, min), max)
end

---the admin moved the side preview (tab previewControls): the whole view, checked before the script sees it
ACTIONS.previewView = function(data)
    ---@type AdminPanelPreviewView
    local view = {
        yaw = clampNumber(data.yaw, -1e6, 1e6, 0.0) % 360.0,
        span = clampNumber(data.span, 0.2, 1.4, 1.3),
        height = clampNumber(data.height, 0.0, 1.0, 0.5),
        auto = data.auto == true,
        turn = math.floor(clampNumber(data.turn, -1, 1, 0)),
        reset = data.reset == true,
    }
    for _, fn in ipairs(AdminPanel.hooks.previewView) do run("previewView", fn, view) end
    return { ok = true }
end

ACTIONS.close = function()
    tabShown(nil, {})
    if previewFile and AdminPanel.hooks.preview[previewFile] then run("preview", AdminPanel.hooks.preview[previewFile], nil) end
    previewFile = nil
    AdminPanel.open = false
    for _, fn in ipairs(AdminPanel.hooks.close) do run("close", fn) end
    TriggerServerEvent(AdminPanel.EventName("adminClosed"))
    return { ok = true }
end

ACTIONS.focus = function(data)
    if previewFile and previewFile ~= data.file and AdminPanel.hooks.preview[previewFile] then
        run("preview", AdminPanel.hooks.preview[previewFile], nil)
    end
    previewFile = data.file
    local fn = data.file and AdminPanel.hooks.preview[data.file]
    if fn then run("preview", fn, data.key) end
    return { ok = true }
end

ACTIONS.teleport = function(data)
    local fn = AdminPanel.hooks.teleport[data.file]
    local pos = fn and fn(data.key, data.path) or nil
    if not pos then
        -- default: the record's first vec4 / vec3 field given by the panel
        local v = data.path and valueAt(AdminPanel.Get(data.file, data.key), data.path)
        if type(v) == "table" and v.x then pos = vector4(v.x, v.y, v.z, v.w or 0.0) end
    end
    if not pos then return { ok = false } end
    SetEntityCoords(cache.ped, pos.x, pos.y, pos.z, false, false, false, false)
    SetEntityHeading(cache.ped, pos.w)
    return { ok = true }
end

---@param state { heading?: number }
---@return table[]
local function keyHelp(state)
    local lang = exports["tgiann-lib"]:AdminPanelLang()
    return {
        { icon = "eKey", label = lang.ADMIN_CREATOR_PLACE },
        { icon = "enterKey", label = lang.ADMIN_CREATOR_CONFIRM },
        { icon = "backspaceKey", label = lang.ADMIN_CREATOR_CANCEL },
        { icon = "mouseScroll", label = ("%s: %.0f°"):format(lang.ADMIN_CREATOR_ROTATE, state.heading or 0.0) },
        { icon = "shiftKey", label = lang.ADMIN_CREATOR_FAST },
    }
end

-- a point with a ground marker (point widget `marker`): R / F height, mouse wheel size
---@param state { height?: number, size?: number }
---@return table[]
local function markerKeyHelp(state)
    local lang = exports["tgiann-lib"]:AdminPanelLang()
    return {
        { icon = "eKey", label = lang.ADMIN_CREATOR_PLACE },
        { icon = "enterKey", label = lang.ADMIN_CREATOR_CONFIRM },
        { icon = "backspaceKey", label = lang.ADMIN_CREATOR_CANCEL },
        { icon = "rKey", label = lang.ADMIN_CREATOR_MARKER_UP },
        { icon = "fKey", label = ("%s: %.2f m"):format(lang.ADMIN_CREATOR_MARKER_DOWN, state.height or 0.0) },
        { icon = "mouseScroll", label = ("%s: %.1f m"):format(lang.ADMIN_CREATOR_MARKER_SIZE, state.size or 0.0) },
        { icon = "shiftKey", label = lang.ADMIN_CREATOR_FAST },
    }
end

ACTIONS.pick = function(data)
    local hook = AdminPanel.hooks.pick[data.file]
    local record = data.key and AdminPanel.Get(data.file, data.key) or data.record
    local preview = nil
    if hook then
        local ok, result = pcall(hook, data.key, data.path, "before", record)
        if ok then preview = result end
    end
    local v = data.value
    local value = nil
    if type(v) == "table" and v.x then
        value = data.mode == "point4" and vector4(v.x + 0.0, v.y + 0.0, v.z + 0.0, (v.w or 0.0) + 0.0) or vector3(v.x + 0.0, v.y + 0.0, v.z + 0.0)
    end
    local marker = data.mode == "point" and type(data.marker) == "table" and data.marker or nil
    if marker then preview = { marker = marker } end
    -- point `ped`: the ghost is that very ped doing its scenario / animation, so the admin places what will stand there
    if not marker and type(data.ped) == "table" and type(data.ped.model) == "string" then preview = AdminPanel.Ped.Preview(data.ped) end
    -- point `player`: a place the player is put (a spawn, a fitting room): the ghost is the admin's own character
    if not marker and data.player == true then preview = { clonePlayer = true, offset = { x = 0.0, y = 0.0, z = 1.0 } } end
    -- point `prop`: the ghost is the prop that will stand there (a bench, a table)
    if not marker and type(data.prop) == "string" and data.prop ~= "" then preview = { prop = data.prop } end
    local ok, result, size = pcall(function()
        return exports["tgiann-lib"]:StartZoneCreator({ mode = data.mode or "point4", value = value, preview = preview, keyHelp = marker and markerKeyHelp or keyHelp })
    end)
    if not ok then lib.print.error(("zone creator failed: %s"):format(tostring(result))) end
    if hook then pcall(hook, data.key, data.path, "after", record) end
    if not ok or not result then return { ok = false } end
    return { ok = true, value = { x = result.x, y = result.y, z = result.z, w = result.w, size = size } }
end

---a search the server answers while the admin types (source "players")
ACTIONS.search = function(data)
    if type(data.source) ~= "string" or type(data.query) ~= "string" then return { ok = false } end
    return { ok = true, value = lib.callback.await(AdminPanel.EventName("search"), false, data.source, data.query) }
end

ACTIONS.worldEdit = function(data)
    local fn = AdminPanel.hooks.worldEdit[data.tool or ""]
    if not fn then return { ok = false } end
    data.record = data.key and AdminPanel.Get(data.file, data.key) or nil
    local value = fn(data)
    if value == nil then return { ok = false } end
    return { ok = true, value = value }
end

ACTIONS.action = function(data)
    local fn = AdminPanel.hooks.action[data.action or ""]
    if not fn then return { ok = false } end
    data.record = data.key and AdminPanel.Get(data.file, data.key) or nil
    local result = fn(data)
    if type(result) ~= "table" then return { ok = result ~= nil and result ~= false } end
    return result
end

AddEventHandler("tgiann-lib:adminPanel:call:" .. resource, function(id, action, data)
    local fn = ACTIONS[action]
    CreateThread(function()
        local ok, result = false, nil
        if fn then ok, result = pcall(fn, type(data) == "table" and data or {}) end
        if not ok and fn then lib.print.error(("admin action %s failed: %s"):format(action, tostring(result))) end
        TriggerEvent("tgiann-lib:adminPanel:reply", id, ok and result or { ok = false })
    end)
end)
