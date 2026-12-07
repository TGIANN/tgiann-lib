---The text without leading and trailing spaces
---@param value string?
---@return string?
tgiLib.trim = function(value)
    if not value then return nil end
    return (string.gsub(value, '^%s*(.-)%s*$', '%1'))
end
