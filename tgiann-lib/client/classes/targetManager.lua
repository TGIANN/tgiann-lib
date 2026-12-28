-- The target registry of client/target/target.lua (the tgiLib / export API is there)

---@class TargetOption
---@field label string
---@field name? string identifier used when removing the option
---@field icon? string Font Awesome icon
---@field iconColor? string
---@field distance? number max distance to display the option
---@field bones? string | string[]
---@field offset? vector3
---@field offsetAbsolute? vector3
---@field offsetSize? number
---@field groups? string | string[] | table<string, boolean | number | number[]> job or gang filter, checked by tgiLib.HasJobAndGrade / HasGangAndGrade
---@field job? string | string[] | table<string, boolean | number | number[]> job filter, same formats as AddDrawTextUi jobs
---@field gang? string | string[] | table<string, boolean | number | number[]> gang filter
---@field items? string | string[] | table<string, number>
---@field anyItem? boolean
---@field canInteract? fun(entity?: number, distance: number, coords?: vector3, name?: string, bone?: number): boolean?
---@field menuName? string
---@field openMenu? string
---@field onSelect? fun(data: TargetSelectData)
---@field export? string "resource.exportName"
---@field event? string
---@field serverEvent? string
---@field command? string
---@field [string] any

---@class TargetSelectData
---@field entity number entity handle, network id when triggered by serverEvent
---@field coords vector3
---@field distance number
---@field zone? number | string

---@class TargetZoneParameters
---@field name? string generated when missing, returned by the add function
---@field debug? boolean
---@field drawSprite? boolean
---@field options TargetOption[]

---@class TargetSphereZoneParameters : TargetZoneParameters
---@field coords vector3 | vector4
---@field radius? number default 2.0

---@class TargetBoxZoneParameters : TargetZoneParameters
---@field coords vector3 | vector4
---@field size? vector3 default vec3(2, 2, 2)
---@field rotation? number heading in degrees

---@class TargetPolyZoneParameters : TargetZoneParameters
---@field points vector3[]
---@field thickness? number default 4.0

---@alias TargetGlobalKind "option" | "object" | "ped" | "player" | "vehicle"

local DEFAULT_DISTANCE = 2.5
local GLOBAL_KINDS = { "object", "ped", "player", "vehicle" }
local ENTITY_BUCKETS = { "models", "entities", "localEntities" }

local oxExports = {
    object = { add = "addGlobalObject", remove = "removeGlobalObject" },
    ped = { add = "addGlobalPed", remove = "removeGlobalPed" },
    player = { add = "addGlobalPlayer", remove = "removeGlobalPlayer" },
    vehicle = { add = "addGlobalVehicle", remove = "removeGlobalVehicle" },
    option = { add = "addGlobalOption", remove = "removeGlobalOption" },
}

local qbExports = {
    object = { add = "AddGlobalObject", remove = "RemoveGlobalObject" },
    ped = { add = "AddGlobalPed", remove = "RemoveGlobalPed" },
    player = { add = "AddGlobalPlayer", remove = "RemoveGlobalPlayer" },
    vehicle = { add = "AddGlobalVehicle", remove = "RemoveGlobalVehicle" },
}

---@class TargetRegistryEntry
---@field target any models / entities / net ids / global options the entry was added with
---@field labels table<string, string> option name -> label, needed to remove by name on qb-target
---@field batches TargetOption[][] every option list added, sent again when the target script (re)starts

---@class TargetRegistryZone
---@field kind "sphere" | "box" | "poly"
---@field parameters table

---@class TargetRegistry
---@field zones table<string, TargetRegistryZone>
---@field models table<string, TargetRegistryEntry>
---@field entities table<string, TargetRegistryEntry>
---@field localEntities table<string, TargetRegistryEntry>
---@field globals table<TargetGlobalKind, TargetRegistryEntry>

local OX_TARGET = configCore.frameworkConfig.oxTarget
local QB_TARGET = configCore.frameworkConfig.qbTarget

