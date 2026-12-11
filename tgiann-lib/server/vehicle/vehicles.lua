-- server: owned vehicles on every framework. ESX: owned_vehicles, QBCore / Qbox: player_vehicles, ai-core: ai-vehicles.
-- Every read answers one shape (tgiLib.OwnedVehicle), props in the shape tgiLib.SetVehicleProperties applies.
-- A plate is looked up with `plate = ?` (indexed) first and with TRIM(plate) only when that finds nothing (old rows
-- saved with spaces), so a lookup never scans the table.
-- Kora (config.kora): `state` is an ENUM('out', 'garaged', 'impounded') and deleted vehicles stay in the table with
-- deleted_at set (their plate stays taken). Its garages read `model` and `garage_id`; the QB `vehicle` and `garage`
-- columns are kept in step for scripts that read those.

---@class tgiLib.OwnedVehicle
---@field plate string
---@field owner string|nil citizenid of the owner (nil for a job's fleet on ai-core)
---@field job string|nil job of a job vehicle
---@field model string|integer spawn name (ESX: the model hash in its props)
---@field props table
---@field state "garage"|"out"|"impound"
---@field garage string|nil

tgiLib.Vehicles = {}

local VEHICLES = "ai-vehicles"
local isAiCore = config.framework == "aicore"
local isEsx = config.framework == "esx"

---@return boolean
local function aiStarted()
    return IsResourceStarted(VEHICLES)
end

---Waits (call from a thread) for an ai-vehicles export that answers through a `done` callback
---@param call fun(done: fun(value: any))
local function wait(call)
    local p = promise.new()
    call(function(value) p:resolve(value) end)
    return Citizen.Await(p)
end

---@param citizenId? string
---@param job? string
local function aiOwnerOf(citizenId, job)
    if job then return { type = "job", id = job } end
    return { type = "character", id = tostring(citizenId) }
end

---@param vehicle table ai-vehicles' vehicle (framework shape)
---@return tgiLib.OwnedVehicle
local function fromAi(vehicle)
    local props = vehicle.props or {}
    props.model = props.model or joaat(vehicle.model)
    props.plate = vehicle.plate
    return {
        plate = vehicle.plate,
        owner = vehicle.owner.type == "character" and vehicle.owner.id or nil,
        job = vehicle.owner.type == "job" and vehicle.owner.id or nil,
        model = vehicle.model,
        props = props,
        state = vehicle.state,
        garage = vehicle.garage,
    }
end

local QB_STATES = { [0] = "out", [1] = "garage", [2] = "impound" }
local KORA_STATES = { out = "out", garaged = "garage", impounded = "impound" }
local TO_KORA_STATE = { out = "out", garage = "garaged", impound = "impounded" }
-- reads leave Kora's deleted vehicles out
local LIVE = config.kora and " AND `deleted_at` IS NULL" or ""

---The `state` value player_vehicles stores for a common state
---@param state? "garage"|"out"|"impound"
---@return integer|string
local function qbStateOf(state)
    if config.kora then return TO_KORA_STATE[state] or "out" end
    return state == "garage" and 1 or state == "impound" and 2 or 0
end

---@param row table a framework vehicle table row
---@return tgiLib.OwnedVehicle
local function fromRow(row)
    if isEsx then
        local props = type(row.vehicle) == "string" and json.decode(row.vehicle) or {}
        return {
            plate = row.plate,
            owner = row.owner,
            job = row.job ~= "" and row.job or nil,
            model = props and props.model,
            props = props or {},
            state = tonumber(row.stored) == 1 and "garage" or "out",
            garage = nil,
        }
    end
    local props = type(row.mods) == "string" and json.decode(row.mods) or {}
    return {
        plate = row.plate,
        owner = row.citizenid,
        job = row.job ~= "" and row.job or nil,
        model = config.kora and row.model or row.vehicle,
        props = props or {},
        state = (config.kora and KORA_STATES[row.state] or QB_STATES[tonumber(row.state) or 0]) or "out",
        garage = config.kora and row.garage_id or row.garage,
    }
end

---@return string tableName, string ownerColumn
local function tableOf()
    if isEsx then return "owned_vehicles", "owner" end
    return "player_vehicles", "citizenid"
end

---One row by plate: the indexed lookup, then the trimmed one for old rows saved with spaces
---@param plate string
---@param withDeleted? boolean also a vehicle Kora deleted (its plate is still taken)
---@return table|nil
local function rowOf(plate, withDeleted)
    local tableName = tableOf()
    local live = withDeleted and "" or LIVE
    plate = tgiLib.trim(plate)
    return MySQL.single.await(("SELECT * FROM `%s` WHERE `plate` = ?%s LIMIT 1"):format(tableName, live), { plate })
        or MySQL.single.await(("SELECT * FROM `%s` WHERE TRIM(`plate`) = ?%s LIMIT 1"):format(tableName, live), { plate })
end

---Updates one vehicle by plate (indexed first, trimmed after); the number of rows changed
---@param set string `col = ?, col = ?`
---@param values any[]
---@param plate string
---@param extraWhere? string
---@param extraValues? any[]
---@return integer
local function updateRow(set, values, plate, extraWhere, extraValues)
    local tableName = tableOf()
    plate = tgiLib.trim(plate)
    local args = {}
    for i = 1, #values do args[#args + 1] = values[i] end
    args[#args + 1] = plate
    if extraValues then
        for i = 1, #extraValues do args[#args + 1] = extraValues[i] end
    end
    -- a vehicle Kora deleted is not changed any more
    local where = (extraWhere and (" AND " .. extraWhere) or "") .. LIVE
    local affected = MySQL.update.await(("UPDATE `%s` SET %s WHERE `plate` = ?%s"):format(tableName, set, where), args) or 0
    if affected > 0 then return affected end
    return MySQL.update.await(("UPDATE `%s` SET %s WHERE TRIM(`plate`) = ?%s"):format(tableName, set, where), args) or 0
end

---A vehicle by plate, also of an owner who is not online; nil when none. Waits.
---@param plate string
---@return tgiLib.OwnedVehicle|nil
function tgiLib.Vehicles.find(plate)
    if isAiCore then
        if not aiStarted() then return nil end
        local vehicle = wait(function(done) exports[VEHICLES]:FindVehicle(tgiLib.trim(plate), done, "framework") end)
        return vehicle and fromAi(vehicle) or nil
    end
    local row = rowOf(plate)
    return row and fromRow(row) or nil
end

---Vehicles by plate in one query (the plates not found are left out). Waits.
---@param plates string[]
---@return tgiLib.OwnedVehicle[]
function tgiLib.Vehicles.findMany(plates)
    local out = {}
    if #plates == 0 then return out end
    if isAiCore then
        for i = 1, #plates do
            local vehicle = tgiLib.Vehicles.find(plates[i])
            if vehicle then out[#out + 1] = vehicle end
        end
        return out
    end
    local tableName = tableOf()
    local trimmed, wanted = {}, {}
    for i = 1, #plates do
        trimmed[i] = tgiLib.trim(plates[i])
        wanted[trimmed[i]] = true
    end
    for _, row in ipairs(MySQL.query.await(("SELECT * FROM `%s` WHERE `plate` IN (?)%s"):format(tableName, LIVE), { trimmed }) or {}) do
        out[#out + 1] = fromRow(row)
        wanted[tgiLib.trim(row.plate)] = nil
    end
    -- old rows saved with spaces, only for the plates still missing
    local missing = {}
    for plate in pairs(wanted) do missing[#missing + 1] = plate end
    if #missing > 0 then
        for _, row in ipairs(MySQL.query.await(("SELECT * FROM `%s` WHERE TRIM(`plate`) IN (?)%s"):format(tableName, LIVE), { missing }) or {}) do
            out[#out + 1] = fromRow(row)
        end
    end
    return out
end

---Whether a plate belongs to an owned vehicle (ai-core: its generated `AI` plates are always taken). Waits.
---@param plate string
---@return boolean
function tgiLib.Vehicles.exists(plate)
    if isAiCore then
        if tgiLib.trim(plate):upper():find("^AI") then return true end
        return tgiLib.Vehicles.find(plate) ~= nil
    end
    return rowOf(plate, true) ~= nil
end

---The citizenid of a vehicle's owner (nil for none or a job's fleet on ai-core). Waits.
---@param plate string
---@return string|nil
function tgiLib.Vehicles.ownerCid(plate)
    local vehicle = tgiLib.Vehicles.find(plate)
    return vehicle and vehicle.owner or nil
end

---A citizen's vehicles. `job`: the vehicles of that job the citizen uses (ESX / QB: the citizen's rows with that job,
---ai-core: the job's fleet); `personalOnly`: only the rows without a job. Waits.
---@param citizenId string
---@param job? string
---@param personalOnly? boolean
---@return tgiLib.OwnedVehicle[]
function tgiLib.Vehicles.of(citizenId, job, personalOnly)
    local out = {}
    if isAiCore then
        if not aiStarted() then return out end
        local list = wait(function(done) exports[VEHICLES]:GetVehiclesOf(aiOwnerOf(citizenId, job), done, "framework") end) or {}
        for i = 1, #list do out[i] = fromAi(list[i]) end
        return out
    end
    local tableName, ownerColumn = tableOf()
    local query = ("SELECT * FROM `%s` WHERE `%s` = ?%s"):format(tableName, ownerColumn, LIVE)
    local args = { citizenId }
    if job then
        query = query .. " AND `job` = ?"
        args[2] = job
    elseif personalOnly then
        query = query .. " AND (`job` IS NULL OR `job` = '')"
    end
    local rows = MySQL.query.await(query, args) or {}
    for i = 1, #rows do out[i] = fromRow(rows[i]) end
    return out
end

---How many vehicles a citizen owns. Waits.
---@param citizenId string
---@return integer
function tgiLib.Vehicles.count(citizenId)
    if isAiCore then return #tgiLib.Vehicles.of(citizenId) end
    local tableName, ownerColumn = tableOf()
    return tonumber(MySQL.scalar.await(("SELECT COUNT(*) FROM `%s` WHERE `%s` = ?%s"):format(tableName, ownerColumn, LIVE), { citizenId })) or 0
end

---Gives a citizen (or with `options.job` a job vehicle) an owned vehicle. The plate is `options.plate`, else the props'
---plate (ai-core: else its own generated one). Nil when refused (plate taken).
---@param citizenId string
---@param model string spawn name
---@param props? table
---@param options? { plate?: string, job?: string, garage?: string, state?: "garage"|"out"|"impound", type?: string }
---@return { plate: string }|nil
function tgiLib.Vehicles.create(citizenId, model, props, options)
    options = options or {}
    props = props or {}
    local plate = options.plate or props.plate
    if isAiCore then
        if not aiStarted() then return nil end
        local created = exports[VEHICLES]:CreateVehicle(aiOwnerOf(citizenId, options.job), model, options.garage, props)
        if not created then return nil end
        if plate and tgiLib.trim(plate) ~= created.plate then
            if not tgiLib.Vehicles.setPlate(created.plate, plate) then return { plate = created.plate } end
            created.plate = tgiLib.trim(plate)
        end
        if options.state then tgiLib.Vehicles.setState(created.plate, options.state, options.garage) end
        return { plate = created.plate }
    end
    if not plate or tgiLib.Vehicles.exists(plate) then return nil end
    plate = tgiLib.trim(plate)
    props.plate = plate
    props.model = props.model or joaat(model)
    if isEsx then
        MySQL.insert.await("INSERT INTO `owned_vehicles` (`owner`, `plate`, `vehicle`, `type`, `job`, `stored`) VALUES (?, ?, ?, ?, ?, ?)", {
            citizenId, plate, json.encode(props), options.type or "car", options.job, options.state == "garage" and 1 or 0,
        })
        return { plate = plate }
    end
    local xPlayer = tgiLib.getPlayerById(citizenId)
    local license = xPlayer and xPlayer.PlayerData.license or MySQL.scalar.await("SELECT `license` FROM `players` WHERE `citizenid` = ? LIMIT 1", { citizenId })
    local state = qbStateOf(options.state)
    if config.kora then
        MySQL.insert.await("INSERT INTO `player_vehicles` (`license`, `citizenid`, `model`, `vehicle`, `hash`, `mods`, `plate`, `garage_id`, `garage`, `state`, `job`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", {
            license, citizenId, model, model, joaat(model), json.encode(props), plate, options.garage, options.garage, state, options.job,
        })
    elseif options.job then
        MySQL.insert.await("INSERT INTO `player_vehicles` (`license`, `citizenid`, `vehicle`, `hash`, `mods`, `plate`, `garage`, `state`, `job`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)", {
            license, citizenId, model, joaat(model), json.encode(props), plate, options.garage, state, options.job,
        })
    else
        MySQL.insert.await("INSERT INTO `player_vehicles` (`license`, `citizenid`, `vehicle`, `hash`, `mods`, `plate`, `garage`, `state`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)", {
            license, citizenId, model, joaat(model), json.encode(props), plate, options.garage, state,
        })
    end
    return { plate = plate }
end

---Saves the full look and condition of a vehicle (framework shaped props, `fuelLevel` included)
---@param plate string
---@param props table
---@return boolean
function tgiLib.Vehicles.save(plate, props)
    if isAiCore then
        if not aiStarted() then return false end
        local vehicle = exports[VEHICLES]:GetVehicle(tgiLib.trim(plate)) or tgiLib.Vehicles.findAi(plate)
        if not vehicle then return false end
        exports[VEHICLES]:SaveTuning(vehicle.id, props)
        if props.fuelLevel or props.engineHealth or props.bodyHealth then
            exports[VEHICLES]:SaveVehicle(vehicle.id, { fuel = props.fuelLevel, engine = props.engineHealth, body = props.bodyHealth })
        end
        return true
    end
    return updateRow(isEsx and "`vehicle` = ?" or "`mods` = ?", { json.encode(props) }, plate) > 0
end

---Moves a vehicle to another citizen; false when `fromCid` no longer owns it
---@param plate string
---@param fromCid string
---@param toCid string
---@return boolean
function tgiLib.Vehicles.setOwner(plate, fromCid, toCid)
    if isAiCore then
        if not aiStarted() then return false end
        local vehicle = exports[VEHICLES]:GetVehicle(tgiLib.trim(plate)) or tgiLib.Vehicles.findAi(plate)
        if not vehicle or vehicle.owner.type ~= "character" or vehicle.owner.id ~= tostring(fromCid) then return false end
        exports[VEHICLES]:SetOwner(vehicle.id, { type = "character", id = tostring(toCid) })
        return true
    end
    if isEsx then return updateRow("`owner` = ?", { toCid }, plate, "`owner` = ?", { fromCid }) == 1 end
    return updateRow("`citizenid` = ?, `license` = (SELECT `license` FROM `players` WHERE `citizenid` = ?)", { toCid, toCid }, plate, "`citizenid` = ?", { fromCid }) == 1
end

---Another plate for an owned vehicle (ai-core: its entity too); false when the new plate is taken. Waits.
---@param plate string
---@param newPlate string
---@return boolean
function tgiLib.Vehicles.setPlate(plate, newPlate)
    if isAiCore then
        if not aiStarted() then return false end
        local vehicle = exports[VEHICLES]:GetVehicle(tgiLib.trim(plate)) or tgiLib.Vehicles.findAi(plate)
        if not vehicle then return false end
        return wait(function(done) exports[VEHICLES]:SetPlate(vehicle.id, newPlate, done) end) == true
    end
    if tgiLib.Vehicles.exists(newPlate) then return false end
    return updateRow("`plate` = ?", { tgiLib.trim(newPlate) }, plate) > 0
end

---Parks a vehicle in a garage (`garage` = its name or id), or marks it out in the world or impounded
---@param plate string
---@param state "garage"|"out"|"impound"
---@param garage? string
---@return boolean
function tgiLib.Vehicles.setState(plate, state, garage)
    if isAiCore then
        if not aiStarted() then return false end
        local vehicle = exports[VEHICLES]:GetVehicle(tgiLib.trim(plate)) or tgiLib.Vehicles.findAi(plate)
        if not vehicle then return false end
        exports[VEHICLES]:StoreVehicle(vehicle.id, garage, state)
        return true
    end
    if isEsx then return updateRow("`stored` = ?", { state == "garage" and 1 or 0 }, plate) > 0 end
    local qbState = qbStateOf(state)
    if garage and config.kora then return updateRow("`state` = ?, `garage_id` = ?, `garage` = ?", { qbState, garage, garage }, plate) > 0 end
    if garage then return updateRow("`state` = ?, `garage` = ?", { qbState, garage }, plate) > 0 end
    return updateRow("`state` = ?", { qbState }, plate) > 0
end

---Removes an owned vehicle for good
---@param plate string
---@return boolean
function tgiLib.Vehicles.remove(plate)
    if isAiCore then
        if not aiStarted() then return false end
        local vehicle = exports[VEHICLES]:GetVehicle(tgiLib.trim(plate)) or tgiLib.Vehicles.findAi(plate)
        if not vehicle then return false end
        exports[VEHICLES]:DeleteVehicle(vehicle.id)
        return true
    end
    -- Kora deletes softly (the plate stays taken, its own deletes do the same)
    if config.kora then return updateRow("`deleted_at` = NOW()", {}, plate) > 0 end
    local tableName = tableOf()
    plate = tgiLib.trim(plate)
    local affected = MySQL.update.await(("DELETE FROM `%s` WHERE `plate` = ?"):format(tableName), { plate }) or 0
    if affected == 0 then affected = MySQL.update.await(("DELETE FROM `%s` WHERE TRIM(`plate`) = ?"):format(tableName), { plate }) or 0 end
    return affected > 0
end

---ai-core: ai-vehicles' own vehicle (with its id) by plate, also of an owner who is not online. Waits.
---@param plate string
---@return table|nil
function tgiLib.Vehicles.findAi(plate)
    if not isAiCore or not aiStarted() then return nil end
    return wait(function(done) exports[VEHICLES]:FindVehicle(tgiLib.trim(plate), done) end)
end
