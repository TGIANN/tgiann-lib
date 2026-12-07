-- tgiann-lib admin lib: lists the panel picks from (items, jobs, businesses, accounts, item pictures).

---@return table
local function core()
    return tgiLib or exports["tgiann-lib"]:getCore()
end

---@param value any
local function langText(value)
    if type(value) == "string" then return value end
    if type(value) == "table" then return value[config.lang] or value.en or select(2, next(value)) end
    return nil
end

---@type { name: string, label: string }[]|nil
local itemList = nil

---@return { name: string, label: string }[]
local function items()
    if itemList then return itemList end
    local list = {}
    -- the raw list keeps per-language labels ({en = ..., tr = ...} in tgiann-inventory); the panel searches plain text
    for itemName, def in pairs(core().Items() or {}) do
        list[#list + 1] = { name = itemName, label = type(def) == "table" and langText(def.label) or itemName, image = type(def) == "table" and (def.image or (def.client and def.client.image)) or nil }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    itemList = list
    return list
end

AddEventHandler("onResourceStart", function(resource)
    if resource:find("inventory") then itemList = nil end
end)

---The item picker reads the item list again the next time a panel opens (a script changed its items).
function AdminPanel.ResetItemLookup()
    itemList = nil
end

---@return { name: string, label: string }[]
local function jobs()
    return core().GetJobList()
end

---tgiann-lib businesses (ownable rules)
---@return { name: string, label: string, resource: string }[]
local function panels()
    local out = {}
    local ok, list = pcall(function() return exports["tgiann-lib"]:GetAllControlPanels() end)
    if not ok or type(list) ~= "table" then return out end
    for keyName, panel in pairs(list) do
        local shop = type(panel) == "table" and panel.tgiannShopData or nil
        out[#out + 1] = {
            name = keyName,
            label = langText(shop and shop.name) or langText(type(panel) == "table" and panel.label) or keyName,
            resource = type(panel) == "table" and tostring(panel.ownerResource or "") or "",
        }
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

---Accounts of the framework (tgiLib names); cash and bank when the framework does not tell.
---@return { name: string, label: string }[]
local function accounts()
    local ok, list = pcall(function() return core().GetMoneyTypes() end)
    if ok and type(list) == "table" and #list > 0 then return list end
    return { { name = "cash", label = "cash" }, { name = "bank", label = "bank" } }
end

---Item picture presets of tgiann-lib (config.itemImages) and the url it resolves now.
---@return { name: string, url: string, started: boolean }[]
local function imagePresets()
    local ok, list = pcall(function() return core().GetItemImagePresets() end)
    return ok and type(list) == "table" and list or {}
end

---Resources the schema's cards depend on (card ifResource) and whether each is started now.
---@return table<string, boolean>
local function started()
    local out = {}
    for _, tab in ipairs(AdminPanel.schema and AdminPanel.schema.tabs or {}) do
        for _, card in ipairs(tab.cards or {}) do
            -- adminPanel runs inside the consumer resource, which does not load lib/resources.lua
            if card.ifResource then out[card.ifResource] = GetResourceState(card.ifResource) == "started" end
        end
    end
    return out
end

---Everything the panel looks names up in, sent with the admin snapshot.
---@return table
function AdminPanel.Lookups()
    local custom = {}
    -- one failing lookup (a stopped resource it reads, a query error) leaves its own list empty, the panel still opens
    for name, fn in pairs(AdminPanel.hooks.lookup) do
        local ok, value = pcall(fn)
        if ok then
            custom[name] = value
        else
            lib.print.error(("admin lookup %s failed: %s"):format(name, tostring(value)))
        end
    end
    return {
        items = items(), jobs = jobs(), gangs = core().GetGangList(), panels = panels(), accounts = accounts(), imagePresets = imagePresets(), itemImages = core().GetItemImageUrl(), custom = custom,
        -- the script's languages (langText fields) and the server language the panel shows first
        languages = AdminPanel.Languages(), language = type(config) == "table" and config.lang or "en",
        started = started(),
    }
end

---@type { name: string, key: string, value: any }[] changes waiting for the next send
local pendingLookups = {}

---One latent event per open panel for every change of a tick: an import of thousands of items changes thousands of
---entries at once, one reliable event each can overflow the reliable buffer and drop the admin from the server
local function sendLookups()
    local entries = pendingLookups
    pendingLookups = {}
    for src in pairs(AdminPanel.watchers) do
        TriggerLatentClientEvent(AdminPanel.EventName("lookups"), src, 500000, entries)
    end
end

---Changes one entry of a script lookup in every open panel (nil removes it).
---@param name string
---@param key string
---@param value any
function AdminPanel.SetLookup(name, key, value)
    if not next(AdminPanel.watchers) then return end
    if #pendingLookups == 0 then SetTimeout(0, sendLookups) end
    pendingLookups[#pendingLookups + 1] = { name = name, key = key, value = value }
end