---@param resource string
---@param name string
---@return function?
local function readExport(resource, name)
    local fn = nil
    TriggerEvent(("__cfx_export_%s_%s"):format(resource, name), function(found) fn = found end)
    return fn
end

---@return "ox" | "qb" | false
local function readProvider()
    if readExport(OX_TARGET, "addSphereZone") then return "ox" end
    if readExport(QB_TARGET, "AddCircleZone") then return "qb" end
    return false
end

---@param value any
---@return string
local function keyOf(value)
    if type(value) ~= "table" then return tostring(value) end
    local parts = {}
    for i = 1, #value do parts[i] = tostring(value[i]) end
    return table.concat(parts, "_")
end

---@param value string | string[] | number | number[] | nil
---@return any[]
local function toList(value)
    if value == nil then return {} end
    if type(value) ~= "table" then return { value } end
    return value
end

-- Access is checked by core, not by the target script: one format set and one player data source for target and text ui
---@param option TargetOption
local function wrapAccess(option)
    local groups, job, gang = option.groups, option.job, option.gang
    option.groups, option.job, option.gang = nil, nil, nil
    if not groups and not job and not gang then return end
    local canInteract = option.canInteract
    ---The option's own canInteract, after the job / gang check
    ---@return boolean
    option.canInteract = function(...)
        if job and not tgiLib.HasJobAndGrade(job) then return false end
        if gang and not tgiLib.HasGangAndGrade(gang) then return false end
        if groups and not (tgiLib.HasJobAndGrade(groups) or tgiLib.HasGangAndGrade(groups)) then return false end
        if canInteract then return canInteract(...) end
        return true
    end
end

---@param options TargetOption[]
---@param defaultDistance number
---@return TargetOption[]
local function normalizeOptions(options, defaultDistance)
    assert(type(options) == "table", "target options must be a table")
    for i = 1, #options do
        local option = options[i]
        assert(type(option.label) == "string", ("target option %d: label must be a string"):format(i))
        option.name = option.name or option.label
        option.distance = option.distance or defaultDistance
        wrapAccess(option)
    end
    return options
end

---@param options TargetOption[]
---@return table<string, string>
local function labelsOf(options)
    local labels = {}
    for i = 1, #options do labels[options[i].name] = options[i].label end
    return labels
end

---@param option TargetOption
---@param entity number?
---@param zone string?
---@return TargetSelectData
local function selectData(option, entity, zone)
    local playerCoords = GetEntityCoords(cache.ped)
    local hasEntity = entity and entity ~= 0 and DoesEntityExist(entity)
    local coords = hasEntity and GetEntityCoords(entity) or playerCoords
    return {
        entity = (option.serverEvent and hasEntity) and NetworkGetNetworkIdFromEntity(entity) or entity or 0,
        coords = coords,
        distance = #(coords - playerCoords),
        zone = zone,
    }
end

---@param option TargetOption
---@param zone string?
---@return fun(entity: number)?
local function qbAction(option, zone)
    if option.onSelect then
        return function(entity) option.onSelect(selectData(option, entity, zone)) end
    end
    if option.export then
        local resource, exportName = option.export:match("^([^.]+)%.(.+)$")
        assert(resource and exportName, ("target option %s: export must be 'resource.exportName'"):format(option.name))
        return function(entity) exports[resource][exportName](nil, selectData(option, entity, zone)) end
    end
    return nil
end

---@param items string | string[] | table<string, number> | nil
---@return string?
local function qbItem(items)
    if type(items) ~= "table" then return items end
    if items[1] then return items[1] end
    return next(items)
end

