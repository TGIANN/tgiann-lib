-- Routing bucket exports (server only: clients never choose a bucket); the bucket state is RoutingBuckets
-- (server/classes/routingBucketRegistry.lua)

local CHANGE_TIMEOUT = 5000 -- ms to wait for the game to apply a bucket change

---@param bucket number
---@param distance number
local function setBucketDistance(bucket, distance)
    RoutingBuckets:setDistance(bucket, distance)
end

Export("setBucketDistance", setBucketDistance)

---Polls until read() returns bucket; false after CHANGE_TIMEOUT
---@param read fun(): number
---@param bucket integer
---@return boolean
local function waitForBucket(read, bucket)
    local deadline = GetGameTimer() + CHANGE_TIMEOUT
    while read() ~= bucket do
        if GetGameTimer() > deadline then return false end
        Wait(0)
    end
    return true
end

---@param src string | number
---@param bucket integer
---@return boolean
local function changePlayerBucket(src, bucket)
    local stringSrc = tostring(src)

    SetPlayerRoutingBucket(stringSrc, bucket)
    local changed = waitForBucket(function() return GetPlayerRoutingBucket(stringSrc) end, bucket)
    if not changed then
        lib.print.warn(("Failed to set routing bucket %s for player %s"):format(bucket, stringSrc))
        return false
    end

    SetPlayerCullingRadius(stringSrc, RoutingBuckets:cullingDistance(bucket))
    return true
end

---@param entity number
---@param bucket integer
---@return boolean
local function changeEntityBucket(entity, bucket)
    SetEntityRoutingBucket(entity, bucket)
    local changed = waitForBucket(function() return GetEntityRoutingBucket(entity) end, bucket)
    if not changed then lib.print.warn(("Failed to set routing bucket %s for entity %s"):format(bucket, entity)) end
    return changed
end

---Moves a vehicle and everyone in it, then seats them again (a player's ped leaves the vehicle when the player's
---bucket changes)
---@param vehicle number
---@param bucket integer
---@return boolean moved the vehicle and everyone in it
---@return table<string, true> players the sources (as strings) that were in the vehicle
local function changeVehicleBucket(vehicle, bucket)
    local occupants = {}
    for seat = -1, 15 do
        local ped = GetPedInVehicleSeat(vehicle, seat)
        if ped ~= 0 then
            local player = IsPedAPlayer(ped) and NetworkGetEntityOwner(ped) or nil
            occupants[#occupants + 1] = { ped = ped, seat = seat, player = player }
        end
    end

    local players = {}
    if not changeEntityBucket(vehicle, bucket) then return false, players end

    local allMoved = true
    for i = 1, #occupants do
        local occupant = occupants[i]
        local ped = occupant.ped
        local moved
        if occupant.player then
            players[tostring(occupant.player)] = true
            moved = changePlayerBucket(occupant.player, bucket)
            ped = GetPlayerPed(tostring(occupant.player))
        else
            moved = changeEntityBucket(ped, bucket)
        end
        -- one left behind (warned already) is not warped into a vehicle of another bucket
        if moved and ped ~= 0 and DoesEntityExist(ped) then TaskWarpPedIntoVehicle(ped, vehicle, occupant.seat) end
        allMoved = allMoved and moved
    end
    return allMoved, players
end

---@param bucket any
---@return integer?
local function toBucket(bucket)
    return type(bucket) == "number" and math.tointeger(bucket) or nil
end

---Moves a player to a bucket; with a vehicle, the vehicle and everyone in it go too
---@param src number
---@param bucket integer
---@param vehicleNetId? number
---@return boolean
local function setPlayerRoutingBucket(src, bucket, vehicleNetId)
    local target = toBucket(bucket)
    if not target then return false end

    if vehicleNetId then
        local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
        if not DoesEntityExist(vehicle) then return false end

        local moved, players = changeVehicleBucket(vehicle, target)
        if not players[tostring(src)] and GetEntityRoutingBucket(vehicle) == target then
            moved = changePlayerBucket(src, target) and moved
        end
        return moved
    end

    return changePlayerBucket(src, target)
end

Export("setPlayerRoutingBucket", setPlayerRoutingBucket)

---Moves an entity to a bucket; a vehicle takes everyone in it along
---@param bucket integer
---@param entity number
---@return boolean
local function setEntityRoutingBucket(bucket, entity)
    local target = toBucket(bucket)
    if not target or not DoesEntityExist(entity) then return false end

    if GetEntityType(entity) == 2 then return (changeVehicleBucket(entity, target)) end
    return changeEntityBucket(entity, target)
end

Export("setEntityRoutingBucket", setEntityRoutingBucket)

AddEventHandler('onPlayerBucketChange', function(player, bucket, _)
    RoutingBuckets:bucketChanged(player, bucket)
end)

AddEventHandler('playerDropped', function()
    RoutingBuckets:forget(source)
end)
