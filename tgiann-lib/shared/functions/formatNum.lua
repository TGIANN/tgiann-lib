---"1234567" -> "1.234.567"
---@param amount integer|string
---@return string
local function commaValue(amount)
    local formatted = amount
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1.%2')
        if (k == 0) then
            break
        end
    end
    return formatted
end

---A number with dots between the thousands and a comma before the given decimals: 1234.5 -> "1.234,50" with 2
---@param amount number?
---@param decimal? integer default 0
---@return string|integer
tgiLib.FormatNum = function(amount, decimal)
    if amount == 0 or not amount then
        return 0
    end
    decimal = math.tointeger(decimal or 0) or 0 -- 2.0 from a decoded JSON config too
    -- rounded half up once, as a whole number of the smallest unit: 999.999 with 2 decimals carries into "1.000,00"
    local scale = 10 ^ decimal
    local units = math.floor(math.abs(amount) * scale + 0.5)
    local formatted = commaValue(("%.0f"):format(units // scale))
    if decimal > 0 then formatted = formatted .. "," .. ("%0" .. decimal .. ".0f"):format(units % scale) end
    if amount < 0 and units > 0 then formatted = "-" .. formatted end
    return formatted
end
