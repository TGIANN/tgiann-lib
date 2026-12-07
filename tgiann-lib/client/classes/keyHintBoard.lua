local WHEEL_UP <const>, WHEEL_DOWN <const> = 15, 14
-- the mouse wheel and the weapon wheel scroll
local WHEEL_CONTROLS <const> = { 14, 15, 16, 17, 99, 100 }

---The key hint sets at the bottom right of the screen and the one list the mouse wheel moves through
---(client/keyHints/keyHints.lua). Keys are "<resource>:<id>"; the NUI only gets the set or the list that changed.
---@class KeyHintBoard : OxClass
---@field sets table<string, { order: integer, rows: KeyHintRow[] }>
---@field nextOrder integer
---@field list { key: string, count: integer, index: integer }|nil the open list
---@field wheel? number the interval that reads the wheel while a list is open
KeyHintBoard = Class("KeyHintBoard")

function KeyHintBoard:constructor()
    self.sets = {}
    self.nextOrder = 0
    self.list = nil
    self.wheel = nil
end

---Shows the rows of a set (nil or an empty list hides it)
---@param key string
---@param rows KeyHintRow[]|false|nil
function KeyHintBoard:setRows(key, rows)
    if type(rows) ~= "table" or #rows == 0 then
        if not self.sets[key] then return end
        self.sets[key] = nil
        self:_closeList(key)
        return SendUiMessage("keyHintsSet", { key = key, rows = false })
    end
    local set = self.sets[key]
    if not set then
        self.nextOrder += 1
        set = { order = self.nextOrder, rows = rows }
        self.sets[key] = set
    end
    set.rows = rows
    SendUiMessage("keyHintsSet", { key = key, order = set.order, rows = rows })
end

---Opens a list above the set; the wheel moves through it until closeList. A new list closes the one before.
---@param key string
---@param items KeyHintItem[]
---@param index? integer the row selected first, default 1
function KeyHintBoard:openList(key, items, index)
    if type(items) ~= "table" or #items == 0 then return self:_closeList(key) end
    if self.list and self.list.key ~= key then self:_closeList(self.list.key) end
    index = math.min(math.max(math.tointeger(index) or 1, 1), #items)
    self.list = { key = key, count = #items, index = index }
    SendUiMessage("keyHintsList", { key = key, items = items, index = index })
    if self.wheel then return end
    self.wheel = SetInterval(function() self:_readWheel() end, 0)
end

---Closes the list of the set
---@param key string
---@return integer|nil index the selected row, nil when no list of this set was open
function KeyHintBoard:closeList(key)
    if not self.list or self.list.key ~= key then return nil end
    local index = self.list.index
    self:_closeList(key)
    return index
end

---Every set again (the NUI was loaded after the sets were made)
function KeyHintBoard:resend()
    for key, set in pairs(self.sets) do
        SendUiMessage("keyHintsSet", { key = key, order = set.order, rows = set.rows })
    end
end

---Removes the sets and the list of a stopped resource
---@param resource string
function KeyHintBoard:dropResource(resource)
    local prefix = resource .. ":"
    for key in pairs(self.sets) do
        if key:sub(1, #prefix) == prefix then
            self.sets[key] = nil
            self:_closeList(key)
            SendUiMessage("keyHintsSet", { key = key, rows = false })
        end
    end
    if self.list and self.list.key:sub(1, #prefix) == prefix then self:_closeList(self.list.key) end
end

---@private
function KeyHintBoard:_stopWheel()
    if self.wheel then self.wheel = ClearInterval(self.wheel) end
end

---@private
---@param key string
function KeyHintBoard:_closeList(key)
    if not self.list or self.list.key ~= key then return end
    self.list = nil
    self:_stopWheel()
    SendUiMessage("keyHintsList", { key = key, items = false })
end

---@private
function KeyHintBoard:_readWheel()
    for i = 1, #WHEEL_CONTROLS do DisableControlAction(0, WHEEL_CONTROLS[i], true) end
    -- ox_lib runs the callback once more after an outside ClearInterval: no list, nothing to do
    local current = self.list
    if not current then return self:_stopWheel() end
    local step = IsDisabledControlJustPressed(0, WHEEL_DOWN) and 1 or IsDisabledControlJustPressed(0, WHEEL_UP) and -1 or 0
    -- a NUI that keeps the game input (a phone) is scrolled with the same wheel
    if step == 0 or IsNuiFocused() then return end
    current.index = (current.index - 1 + step) % current.count + 1
    SendUiMessage("keyHintsIndex", { key = current.key, index = current.index })
end

KeyHints = KeyHintBoard:new()
