-- PedCreate / PedGet: the export side of ManagedPeds (client/classes/pedRegistry.lua, managedPed.lua). Scripts get a
-- TgiPed handle that holds only the name.

---@class TgiPedOptions
---@field scenario? string                      idle scenario, nil = stand still
---@field anim? { dict: string, clip: string, flags?: number }   idle animation instead of a scenario
---@field spawnDistance? number                 default 300
---@field frozen? boolean                       default true
---@field invincible? boolean                   default true
---@field onSpawn? fun(ped: number, name: string)
---@field onDelete? fun(ped: number, name: string)

---@class TgiPedTalkOptions
---@field turn? boolean                         default true
---@field turnMs? number                        default 2000
---@field lookAt? boolean                       default true
---@field playerLook? boolean                   default true

---@class TgiPed
---@field name string
local TgiPed = {}

---@return number ped 0 when not streamed in
function TgiPed:getEntity()
    local managed = ManagedPeds:get(self.name)
    return managed and managed:entity() or 0
end

---@return boolean
function TgiPed:exists()
    return self:getEntity() ~= 0
end

---Plays the ped's idle anim / scenario again
function TgiPed:idle()
    local managed = ManagedPeds:get(self.name)
    if managed then managed:applyIdle() end
end

---@param scenario string
---@return boolean
function TgiPed:playScenario(scenario)
    local ped = self:getEntity()
    if ped == 0 then return false end
    tgiLib.DeleteScenarioProps(ped)
    ClearPedTasksImmediately(ped)
    TaskStartScenarioInPlace(ped, scenario, 0, true)
    return true
end

---@param dict string
---@param clip string
---@param flags? number
---@param duration? number -1 = loop
---@return boolean
function TgiPed:playAnim(dict, clip, flags, duration)
    local ped = self:getEntity()
    if ped == 0 then return false end
    lib.requestAnimDict(dict)
    TaskPlayAnim(ped, dict, clip, 8.0, -8.0, duration or -1, flags or 1, 0.0, false, false, false)
    return true
end

---@param target number|vector3
---@param durationMs? number
---@return boolean
function TgiPed:turnTo(target, durationMs)
    local ped = self:getEntity()
    if ped == 0 then return false end
    FreezeEntityPosition(ped, false)
    if type(target) == "number" then
        TaskTurnPedToFaceEntity(ped, target, durationMs or 2000)
    else
        TaskTurnPedToFaceCoord(ped, target.x, target.y, target.z, durationMs or 2000)
    end
    return true
end

---@param opts? TgiPedTalkOptions
---@return boolean
function TgiPed:startTalk(opts)
    local data = ManagedPeds:get(self.name)
    if not data then return false end
    local ped = data:entity() or 0
    if ped == 0 then return false end
    opts = opts or {}
    local player = cache.ped
    data.talking = true
    FreezeEntityPosition(ped, false)
    tgiLib.DeleteScenarioProps(ped)
    ClearPedTasksImmediately(ped)
    if opts.turn ~= false then TaskTurnPedToFaceEntity(ped, player, opts.turnMs or 2000) end
    if opts.playerLook ~= false then TaskLookAtEntity(player, ped, -1, 2048, 3) end
    if opts.lookAt ~= false then
        SetTimeout(900, function()
            if data.talking and data:entity() == ped then TaskLookAtEntity(ped, player, -1, 2048, 3) end
        end)
    end
    return true
end

---@return boolean
function TgiPed:stopTalk()
    local data = ManagedPeds:get(self.name)
    if not data then return false end
    data.talking = false
    TaskClearLookAt(cache.ped)
    local ped = data:entity()
    if ped == 0 then return false end
    TaskClearLookAt(ped)
    PlayFacialAnim(ped, "mood_normal_1", "facials@gen_male@variations@normal")
    data:applyIdle()
    return true
end

---@param speaking boolean
---@return boolean
function TgiPed:setSpeaking(speaking)
    local ped = self:getEntity()
    if ped == 0 then return false end
    if speaking then
        PlayFacialAnim(ped, "mic_chatter", "mp_facial")
    else
        PlayFacialAnim(ped, "mood_normal_1", "facials@gen_male@variations@normal")
    end
    return true
end

---Deletes the ped for good
function TgiPed:delete()
    ManagedPeds:delete(self.name)
end

---Methods are plain fields so the copy another resource receives through the export stays callable.
---@param name string
---@return TgiPed
local function newObject(name)
    local obj = { name = name }
    for key, fn in pairs(TgiPed) do
        if type(fn) == "function" then obj[key] = fn end
    end
    return obj
end

---Spawns a ped when the player comes within its spawn distance and removes it when the player leaves; the same name
---replaces the earlier ped.
---@param name string
---@param hash number|string
---@param x number
---@param y number
---@param z number
---@param h number
---@param options? TgiPedOptions
---@return TgiPed
function tgiLib.PedCreate(name, hash, x, y, z, h, options)
    if type(hash) == "string" then hash = joaat(hash) end
    ManagedPeds:create(name, hash --[[@as number]], x + 0.0, y + 0.0, z + 0.0, (h or 0.0) + 0.0, options or {})
    return newObject(name)
end

---A handle to a ped made with PedCreate
---@param name string
---@return TgiPed|nil
function tgiLib.PedGet(name)
    return ManagedPeds:get(name) and newObject(name) or nil
end

Export('pedcreate', tgiLib.PedCreate)
Export('pedget', tgiLib.PedGet)

Export('peddelete', function(name)
    ManagedPeds:delete(name)
end)

Export('isCreatedPed', function(ped)
    return ManagedPeds:owns(ped)
end)

AddEventHandler("onResourceStop", function(resource)
    if resource ~= cache.resource then return end
    ManagedPeds:despawnAll()
end)
