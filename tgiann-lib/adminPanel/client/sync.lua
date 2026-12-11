-- tgiann-lib admin lib, client part (loaded by adminPanel/init.lua). Runs inside the script: world data (files with
-- sync = "all") is read from the script's own data/*.json (FiveM's cached copy, from when the resource started), the
-- records changed since then come from the server once, every later edit as a patch. The panel itself is drawn by
-- tgiann-lib; this part answers its calls (client/adminPanel/bridge.lua in core) through local events.
assert(AdminPanel and AdminPanel.schema, "tgiann-lib admin lib: AdminPanel.Define(schema) must run in a shared script before the client part")

local schema = AdminPanel.schema
local resource = cache.resource
AdminPanel.ready = false

---Runs a script hook; an error is printed, never thrown into the lib. Returns what the hook returned (nothing on error).
---@param name string
---@param ... any fn, args
---@return any ...
function AdminPanel.RunHook(name, ...)
    local res = table.pack(pcall(...))
    if not res[1] then
        lib.print.error(("admin %s hook failed: %s"):format(name, tostring(res[2])))
        return
    end
    return table.unpack(res, 2, res.n)
end

local run = AdminPanel.RunHook

---@param records table<string, table<string, table>>
local function load(records)
    for file, spec in pairs(schema.files) do
        if spec.sync == "all" then AdminPanel.Load(file, (AdminPanel.WithDefaults(file, records[file] or {}))) end
    end
    AdminPanel.ready = true
    for _, fn in ipairs(AdminPanel.hooks.ready) do run("ready", fn) end
    -- other resources that mirror this script's panel data (tgiann-lib's inventory bridge) read it again now
    TriggerEvent("tgiann-lib:adminPanel:ready", resource)
end

-- the files as they were when the resource started, then only what changed since (server/main.lua)
RegisterNetEvent(AdminPanel.EventName("changes"))
AddEventHandler(AdminPanel.EventName("changes"), function(changes)
    if AdminPanel.ready or type(changes) ~= "table" then return end
    local records = {}
    for file, spec in pairs(schema.files) do
        if spec.sync == "all" then
            ---@type table<string, table?> a deleted record leaves the list
            local list = AdminPanel.ReadFile(file)
            for key, record in pairs(type(changes[file]) == "table" and changes[file] or {}) do
                list[key] = record or nil
            end
            records[file] = list
        end
    end
    load(records)
end)

CreateThread(function()
    TriggerServerEvent(AdminPanel.EventName("requestChanges"))
    -- a member panel joins its host's panel (core keeps the list while both run)
    if schema.host then TriggerEvent("tgiann-lib:adminPanel:member", resource, schema.host) end
end)

-- core restarted: its member list starts empty, the member announces itself again
if schema.host then
    AddEventHandler("onClientResourceStart", function(started)
        if started == "tgiann-lib" then TriggerEvent("tgiann-lib:adminPanel:member", resource, schema.host) end
    end)
end

---@param patch table
local function applyWorldPatch(patch)
    for _, fn in ipairs(AdminPanel.hooks.before[patch.file] or {}) do run("before", fn, patch.key, patch) end
    AdminPanel.ApplyPatch(patch)
    -- a rename builds the record again under its new key
    local key = patch.action == "rename" and patch.value or patch.key
    for _, fn in ipairs(AdminPanel.hooks.after[patch.file] or {}) do run("after", fn, key, patch) end
end

RegisterNetEvent(AdminPanel.EventName("patch"))
AddEventHandler(AdminPanel.EventName("patch"), function(patch)
    if type(patch) ~= "table" or not schema.files[patch.file] then return end
    -- a patch can outrun the changes answer; re-applying one the answer already holds is harmless
    while not AdminPanel.ready do Wait(100) end
    applyWorldPatch(patch)
    TriggerEvent("tgiann-lib:adminPanel:patch", resource, patch)
end)

