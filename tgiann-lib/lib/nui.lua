-- The Lua side of a NUI page's ready call. Add it to a resource's client_scripts, after "@ox_lib/init.lua":
--     "@tgiann-lib/lib/nui.lua",
--
-- The page calls it once its listeners are in place (fivem-nui-react fetchNuiRetry), with an id made once per page
-- load: `fetchNuiRetry("uiReady", { page: PAGE_LOAD_ID })`, PAGE_LOAD_ID = crypto.randomUUID() at module level.
-- A retry of a call that already arrived carries the same id and runs nothing; a new id is a reloaded page, which gets
-- everything it missed while loading. A call without an id counts as a new page load every time. A message sent
-- before the first call is lost: send setup data from OnReady.
--
--     TgiNui.OnReady(fn, callback?)   fn(page) on every new page load; callback name, default "uiReady"
--     TgiNui.IsReady(callback?)       a page said it is ready

TgiNui = {}

---@type table<string, { page: any, ready: boolean, fns: fun(page: any)[] }>
local callbacks = {}

---@param name string
local function entry(name)
    local e = callbacks[name]
    if e then return e end
    e = { page = nil, ready = false, fns = {} }
    callbacks[name] = e
    RegisterNUICallback(name, function(data, cb)
        cb(true)
        local page = type(data) == "table" and data.page or nil
        if e.ready and page ~= nil and page == e.page then return end
        e.ready, e.page = true, page
        for i = 1, #e.fns do
            local ok, err = pcall(e.fns[i], page)
            if not ok then lib.print.error(("NUI ready handler (%s): %s"):format(name, err)) end
        end
    end)
    return e
end

---@param fn fun(page: any)
---@param callback? string
function TgiNui.OnReady(fn, callback)
    local e = entry(callback or "uiReady")
    e.fns[#e.fns + 1] = fn
end

---@param callback? string
---@return boolean
function TgiNui.IsReady(callback)
    local e = callbacks[callback or "uiReady"]
    return e ~= nil and e.ready
end
