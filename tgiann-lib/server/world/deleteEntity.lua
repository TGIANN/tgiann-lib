-- tgiLib.deleteObject / deleteVehicle for server scripts (trusted, any network id), and the two net events the client
-- versions send for networked entities. A client may only have the server delete an object / vehicle it owns now, or
-- one it created itself that is nearby, in its bucket and that no other player sits in or carries. Entities the server
-- created (first owner -1) or another player created are never deleted for a client: a script that must clear those
-- does it on its server.

local ENTITY_VEHICLE = 2
local ENTITY_OBJECT = 3
local MAX_DISTANCE = 100.0 -- metres between the requesting player and an entity it does not own
local requests = PlayerRateLimit:new(30, 10000) -- deletions of entities the player does not own, per player

---@param netId number
---@param label string
local function deleteNetworkEntity(netId, label)
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not DoesEntityExist(entity) then return end
    lib.waitFor(function()
        if not DoesEntityExist(entity) then
            return true
        else
            DeleteEntity(entity)
        end
    end, label .. " does not exist on the network.", 2000)
end

---Deletes a networked object
---@param netId integer
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.deleteObject = function(netId)
    deleteNetworkEntity(netId, "Object")
end

---Deletes a networked vehicle
---@param netId integer
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.deleteVehicle = function(netId)
    deleteNetworkEntity(netId, "Vehicle")
end

---@param ped number
---@param playerPed number
---@return boolean
local function isOtherPlayer(ped, playerPed)
    return ped ~= 0 and ped ~= playerPed and IsPedAPlayer(ped)
end

---@param src number
---@param entity number
---@param entityType number the type the event is for
---@return boolean
local function clientMayDelete(src, entity, entityType)
    local actualType = GetEntityType(entity)
    if actualType ~= ENTITY_OBJECT and actualType ~= ENTITY_VEHICLE then return false end -- never a ped
    if NetworkGetEntityOwner(entity) == src then return true end

    if actualType ~= entityType then return false end
    if not requests:take(src) then return false end
    if NetworkGetFirstEntityOwner(entity) ~= src then return false end

    local playerPed = GetPlayerPed(src --[[@as string]])
    if playerPed == 0 then return false end
    if GetEntityRoutingBucket(entity) ~= GetPlayerRoutingBucket(src --[[@as string]]) then return false end
    if #(GetEntityCoords(playerPed) - GetEntityCoords(entity)) > MAX_DISTANCE then return false end
    if isOtherPlayer(GetEntityAttachedTo(entity), playerPed) then return false end

    if actualType == ENTITY_VEHICLE then
        for seat = -1, 15 do
            if isOtherPlayer(GetPedInVehicleSeat(entity, seat), playerPed) then return false end
        end
    end
    return true
end

---@param src number
---@param netId any
---@param entityType number
---@param delete fun(netId: number)
local function onClientDelete(src, netId, entityType, delete)
    if type(netId) ~= "number" then return end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not DoesEntityExist(entity) or not clientMayDelete(src, entity, entityType) then return end
    delete(netId)
end

RegisterNetEvent("tgiann-lib:deleteObject")
AddEventHandler("tgiann-lib:deleteObject", function(netId)
    onClientDelete(source, netId, ENTITY_OBJECT, tgiLib.deleteObject)
end)

RegisterNetEvent("tgiann-lib:deleteVehicle")
AddEventHandler("tgiann-lib:deleteVehicle", function(netId)
    onClientDelete(source, netId, ENTITY_VEHICLE, tgiLib.deleteVehicle)
end)

AddEventHandler("playerDropped", function()
    requests:forget(source)
end)
