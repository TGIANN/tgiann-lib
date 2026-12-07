---A value as Lua source text, keys sorted
---@param val any
---@param indent? string
---@return string
tgiLib.SerializeTable = function(val, indent)
    indent = indent or ""
    local nextIndent = indent .. "    "
    if type(val) == "table" then
        local parts = { "{\n" }
        -- collect the keys
        local keys = {}
        for k in pairs(val) do
            keys[#keys + 1] = k
        end
        -- sort them alphabetically
        table.sort(keys, function(a, b)
            return tostring(a) < tostring(b)
        end)
        -- write the table in that order
        for _, k in ipairs(keys) do
            local keyStr = (string.find(k, "-") or string.match(k, "^%d")) and string.format("[%q]", k) or string.format("%s", k)
            parts[#parts + 1] = nextIndent .. keyStr .. " = " .. tgiLib.SerializeTable(val[k], nextIndent) .. ",\n"
        end
        parts[#parts + 1] = indent .. "}"
        return table.concat(parts)
    elseif type(val) == "string" then
        return string.format("%q", val)
    else
        return tostring(val)
    end
end
