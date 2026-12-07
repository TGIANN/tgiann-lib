---Culling radius per routing bucket (export setBucketDistance) and the bucket each player is in; a player is told when
---theirs changes. Player keys are the source as a string, so 1 and "1" are the same player.
---@class RoutingBucketRegistry : OxClass
---@field distances table<number, number> bucket -> culling radius
---@field players table<string, number> source -> bucket, a missing player is in bucket 0
RoutingBucketRegistry = Class("RoutingBucketRegistry")

function RoutingBucketRegistry:constructor()
    self.distances = {}
    self.players = {}
end

---@param bucket number
---@param distance number
function RoutingBucketRegistry:setDistance(bucket, distance)
    self.distances[bucket] = distance
end

---Bucket 0 and buckets without a distance use the game's default radius
---@param bucket number
---@return number
function RoutingBucketRegistry:cullingDistance(bucket)
    local distance = 0.0
    if bucket > 0 then distance = self.distances[bucket] or 0.0 end
    return distance + 0.0
end

---@param src string | number
---@return number
function RoutingBucketRegistry:playerBucket(src)
    local bucket = self.players[tostring(src)]
    return bucket ~= nil and bucket or 0
end

---A player's bucket changed (onPlayerBucketChange): the player is told when it differs from the stored one
---@param src string | number
---@param bucket number
function RoutingBucketRegistry:bucketChanged(src, bucket)
    if self:playerBucket(src) == bucket then return end
    self:_store(src, bucket)
end

---@param src string | number
function RoutingBucketRegistry:forget(src)
    self:_store(src, nil)
end

---@private
---@param src string | number
---@param bucket? number
function RoutingBucketRegistry:_store(src, bucket)
    local numberSrc = tonumber(src)
    if type(numberSrc) ~= "number" then return end
    self.players[tostring(src)] = bucket
    if bucket ~= nil then
        TriggerClientEvent("tgiann-lib:client:changePlayerBucket", numberSrc, bucket)
    end
end

RoutingBuckets = RoutingBucketRegistry:new()