---@param options TargetOption[]
---@param zone string?
---@return table qbOptions, number distance
local function toQbOptions(options, zone)
    local qbOptions = {}
    local distance = 0
    for i = 1, #options do
        local option = options[i]
        local optionType = option.event and "client" or option.serverEvent and "server" or option.command and "command" or nil
        qbOptions[i] = {
            type = optionType,
            event = option.event or option.serverEvent or option.command,
            icon = option.icon,
            label = option.label,
            item = qbItem(option.items),
            action = qbAction(option, zone),
            canInteract = option.canInteract and function(entity, dist)
                local coords = entity and entity ~= 0 and DoesEntityExist(entity) and GetEntityCoords(entity) or nil
                return option.canInteract(entity, dist, coords, option.name)
            end or nil,
        }
        if option.distance > distance then distance = option.distance end
    end
    return qbOptions, distance > 0 and distance or DEFAULT_DISTANCE
end

---@param entry TargetRegistryEntry
---@param names string[]
---@return string[] labels, boolean allRemoved
local function takeLabels(entry, names)
    local labels = {}
    if #names == 0 then
        for _, label in pairs(entry.labels) do labels[#labels + 1] = label end
        return labels, true
    end
    for i = 1, #names do
        local label = entry.labels[names[i]]
        if label then
            labels[#labels + 1] = label
            entry.labels[names[i]] = nil
        end
    end
    return labels, next(entry.labels) == nil
end

---@param netIds number | number[]
---@return number[]
local function entitiesFromNetIds(netIds)
    local entities = {}
    for i, netId in ipairs(toList(netIds)) do entities[i] = NetworkGetEntityFromNetworkId(netId) end
    return entities
end

-- Removed options leave the stored batches too, so a later resend does not bring them back
---@param entry TargetRegistryEntry
---@param names string[] empty removes everything
local function dropFromBatches(entry, names)
    if #names == 0 then
        entry.batches = {}
        return
    end
    local removed = {}
    for i = 1, #names do removed[names[i]] = true end
    for b = #entry.batches, 1, -1 do
        local batch = entry.batches[b]
        for i = #batch, 1, -1 do
            if removed[batch[i].name] then table.remove(batch, i) end
        end
        if #batch == 0 then table.remove(entry.batches, b) end
    end
end

---@param entry TargetRegistryEntry?
---@param target any
---@param options TargetOption[]
---@return TargetRegistryEntry
local function storeBatch(entry, target, options)
    entry = entry or { target = target, labels = {}, batches = {} }
    -- Same named options replace the old ones in the target script, so they do here too
    local names = {}
    for i = 1, #options do names[i] = options[i].name end
    if names[1] then dropFromBatches(entry, names) end
    for name, label in pairs(labelsOf(options)) do entry.labels[name] = label end
    entry.batches[#entry.batches + 1] = options
    return entry
end

---@param resource string
---@return boolean
local function isTargetScript(resource)
    if resource == OX_TARGET or resource == QB_TARGET then return true end
    for i = 0, GetNumResourceMetadata(resource, "provide") - 1 do
        local name = GetResourceMetadata(resource, "provide", i)
        if name == OX_TARGET or name == QB_TARGET then return true end
    end
    return false
end

---Every target a script added, by resource: removed when that script stops and sent again when the target script
---(re)starts; sent to ox_target or qb-target, whichever runs
---@class TargetManager : OxClass
---@field byResource table<string, TargetRegistry>
---@field zoneCounter integer
---@field provider "ox" | "qb" | false
---@field functions table<string, function> exports of the running target script, by name
TargetManager = Class("TargetManager")

function TargetManager:constructor()
    self.byResource = {}
    self.zoneCounter = 0
    -- A script that provides ox_target (tgiann-target, tgiann-radialmenu-target) reports "started" before its
    -- files ran, so the provider is read from its exports. Until it is up everything waits in the registry
    -- and is sent when it starts
    self.provider = readProvider()
    self.functions = {}
end

---Calls an export of the running target script. Not through `exports`: that forgets a function only when a resource
---of the name it was asked by stops, so with a script that provides ox_target it keeps calling the stopped copy
---@param name string
---@param ... any
function TargetManager:call(name, ...)
    local fn = self.functions[name]
    if not fn then
        local resource = self:isOx() and OX_TARGET or QB_TARGET
        fn = readExport(resource, name)
        if not fn then error(("No such export %s in resource %s"):format(name, resource), 2) end
        self.functions[name] = fn
    end
    fn(...)
end

---@return boolean
function TargetManager:isOx() return self.provider == "ox" end

---@return boolean
function TargetManager:isQb() return self.provider == "qb" end

---Whether ox_target or qb-target runs
---@return boolean
function TargetManager:hasTarget() return self.provider ~= false end

---@param resource string
---@return TargetRegistry
function TargetManager:of(resource)
    local data = self.byResource[resource]
    if not data then
        data = { zones = {}, models = {}, entities = {}, localEntities = {}, globals = {} }
        self.byResource[resource] = data
    end
    return data
end

-- Zones -------------------------------------------------------------------------------------------------

---@param parameters TargetZoneParameters
---@param prefix string
---@param resource string the calling script, part of a generated name
---@return string
function TargetManager:zoneName(parameters, prefix, resource)
    assert(type(parameters) == "table" and type(parameters.options) == "table", "zone parameters must contain an options table")
    if not parameters.name then
        self.zoneCounter += 1
        parameters.name = ("%s_%s_%d"):format(prefix, resource, self.zoneCounter)
    end
    assert(type(parameters.name) == "string", "zone name must be a string")
    return parameters.name
end

---@param kind "sphere" | "box" | "poly"
---@param name string
---@param parameters table
function TargetManager:sendZone(kind, name, parameters)
    if self:isOx() then
        if kind == "sphere" then
            self:call("addSphereZone", parameters)
        elseif kind == "box" then
            self:call("addBoxZone", parameters)
        else
            self:call("addPolyZone", parameters)
        end
        return
    end
    if not self:isQb() then return end

    local options, distance = toQbOptions(parameters.options, name)
    if kind == "sphere" then
        self:call("AddCircleZone", name, parameters.coords, parameters.radius, {
            name = name,
            debugPoly = parameters.debug,
            useZ = true,
        }, { options = options, distance = distance })
    elseif kind == "box" then
        self:call("AddBoxZone", name, parameters.coords, parameters.size.y, parameters.size.x, {
            name = name,
            heading = parameters.rotation,
            debugPoly = parameters.debug,
            minZ = parameters.coords.z - parameters.size.z / 2,
            maxZ = parameters.coords.z + parameters.size.z / 2,
        }, { options = options, distance = distance })
    else
        local points = {}
        local minZ, maxZ = math.huge, -math.huge
        for i = 1, #parameters.points do
            local point = parameters.points[i]
            points[i] = vector2(point.x, point.y)
            if point.z < minZ then minZ = point.z end
            if point.z > maxZ then maxZ = point.z end
        end
        self:call("AddPolyZone", name, points, {
            name = name,
            debugPoly = parameters.debug,
            minZ = minZ - parameters.thickness / 2,
            maxZ = maxZ + parameters.thickness / 2,
        }, { options = options, distance = distance })
    end
end

---@param resource string
---@param kind "sphere" | "box" | "poly"
---@param name string
---@param parameters table
function TargetManager:addZone(resource, kind, name, parameters)
    self:of(resource).zones[name] = { kind = kind, parameters = parameters }
    self:sendZone(kind, name, parameters)
end

---@param resource string
---@param name string
function TargetManager:removeZone(resource, name)
    local data = self.byResource[resource]
    if not data or not data.zones[name] then return end
    data.zones[name] = nil
    if self:isOx() then
        self:call("removeZone", name, true)
    elseif self:isQb() then
        self:call("RemoveZone", name)
    end
end

---@param resource string
---@param name string
---@return boolean
function TargetManager:zoneExists(resource, name)
    local data = self.byResource[resource]
    return data ~= nil and data.zones[name] ~= nil
end

---@param resource string
---@param parameters TargetSphereZoneParameters
---@return string name
function TargetManager:addSphereZone(resource, parameters)
    local name = self:zoneName(parameters, "sphere", resource)
    parameters.coords = vector3(parameters.coords.x, parameters.coords.y, parameters.coords.z)
    parameters.radius = parameters.radius or 2.0
    parameters.options = normalizeOptions(parameters.options, parameters.radius)
    self:removeZone(resource, name)
    self:addZone(resource, "sphere", name, parameters)
    return name
end

---@param resource string
---@param parameters TargetBoxZoneParameters
---@return string name
function TargetManager:addBoxZone(resource, parameters)
    local name = self:zoneName(parameters, "box", resource)
    parameters.coords = vector3(parameters.coords.x, parameters.coords.y, parameters.coords.z)
    parameters.size = parameters.size or vector3(2.0, 2.0, 2.0)
    parameters.rotation = parameters.rotation or 0.0
    parameters.options = normalizeOptions(parameters.options, math.max(parameters.size.x, parameters.size.y))
    self:removeZone(resource, name)
    self:addZone(resource, "box", name, parameters)
    return name
end

---@param resource string
---@param parameters TargetPolyZoneParameters
---@return string name
function TargetManager:addPolyZone(resource, parameters)
    local name = self:zoneName(parameters, "poly", resource)
    assert(type(parameters.points) == "table" and #parameters.points >= 3, "poly zone needs at least 3 points")
    parameters.thickness = parameters.thickness or 4.0
    parameters.options = normalizeOptions(parameters.options, DEFAULT_DISTANCE)
    self:removeZone(resource, name)
    self:addZone(resource, "poly", name, parameters)
    return name
end

-- Models / entities ------------------------------------------------------------------------------------

---@param bucket "models" | "entities" | "localEntities"
---@param resource string
---@param target any
---@param nameList? string | string[] option names; nil / empty: every option
function TargetManager:removeTarget(bucket, resource, target, nameList)
    local names = toList(nameList)
    local data = self.byResource[resource]
    local key = keyOf(target)
    local entry = data and data[bucket][key]
    if not entry then return end
    local labels, allRemoved = takeLabels(entry, names)
    dropFromBatches(entry, names)
    if allRemoved then data[bucket][key] = nil end
    local optionNames = #names > 0 and names or nil

    if self:isOx() then
        if bucket == "models" then
            self:call("removeModel", target, optionNames)
        elseif bucket == "entities" then
            self:call("removeEntity", target, optionNames)
        else
            self:call("removeLocalEntity", target, optionNames)
        end
    elseif self:isQb() then
        if bucket == "models" then
            self:call("RemoveTargetModel", target, labels)
        else
            self:call("RemoveTargetEntity", bucket == "entities" and entitiesFromNetIds(target) or target, labels)
        end
    end
end

---@param bucket "models" | "entities" | "localEntities"
---@param target any
---@param options TargetOption[]
function TargetManager:sendTarget(bucket, target, options)
    if self:isOx() then
        if bucket == "models" then
            self:call("addModel", target, options)
        elseif bucket == "entities" then
            self:call("addEntity", target, options)
        else
            self:call("addLocalEntity", target, options)
        end
    elseif self:isQb() then
        local qbOptions, distance = toQbOptions(options)
        if bucket == "models" then
            self:call("AddTargetModel", target, { options = qbOptions, distance = distance })
        else
            self:call("AddTargetEntity", bucket == "entities" and entitiesFromNetIds(target) or target, { options = qbOptions, distance = distance })
        end
    end
end

---@param resource string
---@param bucket "models" | "entities" | "localEntities"
---@param target any
---@param options TargetOption[]
function TargetManager:addTarget(resource, bucket, target, options)
    options = normalizeOptions(options, DEFAULT_DISTANCE)
    local data = self:of(resource)
    local key = keyOf(target)
    data[bucket][key] = storeBatch(data[bucket][key], target, options)
    self:sendTarget(bucket, target, options)
end

-- Global options -----------------------------------------------------------------------------------------

---@param kind TargetGlobalKind
---@param resource string
---@param nameList? string | string[] option names; nil / empty: every option
function TargetManager:removeGlobal(kind, resource, nameList)
    local names = toList(nameList)
    local data = self.byResource[resource]
    local entry = data and data.globals[kind]
    if not entry then return end
    local optionNames = names
    if #optionNames == 0 then
        optionNames = {}
        for name in pairs(entry.labels) do optionNames[#optionNames + 1] = name end
    end
    local labels, allRemoved = takeLabels(entry, names)
    dropFromBatches(entry, names)
    if allRemoved then data.globals[kind] = nil end

    if self:isOx() then
        self:call(oxExports[kind].remove, optionNames)
    elseif self:isQb() then
        local kinds = kind == "option" and GLOBAL_KINDS or { kind }
        for i = 1, #kinds do
            self:call(qbExports[kinds[i]].remove, labels)
        end
    end
end

---@param kind TargetGlobalKind
---@param options TargetOption[]
function TargetManager:sendGlobal(kind, options)
    if self:isOx() then
        self:call(oxExports[kind].add, options)
    elseif self:isQb() then
        local qbOptions, distance = toQbOptions(options)
        local kinds = kind == "option" and GLOBAL_KINDS or { kind }
        for i = 1, #kinds do
            self:call(qbExports[kinds[i]].add, { options = qbOptions, distance = distance })
        end
    end
end

---@param resource string
---@param kind TargetGlobalKind
---@param options TargetOption[]
function TargetManager:addGlobal(resource, kind, options)
    options = normalizeOptions(options, DEFAULT_DISTANCE)
    local data = self:of(resource)
    data.globals[kind] = storeBatch(data.globals[kind], kind, options)
    self:sendGlobal(kind, options)
end

-- Misc ----------------------------------------------------------------------------------------------------

---@param state boolean true = targeting disabled
function TargetManager:disable(state)
    if not self:hasTarget() then return end
    if self:isOx() then
        self:call("disableTargeting", state)
    else
        self:call("AllowTargeting", not state)
    end
end

---Removes everything the resource added (it stopped)
---@param resource string
function TargetManager:forget(resource)
    local data = self.byResource[resource]
    if not data then return end
    for name in pairs(data.zones) do self:removeZone(resource, name) end
    for _, entry in pairs(data.models) do self:removeTarget("models", resource, entry.target, {}) end
    for _, entry in pairs(data.entities) do self:removeTarget("entities", resource, entry.target, {}) end
    for _, entry in pairs(data.localEntities) do self:removeTarget("localEntities", resource, entry.target, {}) end
    for kind in pairs(data.globals) do self:removeGlobal(kind, resource, {}) end
    self.byResource[resource] = nil
end

---Sends everything again (the target script started)
function TargetManager:resend()
    for _, data in pairs(self.byResource) do
        for name, zone in pairs(data.zones) do self:sendZone(zone.kind, name, zone.parameters) end
        for _, bucket in ipairs(ENTITY_BUCKETS) do
            for _, entry in pairs(data[bucket]) do
                for i = 1, #entry.batches do self:sendTarget(bucket, entry.target, entry.batches[i]) end
            end
        end
        for kind, entry in pairs(data.globals) do
            for i = 1, #entry.batches do self:sendGlobal(kind, entry.batches[i]) end
        end
    end
end

-- True while the target script is still starting too, options added meanwhile are sent once it is up
---@return boolean
function TargetManager:isAvailable()
    return self:hasTarget() or IsResourceStarted(OX_TARGET) or IsResourceStarted(QB_TARGET)
end

---A resource started: when it is the target script, everything is sent to it. The start event is queued to the next
---tick, so a target script that started before this one was already found in the constructor and has every option
---added since; sending again would double the zones (ox_target keeps zones with the same name side by side)
---@param resource string
function TargetManager:resourceStarted(resource)
    if not isTargetScript(resource) then return end
    local provider = readProvider()
    if provider == self.provider then return end
    self.provider = provider
    self.functions = {}
    if provider then self:resend() end
end

---@param resource string
function TargetManager:resourceStopped(resource)
    if not isTargetScript(resource) then return end
    self.provider = false
    self.functions = {}
end

Targets = TargetManager:new()
