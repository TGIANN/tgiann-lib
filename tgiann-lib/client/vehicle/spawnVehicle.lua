---Spawns a vehicle in a new thread; cb gets it once the ground around it loaded (no cb when the model does not exist)
---@param model string|integer
---@param cb? fun(vehicle: integer)
---@param coords? { x: number, y: number, z: number, h?: number } default: the player's position and heading
---@param isnetworked? boolean
---@param plate? string
tgiLib.spawnVehicle = function(model, cb, coords, isnetworked, plate)
    model = type(model) == "number" and model or joaat(model)
    CreateThread(function()
        if not IsModelValid(model) then return end
        lib.requestModel(model)

        if coords == nil then
            local playerPed = cache.ped
            local playerCoords = GetEntityCoords(playerPed) -- get the position of the local player ped
            coords = { x = playerCoords.x, y = playerCoords.y, z = playerCoords.z, h = GetEntityHeading(playerPed) }
        end

        local vehicle = CreateVehicle(model, coords.x, coords.y, coords.z, coords.h, isnetworked, false)
        local timeout = 0
        if isnetworked then
            local networkId = NetworkGetNetworkIdFromEntity(vehicle)
            SetNetworkIdCanMigrate(networkId, true)
            SetVehicleHasBeenOwnedByPlayer(vehicle, true)
        end

        SetEntityAsMissionEntity(vehicle, true, false)
        SetVehicleNeedsToBeHotwired(vehicle, false)
        SetVehRadioStation(vehicle, 'OFF')
        SetModelAsNoLongerNeeded(model)
        RequestCollisionAtCoord(coords.x, coords.y, coords.z)
        if plate then SetVehicleNumberPlateText(vehicle, plate) end

        -- we can get stuck here if any of the axies are "invalid"
        while not HasCollisionLoadedAroundEntity(vehicle) and timeout < 2000 do
            Wait(0)
            timeout = timeout + 1
        end

        if cb then
            cb(vehicle)
        end
    end)
end
