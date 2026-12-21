local CURRENCY_SYMBOLS = {
    USD = "$", EUR = "€", GBP = "£", TRY = "₺", JPY = "¥", CNY = "¥", RUB = "₽", INR = "₹", KRW = "₩", BRL = "R$",
    PLN = "zł", CAD = "$", AUD = "$", ILS = "₪", UAH = "₴", CZK = "Kč", HUF = "Ft", SEK = "kr", NOK = "kr", DKK = "kr",
}
-- languages that write the symbol before the amount
local SYMBOL_FIRST = { en = true, tr = true, zh = true, ja = true, ko = true, he = true }
-- languages that write 1,234.50; the others write 1.234,50
local COMMA_THOUSANDS = { en = true, zh = true, ja = true, ko = true, he = true }

---A money amount as config.locale writes it: "$1,234.50", "1.234,50 €". Whole amounts have no decimals, the others as
---many as config.locale.moneyDecimals
---@param amount number|string?
---@return string
tgiLib.FormatMoney = function(amount)
    -- inside a script configCore is the import flags table of init.lua
    local locale = configCore.locale or config.locale
    local language = (locale.moneyLocale or "en"):sub(1, 2):lower()
    local symbol = CURRENCY_SYMBOLS[locale.moneyCurrency] or locale.moneyCurrency or "$"
    local decimals = math.tointeger(locale.moneyDecimals or 2) or 2
    local value = tonumber(amount) or 0
    local comma = COMMA_THOUSANDS[language]

    -- rounded once, as a whole number of the smallest unit
    local scale = 10 ^ decimals
    local units = math.floor(math.abs(value) * scale + 0.5)
    ---@type string
    local text = ("%.0f"):format(units // scale):reverse():gsub("(%d%d%d)", comma and "%1," or "%1."):reverse():gsub("^[,.]", "")
    local fraction = units % scale
    if fraction > 0 then text = text .. (comma and "." or ",") .. ("%0" .. decimals .. ".0f"):format(fraction) end

    local sign = value < 0 and units > 0 and "-" or ""
    if SYMBOL_FIRST[language] then return sign .. symbol .. text end
    return sign .. text .. " " .. symbol
end

---string.format for language texts. A "$" next to a placeholder ("$%s", "%s$", "$%d") marks a money amount: a number
---there is written by FormatMoney, "$" included, so the text follows config.locale. A string there (a coin's ticker) is
---written as it is. "{0}", "{1}" texts are filled too, "${0}" being money the same way.
---@param text string
---@param ... any
---@return string
tgiLib.FormatText = function(text, ...)
    local args = table.pack(...)
    if text:find("$", 1, true) then
        local index = 0
        text = text:gsub("(%$? ?)(%%[%-%+#%d%.]*[%a%%])(%$?)", function(before, spec, after)
            if spec == "%%" then return nil end
            index += 1
            local marked = before:sub(1, 1) == "$" or after == "$"
            if not marked or type(args[index]) ~= "number" then return nil end
            args[index] = tgiLib.FormatMoney(args[index])
            return (before == " " and " " or "") .. "%s"
        end)
    end
    if text:find("{%d+}") then
        text = text:gsub("(%$?){(%d+)}( ?%$?)", function(before, position, after)
            local value = args[tonumber(position) + 1]
            if value == nil then return nil end
            local marked = before == "$" or after:sub(-1) == "$"
            if marked and type(value) == "number" then
                return (tgiLib.FormatMoney(value):gsub("%%", "%%%%")) .. (after == " " and " " or "")
            end
            return before .. (tostring(value):gsub("%%", "%%%%")) .. after
        end)
    end
    return text:format(table.unpack(args, 1, args.n))
end
