local DEFAULT_SPAWN_DISTANCE = 300.0

---A ped made with PedCreate (client/world/pedCreate.lua): it spawns while the player is within its spawn distance
---and is removed when the player leaves. Scripts get a TgiPed handle with its name, never this object.
---@class ManagedPed : OxClass
---@field name string
---@field hash number
---@field x number
---@field y number
---@field z number
---@field h number
---@field options TgiPedOptions
---@field spawn boolean
---@field ped number
---@field talking boolean
---@field loading? boolean the model is loading for a spawn, no second spawn may start
---@field registry PedRegistry
ManagedPed = Class("ManagedPed")

---@param registry PedRegistry
---@param name string
---@param hash number
---@param x number
---@param y number
---@param z number
---@param h number
---@param options TgiPedOptions
function ManagedPed:constructor(registry, name, hash, x, y, z, h, options)
    self.registry = registry
    self.name = name
    self.hash = hash
    self.x, self.y, self.z, self.h = x, y, z, h
    self.options = options
    self.spawn = false
    self.ped = 0
    self.talking = false
end

---@return number ped 0 when not spawned
function ManagedPed:entity()
    if self.spawn and self.ped ~= 0 and DoesEntityExist(self.ped) then return self.ped end
    return 0
end

---Plays the idle anim / scenario
function ManagedPed:applyIdle()
    local ped = self:entity()
    if ped == 0 then return end
    local o = self.options
    tgiLib.DeleteScenarioProps(ped)
    ClearPedTasksImmediately(ped)
    SetEntityHeading(ped, self.h)
    FreezeEntityPosition(ped, o.frozen ~= false)
    if o.scenario then
        TaskStartScenarioInPlace(ped, o.scenario, 0, true)
    elseif o.anim and o.anim.dict and o.anim.clip then
        lib.requestAnimDict(o.anim.dict)
        TaskPlayAnim(ped, o.anim.dict, o.anim.clip, 8.0, -8.0, -1, o.anim.flags or 1, 0.0, false, false, false)
    end
end

---Spawns or removes the ped for the player's position
---@param coords vector3
function ManagedPed:tick(coords)
    local distance = #(coords - vector3(self.x, self.y, self.z))
    local range = self.options.spawnDistance or DEFAULT_SPAWN_DISTANCE
    if distance < range then
        if not self.spawn then self:_spawn() end
    elseif self.spawn then
        self:despawn()
    end
end

---Removes the entity; the ped spawns again when the player comes back (unless the registry dropped it)
function ManagedPed:despawn()
    local ped = self:entity()
    if ped ~= 0 then
        if self.options.onDelete then self.options.onDelete(ped, self.name) end
        tgiLib.DeleteScenarioProps(ped)
        DeletePed(ped)
    end
    self.spawn = false
    self.ped = 0
    self.talking = false
end

---@private
function ManagedPed:_spawn()
    if self.loading then return end
    local hash = self.hash
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then
        lib.print.error(("pedcreate '%s': model %s does not exist on this game build"):format(self.name, tostring(hash)))
        self.spawn = true
        self.ped = 0
        return
    end
    self.loading = true
    local loaded = pcall(lib.requestModel, hash)
    self.loading = false
    if not loaded then
        lib.print.error(("pedcreate '%s': model %s did not load"):format(self.name, tostring(hash)))
        return
    end
    -- Replaced (pedcreate again) or deleted while the model loaded: this spawn is stale
    if self.registry:get(self.name) ~= self or self.spawn then
        SetModelAsNoLongerNeeded(hash)
        return
    end
    -- The z is where the ped's feet go: a ground z (admin panel point) is passed as it is, never - 1.0
    local ped = CreatePed(4, hash, self.x, self.y, self.z, self.h, false, true)
    SetModelAsNoLongerNeeded(hash)
    SetEntityAsMissionEntity(ped, true, true)
    SetEntityInvincible(ped, self.options.invincible ~= false)
    SetEntityCanBeDamaged(ped, self.options.invincible == false)
    SetPedCanBeTargetted(ped, false)
    SetPedCanRagdoll(ped, false)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedFleeAttributes(ped, 0, false)
    SetPedKeepTask(ped, true)
    self.ped = ped
    self.spawn = true
    self.talking = false
    self:applyIdle()
    if self.options.onSpawn then self.options.onSpawn(ped, self.name) end
end
