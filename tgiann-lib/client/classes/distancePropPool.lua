---Static props of one CreateDistanceProps call: spawned while the player is within spawnDistance of an entry, deleted when
---they leave it or the entry leaves the list. Pools live in DistanceProps (client/classes/distancePropRegistry.lua).
---@class DistancePropPool : OxClass
---@field id integer
---@field resource string the script that created the pool
---@field interval integer ms between passes
---@field spawnDistance number
---@field getEntries fun(): table[] called every pass, so live config edits just work
---@field objects table<string, number> entry key -> object handle (0 while its model loads)
---@field active boolean
---@field badModels? table<number, true> models reported as not streamed
---@field registry DistancePropRegistry
DistancePropPool = Class("DistancePropPool")

---@param registry DistancePropRegistry
---@param id integer
---@param resource string
---@param data { getEntries: (fun(): table[]), spawnDistance?: number, interval?: integer }
function DistancePropPool:constructor(registry, id, resource, data)
    self.registry = registry
    self.id = id
    self.resource = resource
    self.interval = data.interval or 1000
    self.spawnDistance = data.spawnDistance or 50.0
    self.getEntries = data.getEntries
    self.objects = {}
    self.active = true
end

---Runs the passes until the pool is destroyed
function DistancePropPool:start()
    CreateThread(function()
        while self.active do
            self:_pass()
            Wait(self.interval)
        end
    end)
end

---Deletes every prop of the pool and stops it
function DistancePropPool:destroy()
    if not self.active then return end
    self.active = false
    for key in pairs(self.objects) do
        self:_deleteObject(key)
    end
    self.registry:remove(self.id)
end

---@private
---@param key string
function DistancePropPool:_deleteObject(key)
    local object = self.objects[key]
    if object and object ~= 0 and DoesEntityExist(object) then
        DeleteEntity(object)
    end
    self.objects[key] = nil
end

---@private
function DistancePropPool:_pass()
    local pedCoord = GetEntityCoords(cache.ped)
    local entries = self.getEntries()
    local valid = {}

    for i = 1, #entries do
        local entry = entries[i]
        valid[entry.key] = true
        local isClose = not self.registry:isHidden(entry.coord) and #(pedCoord - entry.coord) < self.spawnDistance

        if isClose and self.objects[entry.key] == nil then
            self.objects[entry.key] = 0 -- Reserve, model loading yields
            local model = type(entry.model) == "string" and joaat(entry.model) or entry.model
            -- a model that is not streamed never loads: without these checks the whole pool stopped here
            if not IsModelInCdimage(model) then
                self.objects[entry.key] = nil
                self.badModels = self.badModels or {}
                if not self.badModels[model] then
                    self.badModels[model] = true
                    lib.print.warn(("distance prop model %s is not streamed, skipped"):format(tostring(entry.model)))
                end
                goto continue
            end
            RequestModel(model)
            local loadUntil = GetGameTimer() + 10000
            while not HasModelLoaded(model) and GetGameTimer() < loadUntil do Wait(10) end
            if not HasModelLoaded(model) then
                self.objects[entry.key] = nil -- tried again on the next pass
                goto continue
            end

            local object = CreateObject(model, entry.coord.x, entry.coord.y, entry.coord.z, false, false, false)
            SetEntityCoordsNoOffset(object, entry.coord.x, entry.coord.y, entry.coord.z, false, false, false)
            if entry.rotation then
                SetEntityRotation(object, entry.rotation.x, entry.rotation.y, entry.rotation.z, 2, true)
            elseif entry.heading then
                SetEntityHeading(object, entry.heading)
            end
            FreezeEntityPosition(object, true)
            SetModelAsNoLongerNeeded(model)

            if not self.active then
                DeleteEntity(object)
                break
            end
            self.objects[entry.key] = object
            if entry.onSpawn then entry.onSpawn(object, entry) end
        elseif not isClose and self.objects[entry.key] then
            self:_deleteObject(entry.key)
        end
        ::continue::
    end

    -- Entries removed from the list (live config edits)
    for key in pairs(self.objects) do
        if not valid[key] then
            self:_deleteObject(key)
        end
    end
end
