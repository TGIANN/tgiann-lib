-- tgiann-lib admin lib: store = "remote" files, rows of a big database table. The panel asks for one page at a
-- time (search, sidebar filter, cursor) and for the current record when it opens one; the script answers with
-- AdminPanel.OnQuery / AdminPanel.OnFetch. Rows sent to a panel are cached in AdminPanel.records (dropped when the
-- last panel closes, server/main.lua), so the write path (validation, rules, OnApplied, broadcast) is the usual one.
local schema = AdminPanel.schema

-- reads per admin per window: a search box sends one per pause in typing
local reads = AdminPanelWriteBudget:new(60, 10)
-- rows kept per file while panels stay open; past it the cache starts again from the page just read (a record that
-- is not cached is read again with OnFetch before a patch is checked, AdminPanel.EnsureRemote)
local CACHE_MAX = 2000
-- rows one page may hold
local PAGE_MAX = 200
local cacheSize = {} ---@type table<string, number>

---@param file string
---@param key string
---@param record table|nil
local function remember(file, key, record)
    local cached = AdminPanel.records[file]
    if record and cached[key] == nil then
        if (cacheSize[file] or 0) >= CACHE_MAX then
            cached = {}
            AdminPanel.records[file] = cached
            cacheSize[file] = 0
        end
        cacheSize[file] = (cacheSize[file] or 0) + 1
    elseif not record and cached[key] ~= nil then
        cacheSize[file] = math.max(0, (cacheSize[file] or 1) - 1)
    end
    cached[key] = record
end

---Called by server/main.lua when the last panel closed and the remote caches were emptied.
function AdminPanel.ResetRemoteCache()
    cacheSize = {}
end

local warned = {} ---@type table<string, boolean>

---A key the panel can also patch (the file's keyMax / keyPattern); a row with another key is dropped with one warning.
---@param file string
---@param key any
---@return boolean
local function validKey(file, key)
    if AdminPanel.ValidKey(file, key) then return true end
    if not warned[file] then
        warned[file] = true
        lib.print.warn(("admin rows of %s dropped: key %s does not match keyPattern / keyMax of the file"):format(file, tostring(key)))
    end
    return false
end

---@param src number
---@param file string
---@param key string
---@return table|nil record
local function fetch(src, file, key)
    local ok, record = pcall(AdminPanel.hooks.fetch[file], src, key)
    if not ok then
        lib.print.error(("admin fetch of %s failed: %s"):format(file, tostring(record)))
        return nil
    end
    return type(record) == "table" and record or nil
end

---Before a patch is checked: a remote record that left the cache (or was never listed) is read again, so a create
---on a key the database already has is refused and an edit of an open record still finds it.
---@param src number
---@param patch any
function AdminPanel.EnsureRemote(src, patch)
    if type(patch) ~= "table" or type(patch.file) ~= "string" then return end
    local spec = schema.files[patch.file]
    if not spec or spec.store ~= "remote" or not AdminPanel.hooks.fetch[patch.file] then return end
    local cached = AdminPanel.records[patch.file]
    for _, key in ipairs({ patch.key, patch.action == "rename" and patch.value or nil }) do
        if cached[key] == nil and AdminPanel.ValidKey(patch.file, key) then
            local record = fetch(src, patch.file, key)
            if record then remember(patch.file, key, record) end
        end
    end
end

---@param src number
---@param file any
---@param hooks table
---@return function|nil fn
---@return string|nil errKey nil together with no fn = no answer at all (not an admin with the panel open)
local function remoteHook(src, file, hooks)
    local spec = type(file) == "string" and schema.files[file]
    if not spec or spec.store ~= "remote" or not hooks[file] then return nil, "ADMIN_ERR_INVALID" end
    -- a player who is not an admin with this panel open gets no answer: a spammed event costs no latent send
    if not AdminPanel.watchers[src] or not AdminPanel.IsAdmin(src) then return nil, nil end
    if not AdminPanel.ready then return nil, "ADMIN_ERR_TIMEOUT" end
    if not reads:take(src) then return nil, "ADMIN_ERR_RATE_LIMIT" end
    return hooks[file]
end

---@param s string
---@param max integer characters
---@return string
local function cut(s, max)
    if not utf8.len(s) then return "" end
    local stop = utf8.offset(s, max + 1)
    return stop and s:sub(1, stop - 1) or s
end

---A cursor the script returned (or the panel sends back): a whole number from 0 or a short string, else none.
---@param cursor any
---@return integer|string|nil
local function validCursor(cursor)
    if math.type(cursor) == "integer" and cursor >= 0 then return cursor end
    if type(cursor) == "string" and #cursor > 0 and #cursor <= 128 then return cursor end
    return nil
end

RegisterNetEvent(AdminPanel.EventName("remoteQuery"))
AddEventHandler(AdminPanel.EventName("remoteQuery"), function(requestId, file, query)
    local src = source
    if type(requestId) ~= "number" then return end
    local fn, errKey = remoteHook(src, file, AdminPanel.hooks.query)
    if not fn and not errKey then return end
    local result = { ok = false, errKey = errKey }
    if fn then
        query = type(query) == "table" and query or {}
        -- search is raw text: a hook escapes LIKE wildcards (% _) itself; filter is one of the tab's list.sub ids
        local q = {
            search = type(query.search) == "string" and cut(query.search, 60) or "",
            filter = type(query.filter) == "string" and cut(query.filter, 64) or "",
            cursor = validCursor(query.cursor),
        }
        local ok, res = pcall(fn, src, q)
        if not ok then
            lib.print.error(("admin query of %s failed: %s"):format(file, tostring(res)))
            result.errKey = "ADMIN_ERR_INVALID"
        elseif type(res) == "table" then
            local rows = {}
            for _, row in ipairs(type(res.rows) == "table" and res.rows or {}) do
                if #rows >= PAGE_MAX then
                    lib.print.warn(("admin query of %s returned more than %d rows, the rest was dropped"):format(file, PAGE_MAX))
                    break
                end
                if type(row) == "table" and validKey(file, row.key) and type(row.record) == "table" then
                    remember(file, row.key, row.record)
                    rows[#rows + 1] = { key = row.key, record = row.record }
                end
            end
            -- a cursor the panel could not send back ends the list instead of repeating page one
            result = { ok = true, rows = rows, cursor = validCursor(res.cursor) }
        end
    end
    TriggerLatentClientEvent(AdminPanel.EventName("remoteResult"), src, 500000, requestId, result)
end)

RegisterNetEvent(AdminPanel.EventName("remoteFetch"))
AddEventHandler(AdminPanel.EventName("remoteFetch"), function(requestId, file, key)
    local src = source
    if type(requestId) ~= "number" then return end
    local fn, errKey = remoteHook(src, file, AdminPanel.hooks.fetch)
    if not fn and not errKey then return end
    local result = { ok = false, errKey = errKey }
    if fn and AdminPanel.ValidKey(file, key) then
        -- false = gone (deleted meanwhile, or the hook failed): the panel drops it from its list
        local record = fetch(src, file, key)
        remember(file, key, record)
        result = { ok = true, record = record or false }
    end
    TriggerLatentClientEvent(AdminPanel.EventName("remoteResult"), src, 500000, requestId, result)
end)

AddEventHandler("playerDropped", function()
    reads:forget(source)
end)
