-- Warns in the console while a tgiann script loads a file of a resource it does not need ("@WaveShield/..." and the like,
-- written into its fxmanifest.lua by an anti-cheat)

local WARN_INTERVAL = 3000
local MAX_LISTED = 10
local MANIFEST_KEYS = { "shared_script", "client_script", "server_script" }

-- What our own manifests load next to tgiann-*; the last three only in older versions, which still need them
---@type table<string, boolean>
local allowed = {
    ox_lib = true,
    oxmysql = true,
    ["qb-apartments"] = true,
    ["mysql-async"] = true,
    async = true,
    PolyZone = true,
}
for _, name in ipairs(configCore.allowedInjectedScripts or {}) do allowed[name] = true end

---@type table<string, string[]> tgiann script -> the foreign files its manifest loads
local injected = {}
local warning = false

---Foreign files in the manifest of a tgiann script (named tgiann-*, or loading tgiann-lib), nil when there is none
---@param resource string
---@return string[]?
local function foreignFiles(resource)
    local isOurs = resource:find("^tgiann%-") ~= nil
    ---@type string[]
    local files = {}
    for _, key in ipairs(MANIFEST_KEYS) do
        for i = 0, GetNumResourceMetadata(resource, key) - 1 do
            local path = GetResourceMetadata(resource, key, i)
            local owner = path and path:match("^@([^/]+)/")
            if owner == "tgiann-lib" or owner == "tgiann-core" then isOurs = true end
            if owner and not allowed[owner] and not owner:find("^tgiann%-") then files[#files + 1] = path end
        end
    end
    return isOurs and #files > 0 and files or nil
end

local function printWarning()
    local lines = {}
    for resource, files in pairs(injected) do
        lines[#lines + 1] = ("^3%s^0: %s"):format(resource, table.concat(files, ", "))
    end
    table.sort(lines)
    local more = #lines - MAX_LISTED
    if more > 0 then lines[MAX_LISTED + 1] = ("and %d more scripts"):format(more) end
    print(("^1WARNING: another resource (an anti-cheat?) added its own file to these scripts. This causes errors, above all in escrowed scripts:^0\n%s\n^2Fix: exclude these scripts in that resource's settings, delete the lines above from their fxmanifest.lua, then restart the server.^0\nIf you added such a line yourself, put its resource in configCore.allowedInjectedScripts (tgiann-lib/configs/config.lua). configCore.checkInjectedScripts = false turns this warning off."):format(table.concat(lines, "\n", 1, math.min(#lines, MAX_LISTED + 1))))
end

---@param resource string
local function check(resource)
    injected[resource] = foreignFiles(resource)
    if warning or not injected[resource] then return end
    warning = true
    CreateThread(function()
        Wait(WARN_INTERVAL)
        while next(injected) do
            printWarning()
            Wait(WARN_INTERVAL)
        end
        warning = false
    end)
end

-- A customer's older config file has no such setting: the check is on
if configCore.checkInjectedScripts ~= false then
    for i = 0, GetNumResources() - 1 do
        local resource = GetResourceByFindIndex(i)
        if resource and GetResourceState(resource):find("^start") then check(resource) end
    end
    AddEventHandler("onResourceStart", check)
    AddEventHandler("onResourceStop", function(resource) injected[resource] = nil end)
end
