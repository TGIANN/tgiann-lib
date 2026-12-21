-- tgiLib inside a script. Add it to shared_scripts, after @ox_lib/init.lua when the script loads ox_lib:
--     "@tgiann-lib/init.lua",
--
-- Functions that need nothing kept in tgiann-lib (no registry, no framework object, no lib NUI, no MySQL) are
-- loaded from tgiann-lib's own files and run in the script: no export round trip, no argument copy, and an error
-- shows in the script's own stack. Everything else is read from tgiann-lib's getCore() table on first use. When
-- tgiann-lib stops, that table is dropped and read again through `tgiLib.X` on the next call. A function stored in
-- a variable before the restart still dies, and what scripts registered in the lib (targets, hooks, items) is lost
-- with it: restart the scripts with the lib.
--
-- Self-contained on purpose: it runs before the script's own files and must not need lib/resources.lua or ox_lib.

local LIB = "tgiann-lib"
local isServer = IsDuplicityVersion()

local meta = {}

---@return table?
local function fetch()
    local core = exports[LIB]:getCore()
    if core then meta.__index = core end
    return core
end

local function lazy(_, key)
    local core = fetch()
    return core and core[key]
end

-- written as a plain assignment first so editors (cfx-lua-ls) resolve tgiLib's members through the export
tgiLib = exports["tgiann-lib"]:getCore()
meta.__index = tgiLib or lazy
tgiLib = setmetatable({}, meta)

AddEventHandler("onResourceStop", function(name)
    if name == LIB then meta.__index = lazy end
end)

-- files of tgiann-lib that may run in the script; `ox` ones only when the script loaded ox_lib on this side, `flag`
-- ones only when that lib setting is on (otherwise the export's version, e.g. the framework's DrawText3D, is used).
-- spawnVehicle stays out: a vehicle belongs to the resource that created it, and anti cheats allow vehicles by that
-- name (GetEntityScript), so every script vehicle keeps coming from tgiann-lib
local modules = {
    shared = {
        { "shared/functions/formatNum.lua" },
        { "shared/functions/formatMoney.lua" },
        { "shared/functions/hasJobOrGangGrade.lua", ox = true },
        { "shared/functions/serializeTable.lua" },
        { "shared/functions/trim.lua" },
    },
    client = {
        { "client/jobs/hasJobAndGrade.lua", ox = true },
        { "client/jobs/hasGangAndGrade.lua", ox = true },
        { "client/vehicle/deleteVehicle.lua" },
        { "client/world/deleteObject.lua" },
        { "client/world/createBlip.lua" },
        { "client/network/awaitServerAnswer.lua" },
        { "client/player/isTargetDead.lua", ox = true },
        { "client/world/createSyncScene.lua", ox = true },
        { "client/world/scenarioProps.lua", ox = true },
        { "client/interface/keybindLabel.lua" },
        { "client/vehicle/vehicleStats.lua" },
        { "client/interface/drawText3D.lua", flag = "tgiannDrawText3D" },
    },
    server = {
        { "server/integrations/scriptVersionCheck.lua" },
        { "server/world/createObject.lua", ox = true },
        -- tgiLib.getPlayer returns a TgiPlayer (source + cid, methods go to the lib); the raw object: getFrameworkPlayer
        { "lib/player.lua" },
    },
}

local hasOx = type(lib) == "table" and type(lib.print) == "table"

local flags = exports[LIB]:getImportFlags()

-- the files read `configCore.<flag>`; every other global they write lands in the script
local env = setmetatable({ configCore = flags }, { __index = _ENV, __newindex = _ENV })

---@param list table[]
local function loadAll(list)
    for i = 1, #list do
        local spec = list[i]
        local path = spec[1]
        if (hasOx or not spec.ox) and (not spec.flag or flags[spec.flag]) then
            local code = LoadResourceFile(LIB, path)
            local chunk, err = nil, "file not found"
            if code then chunk, err = load(code, ("@@%s/%s"):format(LIB, path), "t", env) end
            if chunk then
                local ok, runErr = pcall(chunk)
                if not ok then err = runErr end
            end
            if err then
                -- the function stays reachable through the export
                print(("^3[tgiann-lib] %s runs through the export: %s^0"):format(path, err))
            end
        end
    end
end

loadAll(modules.shared)
loadAll(isServer and modules.server or modules.client)
