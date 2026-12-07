---Every distance prop pool (exports CreateDistanceProps / SetDistancePropHiddenCoord) and the point a creator or gizmo
---is editing, whose prop is hidden in every pool meanwhile.
---@class DistancePropRegistry : OxClass
---@field pools table<integer, DistancePropPool>
---@field lastId integer
---@field hiddenCoord? vector3
DistancePropRegistry = Class("DistancePropRegistry")

function DistancePropRegistry:constructor()
    self.pools = {}
    self.lastId = 0
end

---@param resource string
---@param data table see client/world/distanceProps.lua
---@return DistancePropPool
function DistancePropRegistry:create(resource, data)
    self.lastId += 1
    local pool = DistancePropPool:new(self, self.lastId, resource, data)
    self.pools[pool.id] = pool
    pool:start()
    return pool
end

---@param id integer
function DistancePropRegistry:remove(id)
    self.pools[id] = nil
end

---@param coord? vector3
function DistancePropRegistry:setHiddenCoord(coord)
    self.hiddenCoord = coord
end

---@param coord vector3
---@return boolean
function DistancePropRegistry:isHidden(coord)
    return self.hiddenCoord ~= nil and #(coord - self.hiddenCoord) < 1.0
end

---Destroys the pools of a stopped script, every pool when it is this resource
---@param resource string
---@param everything boolean
function DistancePropRegistry:resourceStopped(resource, everything)
    for _, pool in pairs(self.pools) do
        if everything or pool.resource == resource then
            pool:destroy()
        end
    end
end

DistanceProps = DistancePropRegistry:new()