-- many patches of one file at once (AdminPanel.CommitMany): the runtime rebuilds once
RegisterNetEvent(AdminPanel.EventName("patches"))
AddEventHandler(AdminPanel.EventName("patches"), function(file, patches)
    if type(patches) ~= "table" or not schema.files[file] then return end
    while not AdminPanel.ready do Wait(100) end
    for _, patch in ipairs(patches) do
        for _, fn in ipairs(AdminPanel.hooks.before[file] or {}) do run("before", fn, patch.key, patch) end
    end
    AdminPanel.ApplyPatches(file, patches)
    for _, patch in ipairs(patches) do
        for _, fn in ipairs(AdminPanel.hooks.after[file] or {}) do run("after", fn, patch.key, patch) end
        TriggerEvent("tgiann-lib:adminPanel:patch", resource, patch)
    end
end)

RegisterNetEvent(AdminPanel.EventName("adminPatches"))
AddEventHandler(AdminPanel.EventName("adminPatches"), function(file, patches)
    if type(patches) ~= "table" or not schema.files[file] then return end
    for _, patch in ipairs(patches) do TriggerEvent("tgiann-lib:adminPanel:patch", resource, patch) end
end)

-- server-only files (sync = "admin") only reach open panels
RegisterNetEvent(AdminPanel.EventName("adminPatch"))
AddEventHandler(AdminPanel.EventName("adminPatch"), function(patch)
    if type(patch) ~= "table" or not schema.files[patch.file] then return end
    TriggerEvent("tgiann-lib:adminPanel:patch", resource, patch)
end)

---Shows a value in this admin's open panel only (AdminPanel.SetLookup on the server reaches every open panel),
---e.g. a just recorded picture before its file is served.
---@param name string
---@param key string
---@param value any
function AdminPanel.ShowLookup(name, key, value)
    TriggerEvent("tgiann-lib:adminPanel:lookup", resource, name, key, value)
end

-- entries of script lookups changed (AdminPanel.SetLookup, every change of one server tick together)
RegisterNetEvent(AdminPanel.EventName("lookups"))
AddEventHandler(AdminPanel.EventName("lookups"), function(entries)
    if type(entries) ~= "table" then return end
    for _, entry in ipairs(entries) do
        if type(entry) == "table" and type(entry.name) == "string" and type(entry.key) == "string" then
            TriggerEvent("tgiann-lib:adminPanel:lookup", resource, entry.name, entry.key, entry.value)
        end
    end
end)

RegisterNetEvent(AdminPanel.EventName("adminSnapshot"))
AddEventHandler(AdminPanel.EventName("adminSnapshot"), function(snapshot)
    if type(snapshot) ~= "table" then return end
    -- the world files are here already (the server sends only the server-only ones)
    while not AdminPanel.ready do Wait(100) end
    snapshot.records = type(snapshot.records) == "table" and snapshot.records or {}
    for file, spec in pairs(schema.files) do
        if spec.sync == "all" then snapshot.records[file] = AdminPanel.records[file] end
    end
    local lookups = type(snapshot.lookups) == "table" and snapshot.lookups or {}
    lookups.custom = type(lookups.custom) == "table" and lookups.custom or {}
    -- a lookup that fails is empty, the panel still opens
    for name, fn in pairs(AdminPanel.hooks.clientLookup) do lookups.custom[name] = run("clientLookup " .. name, fn) or {} end
    snapshot.lookups = lookups
    snapshot.resource = resource
    snapshot.lang = config.langs and config.langs[config.lang] or {}
    for _, fn in ipairs(AdminPanel.hooks.open) do run("open", fn, snapshot) end
    AdminPanel.open = true
    -- a member's tabs go into its host's open panel
    TriggerEvent(schema.host and "tgiann-lib:adminPanel:memberSnapshot" or "tgiann-lib:adminPanel:open", resource, snapshot)
end)

---true while this script's panel is on screen (closed by the admin or replaced by another script's panel)
AdminPanel.open = false

---Shows a message in this script's open panel (a notification that would hide behind it). tone: "error" | "info".
---@param text string
---@param tone? "error"|"info"
function AdminPanel.Toast(text, tone)
    TriggerEvent("tgiann-lib:adminPanel:toast", resource, text, tone or "info")
end
