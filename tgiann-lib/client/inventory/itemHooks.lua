-- Unified inventory item hooks, every inventory backend (client/inventory/*) reports item changes through:
--   AddEventHandler("tgiLib:Client:OnItemAdded", function(itemName, totalCount) end)
--   AddEventHandler("tgiLib:Client:OnItemRemoved", function(itemName, totalCount) end)
-- totalCount = new total amount of the item when the backend reports it, nil when unknown
-- (0 = none left). Events fire on changes only, query the initial state yourself on player load.

tgiLib.itemHooks = {}

---@param itemName string
---@param totalCount number|nil
---@param added boolean
function tgiLib.itemHooks.emit(itemName, totalCount, added)
    TriggerEvent(added and "tgiLib:Client:OnItemAdded" or "tgiLib:Client:OnItemRemoved", itemName, totalCount)
end

---Item name -> total amount map from a player items table (slot keyed or array, amount or count field)
---@param items table|nil
---@return table<string, number>
local function buildCounts(items)
    local counts = {}
    if type(items) ~= "table" then return counts end
    for _, item in pairs(items) do
        if type(item) == "table" and item.name then
            local amount = tonumber(item.amount) or tonumber(item.count) or 0
            if amount > 0 then counts[item.name] = (counts[item.name] or 0) + amount end
        end
    end
    return counts
end

local lastCounts = nil

---Diff a full inventory snapshot against the previous one and emit add/remove events,
---the first call only seeds the state (no event burst on player load)
---@param items table|nil
function tgiLib.itemHooks.diffSnapshot(items)
    local counts = buildCounts(items)
    local prev = lastCounts
    lastCounts = counts
    if not prev then return end
    for name, amount in pairs(counts) do
        local old = prev[name] or 0
        if amount ~= old then
            tgiLib.itemHooks.emit(name, amount, amount > old)
        end
    end
    for name in pairs(prev) do
        if not counts[name] then
            tgiLib.itemHooks.emit(name, 0, false)
        end
    end
end

function tgiLib.itemHooks.resetSnapshot()
    lastCounts = nil
end

OnPlayerLogout(tgiLib.itemHooks.resetSnapshot)
