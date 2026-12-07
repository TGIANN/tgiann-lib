-- ai-core servers: ai-lib's Lua helpers (notify, progress, online, inventory...) loaded from the running ai-lib the
-- way its own `@ai-lib/init.lua` include loads them, so ESX / QB servers need no ai-lib in the manifest
---@type table|nil aiLib of ai-lib's init.lua, nil without ai-lib
AiLib = nil

if GetResourceState("ai-lib") == "started" then
    local code = LoadResourceFile("ai-lib", "init.lua")
    local chunk = code and load(code, "@@ai-lib/init.lua", "t", _ENV)
    if chunk then
        chunk()
        AiLib = rawget(_G, "aiLib")
    end
end
