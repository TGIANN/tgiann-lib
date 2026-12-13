-- server: who holds a vehicle's keys and handing keys over, on every framework and key script

local SYSTEMS = { "tgiann-hotwire", "qbx_vehiclekeys", "qb-vehiclekeys", "wasabi_carlock" }

---The key system in use: ai-core's key layer (it reaches whichever key script runs), else the first running of
---tgiann-hotwire, qbx_vehiclekeys, qb-vehiclekeys, wasabi_carlock; `setting` = a script's own choice ("auto" or a
---resource name, "none" = none)
---@param setting? string
---@return string|nil
function tgiLib.VehicleKeySystem(setting)
    if setting == "none" then return nil end
    if config.framework == "aicore" and (not setting or setting == "auto") then return "ai-core" end
    if setting and setting ~= "auto" then return IsResourceStarted(setting) and setting or nil end
    return FirstStartedResource(SYSTEMS)
end

---tgiann-hotwire's keys are car_key items with the plate in their metadata
---@param src integer
---@param plate string
---@return boolean
local function hotwireHasKey(src, plate)
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return false end
    plate = tgiLib.trim(plate):upper()
    for _, item in pairs(tgiLib.getPlayerItems(xPlayer) or {}) do
        if item.name == "car_key" then
            local metadata = item.info or item.metadata or {}
            local keyPlate = metadata.plate
            if type(keyPlate) == "string" and tgiLib.trim(keyPlate):upper() == plate then return true end
        end
    end
    return false
end

---Whether a player holds the keys of a vehicle (qbx_vehiclekeys needs the entity)
---@param src integer
---@param plate string
---@param entity? integer
---@param system? string a script's own key system choice (tgiLib.VehicleKeySystem)
---@return boolean
function tgiLib.HasVehicleKey(src, plate, entity, system)
    system = tgiLib.VehicleKeySystem(system)
    if system == "ai-core" then return AiLib.vehicleKeys.has(src, entity or plate) == true end
    if system == "tgiann-hotwire" then return hotwireHasKey(src, plate) end
    if system == "qbx_vehiclekeys" and entity and HasExport(system, "HasKeys") then
        return exports.qbx_vehiclekeys:HasKeys(src, entity) == true
    end
    if system == "qb-vehiclekeys" and HasExport(system, "HasKeys") then
        return exports["qb-vehiclekeys"]:HasKeys(src, plate) == true
    end
    return false
end

---Gives a player the keys of a vehicle from the server (qbx_vehiclekeys needs the entity); false when no key script
---took it. On the client tgiLib.GiveVehicleKey(vehicle, keyType) gives the local player a key.
---@param src integer
---@param plate string
---@param entity? integer
---@param keyType? "permanent"|"temporary" ai-core: a lasting key or one for now
---@param system? string a script's own key system choice (tgiLib.VehicleKeySystem)
---@return boolean
function tgiLib.GiveVehicleKeyTo(src, plate, entity, keyType, system)
    system = tgiLib.VehicleKeySystem(system)
    if system == "ai-core" then
        AiLib.vehicleKeys.give(src, entity or plate, keyType or "temporary")
        return true
    end
    if system == "tgiann-hotwire" and HasExport(system, "GiveKeyPlate") then
        exports["tgiann-hotwire"]:GiveKeyPlate(src, plate, false)
        return true
    end
    if system == "qbx_vehiclekeys" and entity and HasExport(system, "GiveKeys") then
        exports.qbx_vehiclekeys:GiveKeys(src, entity)
        return true
    end
    if system == "qb-vehiclekeys" and HasExport(system, "GiveKeys") then
        exports["qb-vehiclekeys"]:GiveKeys(src, plate)
        return true
    end
    if system == "wasabi_carlock" and HasExport(system, "GiveKey") then
        exports.wasabi_carlock:GiveKey(src, plate)
        return true
    end
    return false
end
