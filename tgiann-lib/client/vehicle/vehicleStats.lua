-- Vehicle stat bars: top speed, acceleration, braking and traction (agility for aircraft and boats) as a percent of the
-- best value of the vehicle's group (land vehicles, helicopters, planes, boats). 100 = the best of the group; a modified
-- vehicle can go over it.

local LAND, HELI, PLANE, BOAT = 1, 2, 3, 4
local GROUP_CLASSES = {
    [LAND] = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 17, 18, 19, 20, 22 },
    [HELI] = { 15 },
    [PLANE] = { 16 },
    [BOAT] = { 14 },
}
-- the estimated top speed of super cars is above what they reach: the class is capped at this top speed (m/s)
local SUPER_TOP_SPEED = 51.77096

-- bicycles count half on every bar
local CYCLES = {
    [joaat("bmx")] = true,
    [joaat("cruiser")] = true,
    [joaat("scorcher")] = true,
    [joaat("tribike")] = true,
    [joaat("tribike2")] = true,
    [joaat("tribike3")] = true,
    [joaat("fixter")] = true,
    [-897824023] = true,
    [-1983622024] = true,
}
-- models whose estimate is off: acceleration replaced, top speed multiplied, then a small cut
local ACCEL_SCALE = { [joaat("voltic")] = 2.0, [joaat("tezeract")] = 2.6753 }
local SPEED_SCALE = {
    [joaat("jester3")] = 0.98900837,
    [-362690998] = 0.98900837,
    [joaat("freecrawler")] = 0.9788762,
    [joaat("swinger")] = 0.96505535,
    [joaat("menacer")] = 0.9730466,
    [joaat("speedo4")] = 0.94265234,
    [joaat("speedo5")] = 0.94265234,
}
local ACCEL_CUT = { [joaat("t20")] = 0.05, [joaat("vindicator")] = 0.02 }

---@type table<integer, number[]>?
local maxima = nil

---@param class integer
---@return integer? group nil for trains
local function groupOf(class)
    if class == 14 then return BOAT end
    if class == 15 then return HELI end
    if class == 16 then return PLANE end
    if class == 21 then return nil end
    return LAND
end

---The best top speed, acceleration, braking, traction / agility of every group (read once)
---@return table<integer, number[]>
local function groupMaxima()
    if maxima then return maxima end
    maxima = {}
    for group, classes in pairs(GROUP_CLASSES) do
        local best = { 0.0, 0.0, 0.0, 0.0 }
        for _, class in ipairs(classes) do
            local agility = class == 14 or class == 15 or class == 16
            local values = {
                class == 7 and SUPER_TOP_SPEED or GetVehicleClassEstimatedMaxSpeed(class),
                GetVehicleClassMaxAcceleration(class),
                GetVehicleClassMaxBraking(class),
                agility and GetVehicleClassMaxAgility(class) or GetVehicleClassMaxTraction(class),
            }
            for i = 1, 4 do
                best[i] = math.max(best[i], values[i])
            end
        end
        maxima[group] = best
    end
    return maxima
end

---@class TgiVehicleStats
---@field topSpeed number estimated top speed in m/s (km/h = * 3.6)
---@field speed number percent of the group's best
---@field acceleration number percent
---@field braking number percent
---@field traction number percent (agility for aircraft and boats)

---@param model integer
---@param class integer
---@param speed number
---@param accel number
---@param braking number
---@param traction number
---@return TgiVehicleStats
local function toPercent(model, class, speed, accel, braking, traction)
    local factor = CYCLES[model] and 0.5 or 1.0
    accel = ACCEL_SCALE[model] and accel * ACCEL_SCALE[model] or accel * factor
    accel = accel - (ACCEL_CUT[model] or 0.0)
    speed = speed * (SPEED_SCALE[model] or 1.0)
    local values = { speed, accel, braking * factor, traction * factor }

    local best = groupMaxima()[groupOf(class) or LAND]
    local out = {}
    for i = 1, 4 do
        out[i] = best[i] > 0.0 and values[i] / best[i] * 100.0 or 0.0
    end
    return { topSpeed = speed, speed = out[1], acceleration = out[2], braking = out[3], traction = out[4] }
end

---@param model integer
---@return number
local function tractionOfModel(model)
    if IsThisModelAHeli(model) or IsThisModelAPlane(model) then return GetVehicleModelEstimatedAgility(model) end
    if IsThisModelABoat(model) then return GetBoatVehicleModelAgility(model) end
    return GetVehicleModelMaxTraction(model)
end

---Stats of a vehicle on the road, its installed upgrades included (mod shop bars: measure, fit the part, measure again)
---@param vehicle integer
---@return TgiVehicleStats
function tgiLib.GetVehicleStats(vehicle)
    local model = GetEntityModel(vehicle)
    local traction = (IsThisModelAHeli(model) or IsThisModelAPlane(model) or IsThisModelABoat(model)) and tractionOfModel(model) or GetVehicleMaxTraction(vehicle)
    return toPercent(model, GetVehicleClass(vehicle), GetVehicleEstimatedMaxSpeed(vehicle), GetVehicleAcceleration(vehicle), GetVehicleMaxBraking(vehicle), traction)
end

---Stock stats of a model without spawning it (a catalog of many vehicles)
---@param model integer|string
---@return TgiVehicleStats
function tgiLib.GetVehicleModelStats(model)
    if type(model) == "string" then model = joaat(model) end
    return toPercent(model, GetVehicleClassFromName(model), GetVehicleModelEstimatedMaxSpeed(model), GetVehicleModelAcceleration(model), GetVehicleModelMaxBraking(model), tractionOfModel(model))
end
