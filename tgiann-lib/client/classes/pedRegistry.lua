local CHECK_MS = 5000 -- how often the player's distance to every ped is checked

---The peds made with PedCreate by name, and the distance check that spawns and removes them (runs only while there
---are peds). client/world/pedCreate.lua is the export side.
---@class PedRegistry : OxClass
---@field peds table<string, ManagedPed>
---@field interval? number the distance check
PedRegistry = Class("PedRegistry")

function PedRegistry:constructor()
    self.peds = {}
    self.interval = nil
end

---@param name string
---@return ManagedPed?
function PedRegistry:get(name)
    return self.peds[name]
end

---Adds a ped; the same name replaces the earlier one
---@param name string
---@param hash number
---@param x number
---@param y number
---@param z number
---@param h number
---@param options TgiPedOptions
---@return ManagedPed
function PedRegistry:create(name, hash, x, y, z, h, options)
    local old = self.peds[name]
    if old then old:despawn() end
    local managed = ManagedPed:new(self, name, hash, x, y, z, h, options)
    self.peds[name] = managed
    managed:tick(GetEntityCoords(cache.ped))
    if not self.interval then self.interval = SetInterval(function() self:_check() end, CHECK_MS) end
    return managed
end

---Deletes a ped for good
---@param name string
function PedRegistry:delete(name)
    local managed = self.peds[name]
    if not managed then return end
    managed:despawn()
    self.peds[name] = nil
end

---Whether the entity is one of these peds
---@param ped number
---@return boolean
function PedRegistry:owns(ped)
    for _, managed in pairs(self.peds) do
        if managed.ped == ped and ped ~= 0 then return true end
    end
    return false
end

---Removes every entity (the lib stops); the entries stay
function PedRegistry:despawnAll()
    for _, managed in pairs(self.peds) do managed:despawn() end
end

---@private
function PedRegistry:_check()
    if not next(self.peds) then
        ClearInterval(self.interval --[[@as number]])
        self.interval = nil
        return
    end
    local coords = GetEntityCoords(cache.ped)
    for _, managed in pairs(self.peds) do
        managed:tick(coords)
    end
end

ManagedPeds = PedRegistry:new()
