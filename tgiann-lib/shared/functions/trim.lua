local find, reverse, sub = string.find, string.reverse, string.sub

---The text without leading and trailing spaces. Linear in the length: a pattern such as `^%s*(.-)%s*$`
---backtracks on a long run of spaces inside the text (16 KB of player input held the thread for seconds).
---@param value string|number
---@return string
---@overload fun(value: nil|false): nil
tgiLib.trim = function(value)
    if not value then return nil end
    if type(value) == "number" then value = tostring(value) end
    local first = find(value, "%S")
    if not first then return "" end
    return sub(value, first, #value - find(reverse(value), "%S") + 1)
end
