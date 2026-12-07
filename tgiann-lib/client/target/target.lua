-- Target zones, models, entities and global options for every script, on ox_target or qb-target (client/classes/targetManager.lua)

---The resource that called the export (tgiann-lib itself for its own calls)
---@return string
local function invoker()
    return GetInvokingResource() or cache.resource
end

-- Zones -------------------------------------------------------------------------------------------------

---@param name string
function tgiLib.RemoveTargetZone(name)
    Targets:removeZone(invoker(), name)
end

Export("RemoveTargetZone", tgiLib.RemoveTargetZone)

---@param name string
---@return boolean
function tgiLib.TargetZoneExists(name)
    return Targets:zoneExists(invoker(), name)
end

Export("TargetZoneExists", tgiLib.TargetZoneExists)

---@param parameters TargetSphereZoneParameters
---@return string? name
function tgiLib.AddTargetSphereZone(parameters)
    return Targets:addSphereZone(invoker(), parameters)
end

Export("AddTargetSphereZone", tgiLib.AddTargetSphereZone)

---@param parameters TargetBoxZoneParameters
---@return string? name
function tgiLib.AddTargetBoxZone(parameters)
    return Targets:addBoxZone(invoker(), parameters)
end

Export("AddTargetBoxZone", tgiLib.AddTargetBoxZone)

---@param parameters TargetPolyZoneParameters
---@return string? name
function tgiLib.AddTargetPolyZone(parameters)
    return Targets:addPolyZone(invoker(), parameters)
end

Export("AddTargetPolyZone", tgiLib.AddTargetPolyZone)

-- Models / entities ------------------------------------------------------------------------------------

---@param models number | string | (number | string)[]
---@param options TargetOption[]
function tgiLib.AddTargetModel(models, options)
    Targets:addTarget(invoker(), "models", models, options)
end

---@param models number | string | (number | string)[]
---@param optionNames? string | string[] nil removes every option
function tgiLib.RemoveTargetModel(models, optionNames)
    Targets:removeTarget("models", invoker(), models, optionNames)
end

---@param netIds number | number[]
---@param options TargetOption[]
function tgiLib.AddTargetEntity(netIds, options)
    Targets:addTarget(invoker(), "entities", netIds, options)
end

---@param netIds number | number[]
---@param optionNames? string | string[]
function tgiLib.RemoveTargetEntity(netIds, optionNames)
    Targets:removeTarget("entities", invoker(), netIds, optionNames)
end

---@param entities number | number[]
---@param options TargetOption[]
function tgiLib.AddTargetLocalEntity(entities, options)
    Targets:addTarget(invoker(), "localEntities", entities, options)
end

---@param entities number | number[]
---@param optionNames? string | string[]
function tgiLib.RemoveTargetLocalEntity(entities, optionNames)
    Targets:removeTarget("localEntities", invoker(), entities, optionNames)
end

Export("AddTargetModel", tgiLib.AddTargetModel)
Export("RemoveTargetModel", tgiLib.RemoveTargetModel)
Export("AddTargetEntity", tgiLib.AddTargetEntity)
Export("RemoveTargetEntity", tgiLib.RemoveTargetEntity)
Export("AddTargetLocalEntity", tgiLib.AddTargetLocalEntity)
Export("RemoveTargetLocalEntity", tgiLib.RemoveTargetLocalEntity)
Export("AddLocalEntity", tgiLib.AddTargetLocalEntity)
Export("RemoveLocalEntity", tgiLib.RemoveTargetLocalEntity)

-- Global options -----------------------------------------------------------------------------------------

---@param options TargetOption[]
function tgiLib.AddGlobalOption(options) Targets:addGlobal(invoker(), "option", options) end

---@param optionNames? string | string[]
function tgiLib.RemoveGlobalOption(optionNames) Targets:removeGlobal("option", invoker(), optionNames) end

---@param options TargetOption[]
function tgiLib.AddGlobalObject(options) Targets:addGlobal(invoker(), "object", options) end

---@param optionNames? string | string[]
function tgiLib.RemoveGlobalObject(optionNames) Targets:removeGlobal("object", invoker(), optionNames) end

---@param options TargetOption[]
function tgiLib.AddGlobalPed(options) Targets:addGlobal(invoker(), "ped", options) end

---@param optionNames? string | string[]
function tgiLib.RemoveGlobalPed(optionNames) Targets:removeGlobal("ped", invoker(), optionNames) end

---@param options TargetOption[]
function tgiLib.AddGlobalPlayer(options) Targets:addGlobal(invoker(), "player", options) end

---@param optionNames? string | string[]
function tgiLib.RemoveGlobalPlayer(optionNames) Targets:removeGlobal("player", invoker(), optionNames) end

---@param options TargetOption[]
function tgiLib.AddGlobalVehicle(options) Targets:addGlobal(invoker(), "vehicle", options) end

---@param optionNames? string | string[]
function tgiLib.RemoveGlobalVehicle(optionNames) Targets:removeGlobal("vehicle", invoker(), optionNames) end

Export("AddGlobalOption", tgiLib.AddGlobalOption)
Export("RemoveGlobalOption", tgiLib.RemoveGlobalOption)
Export("AddGlobalObject", tgiLib.AddGlobalObject)
Export("RemoveGlobalObject", tgiLib.RemoveGlobalObject)
Export("AddGlobalPed", tgiLib.AddGlobalPed)
Export("RemoveGlobalPed", tgiLib.RemoveGlobalPed)
Export("AddGlobalPlayer", tgiLib.AddGlobalPlayer)
Export("RemoveGlobalPlayer", tgiLib.RemoveGlobalPlayer)
Export("AddGlobalVehicle", tgiLib.AddGlobalVehicle)
Export("RemoveGlobalVehicle", tgiLib.RemoveGlobalVehicle)

-- Misc ----------------------------------------------------------------------------------------------------

---@param state boolean true = targeting disabled
function tgiLib.DisableTargeting(state)
    Targets:disable(state)
end

Export("DisableTargeting", tgiLib.DisableTargeting)

---@return boolean
function tgiLib.HasTarget()
    return Targets:isAvailable()
end

Export("HasTarget", tgiLib.HasTarget)

AddEventHandler("onResourceStop", function(resource)
    Targets:forget(resource)
end)

-- Fires after the target script's files ran, so its exports exist here
AddEventHandler("onClientResourceStart", function(resource)
    Targets:resourceStarted(resource)
end)

AddEventHandler("onClientResourceStop", function(resource)
    Targets:resourceStopped(resource)
end)
