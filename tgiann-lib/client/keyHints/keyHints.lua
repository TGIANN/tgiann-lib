-- Key hints at the bottom right of the screen. Any number of resources show their keys at once, each as its own set
-- of rows ("<resource>:<id>"), stacked in the order they first appeared. A held key can open a list above its set:
-- the mouse wheel moves through it here and the owner reads the picked row when the key is let go. A resource's sets
-- and its list go away when it stops. The NUI only gets the set or the list that changed.
--
-- exports["tgiann-lib"]:SetKeyHints("hands", {
--     { keys = { "t_X" }, label = "Let go" },
--     { keys = { "t_K" }, label = "Hand menu", hint = "Hold" },
--     { parts = { { keys = { "b_194", "b_195" }, label = "Move" }, { keys = { "t_E" }, label = "Stand up" } } },
-- })
-- exports["tgiann-lib"]:OpenKeyHintList("hands", { { label = "Wave", group = "Gestures" } }, 1)
-- local index = exports["tgiann-lib"]:CloseKeyHintList("hands") -- the row the wheel stopped on, or nil
--
-- keys are control glyphs as GetControlInstructionalButton returns them ("t_X", "b_115"); tgiLib.GetKeybindGlyph
-- gives the glyph of a key bind as the player bound it.

---@class KeyHintPart
---@field keys? string[] control glyphs
---@field label? string
---@field hint? string muted text after the label

---@class KeyHintRow : KeyHintPart
---@field active? boolean the keys are drawn in the accent color (the key is held, or the row is the current choice)
---@field parts? KeyHintPart[] several key groups in one row (keys + label each)

---@class KeyHintItem
---@field label string
---@field group? string a heading is drawn where the group changes
---@field chosen? boolean a check in front (the current choice)
---@field italic? boolean

---@param id any
---@return string
local function keyOf(id)
    return ("%s:%s"):format(GetInvokingResource() or cache.resource, tostring(id))
end

AddEventHandler("onClientResourceStop", function(resource)
    KeyHints:dropResource(resource)
end)

---Shows the rows of a set (nil or an empty list hides it)
---@param id string
---@param rows KeyHintRow[]|false|nil
Export("SetKeyHints", function(id, rows)
    KeyHints:setRows(keyOf(id), rows)
end)

---Opens a list above the set; the mouse wheel moves through it until CloseKeyHintList. One list at a time: a new one
---closes the one before.
---@param id string
---@param items KeyHintItem[]
---@param index? integer the row selected first, default 1
Export("OpenKeyHintList", function(id, items, index)
    KeyHints:openList(keyOf(id), items, index)
end)

---Closes the list of the set
---@param id string
---@return integer|nil index the selected row, nil when no list of this set was open
Export("CloseKeyHintList", function(id)
    return KeyHints:closeList(keyOf(id))
end)
