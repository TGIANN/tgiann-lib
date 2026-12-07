-- Distance based prop pool: spawns/despawns static props around the player.
-- exports["tgiann-lib"]:CreateDistanceProps(data) -> { id, destroy }
--   data.getEntries: function() -> entry[] — called every tick, so live config edits just work.
--     entry: { key: string (unique), model: string|number, coord: vector3, heading?: number,
--              rotation?: vector3 (overrides heading), onSpawn?: function(object, entry) }
--   data.spawnDistance: default 50.0 | data.interval: poll ms, default 1000
--   handle.destroy() removes everything; pools are also destroyed automatically when the resource that created
--   them stops.

-- Pools are DistancePropPool objects in DistanceProps (client/classes/distancePropRegistry.lua)

-- While a creator/gizmo edits an existing point, the prop on it is hidden in every pool
Export("SetDistancePropHiddenCoord", function(coord)
    DistanceProps:setHiddenCoord(coord)
end)

Export("CreateDistanceProps", function(data)
    local pool = DistanceProps:create(GetInvokingResource() or cache.resource, data)
    -- an object crosses an export as a copy without its methods: hand out a plain handle
    return {
        id = pool.id,
        destroy = function() pool:destroy() end,
    }
end)

AddEventHandler('onResourceStop', function(resourceName)
    DistanceProps:resourceStopped(resourceName, resourceName == cache.resource)
end)
