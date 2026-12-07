---Registers an export under both casings of the first letter (Name and name).
---Other scripts use the same function by importing this file in their fxmanifest:
---  shared_scripts { "@tgiann-lib/shared/functions/export.lua", ... }
---The file runs inside the importing resource, so the export lands on that resource
---@param name string
---@param fn function
function Export(name, fn)
    local upperName = name:sub(1, 1):upper() .. name:sub(2)
    local lowerName = name:sub(1, 1):lower() .. name:sub(2)
    exports(upperName, fn)
    if lowerName ~= upperName then exports(lowerName, fn) end
end
