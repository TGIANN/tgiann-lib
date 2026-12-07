tgiLib = {}

---tgiann-lib's function table (nil until a bridge filled it)
---@return table?
local function getCore()
    return next(tgiLib) and tgiLib or nil
end
exports("getCore", getCore)
exports("GetCore", getCore)

-- lib settings @tgiann-lib/init.lua needs to pick the same functions as tgiann-lib, read once per script
exports("getImportFlags", function()
    return { tgiannDrawText3D = configCore.tgiannDrawText3D == true }
end)
