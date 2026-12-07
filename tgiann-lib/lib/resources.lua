-- Which other resources run, kept current while they start and stop. Add it to shared_scripts after
-- @ox_lib/init.lua, instead of calling GetResourceState in every file:
--     "@tgiann-lib/lib/resources.lua",
--
--     IsResourceStarted(name)           true while the resource runs
--     FirstStartedResource(list)        the first running name of an ordered list, nil when none of them runs
--     OnResourceStateChange(name, fn)   fn(started) every time that resource starts or stops
--     HasExport(resource, export)       the resource runs and has registered that export
--
-- Ask when the answer is needed: `local x = IsResourceStarted("y")` at the top of a file keeps the answer of the
-- moment the script started, which is the staleness this file removes. Asking is a table read, no native call.
-- Names given through provide (qb-core on Qbox) work too.

---@type table<string, boolean> started state of every name asked about so far
local states = {}
---@type table<string, fun(started: boolean)[]>
local watchers = {}

---@param name string
---@param started boolean
local function set(name, started)
    local old = states[name]
    states[name] = started
    if old == nil or old == started or not watchers[name] then return end
    for _, fn in ipairs(watchers[name]) do
        local ok, err = pcall(fn, started)
        if not ok then lib.print.error(("resource state handler (%s): %s"):format(name, err)) end
    end
end

---@param name string
---@return boolean
function IsResourceStarted(name)
    local started = states[name]
    if started == nil then
        started = GetResourceState(name) == "started"
        states[name] = started
    end
    return started
end

---@param list string[] resource names, the first one has priority
---@return string?
function FirstStartedResource(list)
    for i = 1, #list do
        if IsResourceStarted(list[i]) then return list[i] end
    end
end

---@param name string
---@param fn fun(started: boolean)
function OnResourceStateChange(name, fn)
    IsResourceStarted(name)
    local list = watchers[name]
    if not list then
        list = {}
        watchers[name] = list
    end
    list[#list + 1] = fn
end

---Not cached: a script may register its exports a while after it starts
---@param resource string
---@param export string
---@return boolean
function HasExport(resource, export)
    if not IsResourceStarted(resource) then return false end
    -- an export answers its own local event with its function; reading exports[res][name] throws when it is missing
    local found = false
    TriggerEvent(("__cfx_export_%s_%s"):format(resource, export), function() found = true end)
    return found
end

-- Inside onResourceStart the resource is still "starting", inside onResourceStop still "started" (measured on the
-- server, 2026-12-06): the event's own name is set at once, every other known name is read again a tick later,
-- when the states have settled. That second read also covers names given through provide, which never arrive as
-- the event's name.
local pending = false
local function refreshAll()
    pending = false
    for name in pairs(states) do set(name, GetResourceState(name) == "started") end
end

---@param name string
---@param started boolean
local function onChange(name, started)
    if states[name] ~= nil then set(name, started) end
    if pending then return end
    pending = true
    SetTimeout(0, refreshAll)
end

AddEventHandler("onResourceStart", function(name) onChange(name, true) end)
AddEventHandler("onResourceStop", function(name) onChange(name, false) end)
