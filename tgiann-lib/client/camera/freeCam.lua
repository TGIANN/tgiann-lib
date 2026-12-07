---@class TgiFreeCamData
---@field coords? vector3 start position (default: over the player)
---@field pitch? number start pitch, -10 by default
---@field heading? number start heading (default: facing the player)
---@field speed? number movement speed, 0.2 by default
---@field minSpeed? number
---@field maxSpeed? number
---@field sensitivity? number mouse look speed, 3.5 by default
---@field shiftMultiplier? number speed while Shift is held, 2 by default
---@field slowMultiplier? number speed while Ctrl is held, 0.25 by default
---@field fov? number 50 by default
---@field minFov? number
---@field maxFov? number
---@field zoomSpeed? number fov step of one scroll
---@field speedStep? number speed step of one scroll
---@field scroll? false|"zoom"|"speed" what the mouse wheel changes (nothing by default)
---@field canMove? boolean WASD moves the camera, true by default
---@field lookButton? "left"|"right"|"both" mouse button held to look around, "right" by default
---@field alwaysLook? boolean the mouse always looks around (no button, no cursor)
---@field freezePlayer? boolean true by default
---@field transition? boolean false switches without the blend
---@field transitionTime? integer ms of the blend, 1000 by default
---@field maxDistance? number how far the camera may get from origin
---@field origin? vector3 default: coords
---@field enabledControls? integer[] controls that keep working (249, push to talk, always does)
---@field onMove? fun(pos: vector3, rot: vector3)
---@field onDestroy? fun(pos: vector3, rot: vector3)

-- Methods scripts call through the handle (freeCam.Function.X), see TgiFreeCam:constructor
local HANDLE_METHODS = { "GetCoords", "SetCoords", "SetSpeed", "GetSpeed", "SetFov", "IsActive", "Destroy" }

---@type TgiFreeCam?
local activeFreeCam = nil

---A camera the player flies with WASD and the mouse (CreateFreeCam export); one at a time. An export hands out a
---copy of the camera without its class, so its methods are also in freeCam.Function: freeCam.Function.IsActive()
---@class TgiFreeCam : OxClass
---@field cam integer
---@field active boolean
---@field pos vector3
---@field rot vector3
---@field speed number
---@field minSpeed number
---@field maxSpeed number
---@field sensitivity number
---@field shiftMultiplier number
---@field slowMultiplier number
---@field fov number
---@field minFov number
---@field maxFov number
---@field zoomSpeed number
---@field speedStep number
---@field scrollType false|"zoom"|"speed"
---@field canMove boolean
---@field lookButton "left"|"right"|"both"
---@field alwaysLook boolean
---@field freezePlayer boolean
---@field transitionTime integer
---@field maxDistance? number
---@field origin vector3
---@field enabledControls integer[]
---@field onMove? fun(pos: vector3, rot: vector3)
---@field onDestroy? fun(pos: vector3, rot: vector3)
---@field resource? string the resource that opened it (through an export); its stop closes the camera
---@field lastCursorX? number
---@field lastCursorY? number
---@field Function table<string, function>
TgiFreeCam = Class("TgiFreeCam")

---@param data TgiFreeCamData
function TgiFreeCam:constructor(data)
    local pedCoords = GetEntityCoords(cache.ped)
    local pedHeading = GetEntityHeading(cache.ped)
    local start = data.coords and vector3(data.coords.x, data.coords.y, data.coords.z) or (pedCoords + vector3(0.0, 0.0, 0.5))

    self.pos = start
    self.rot = vector3(data.pitch or -10.0, 0.0, data.heading or (pedHeading + 180.0))
    self.speed = data.speed or 0.2
    self.minSpeed = data.minSpeed or 0.01
    self.maxSpeed = data.maxSpeed or 10.0
    self.sensitivity = data.sensitivity or 3.5
    self.shiftMultiplier = data.shiftMultiplier or 2.0
    self.slowMultiplier = data.slowMultiplier or 0.25
    self.fov = data.fov or 50.0
    self.minFov = data.minFov or 5.0
    self.maxFov = data.maxFov or 90.0
    self.zoomSpeed = data.zoomSpeed or 3.0
    self.speedStep = data.speedStep or 0.05
    self.scrollType = data.scroll or false
    self.canMove = data.canMove ~= false
    self.lookButton = data.lookButton or "right"
    self.alwaysLook = data.alwaysLook or false
    self.freezePlayer = data.freezePlayer ~= false
    self.transitionTime = data.transitionTime or 1000
    self.maxDistance = data.maxDistance
    self.origin = data.origin and vector3(data.origin.x, data.origin.y, data.origin.z) or start
    -- a copy: the caller's list must not grow with every camera
    self.enabledControls = { table.unpack(data.enabledControls or {}) }
    self.enabledControls[#self.enabledControls + 1] = 249
    self.onDestroy = data.onDestroy
    self.onMove = data.onMove

    self.Function = {}
    for _, name in ipairs(HANDLE_METHODS) do
        local method = self[name]
        self.Function[name] = function(...) return method(self, ...) end
    end

    self.cam = CreateCam("DEFAULT_SCRIPTED_CAMERA", true)
    SetCamCoord(self.cam, self.pos.x, self.pos.y, self.pos.z)
    SetCamRot(self.cam, self.rot.x, self.rot.y, self.rot.z, 2)
    SetCamFov(self.cam, self.fov)
    SetCamActive(self.cam, true)
    RenderScriptCams(true, data.transition ~= false, self.transitionTime, true, false)
    self.active = true

    if self.freezePlayer then FreezeEntityPosition(cache.ped, true) end
    SetFocusPosAndVel(self.pos.x, self.pos.y, self.pos.z, 0.0, 0.0, 0.0)

    -- the controls are read every frame while the camera lives
    CreateThread(function()
        while self.active do
            self:_frame()
            Wait(0)
        end
    end)
end

---Mouse look: true while the look button is held (or always with alwaysLook)
---@private
---@return boolean
function TgiFreeCam:_isLooking()
    if self.alwaysLook then return true end
    if self.lookButton == "left" then return IsDisabledControlPressed(0, 24) end
    if self.lookButton == "both" then return IsDisabledControlPressed(0, 24) or IsDisabledControlPressed(0, 25) end
    return IsDisabledControlPressed(0, 25)
end

---@private
function TgiFreeCam:_look()
    if not self:_isLooking() then
        self.lastCursorX, self.lastCursorY = nil, nil
        return
    end

    local deltaX, deltaY
    if self.alwaysLook then
        deltaX = GetDisabledControlNormal(0, 1)
        deltaY = GetDisabledControlNormal(0, 2)
    else
        -- the cursor's movement since the last frame
        local cursorX = GetDisabledControlNormal(0, 239)
        local cursorY = GetDisabledControlNormal(0, 240)
        if self.lastCursorX then
            deltaX = cursorX - self.lastCursorX
            deltaY = cursorY - self.lastCursorY
        end
        self.lastCursorX, self.lastCursorY = cursorX, cursorY
    end

    if not deltaX or (math.abs(deltaX) <= 0.0001 and math.abs(deltaY) <= 0.0001) then return end
    local sens = self.alwaysLook and self.sensitivity or (self.sensitivity * 60.0)
    local pitch = math.max(-89.0, math.min(89.0, self.rot.x - (deltaY * sens)))
    self.rot = vector3(pitch, 0.0, self.rot.z - (deltaX * sens))
    SetCamRot(self.cam, self.rot.x, self.rot.y, self.rot.z, 2)
end

---The mouse wheel changes the fov ("zoom") or the speed ("speed")
---@private
function TgiFreeCam:_scroll()
    if not self.scrollType then return end
    local scrollUp = IsDisabledControlPressed(0, 241) or IsDisabledControlPressed(0, 15)
    local scrollDown = IsDisabledControlPressed(0, 242) or IsDisabledControlPressed(0, 14)
    if self.scrollType == "zoom" then
        if scrollUp then
            self.fov = math.max(self.minFov, self.fov - self.zoomSpeed)
            SetCamFov(self.cam, self.fov)
        elseif scrollDown then
            self.fov = math.min(self.maxFov, self.fov + self.zoomSpeed)
            SetCamFov(self.cam, self.fov)
        end
    elseif self.scrollType == "speed" then
        if scrollUp then
            self.speed = math.min(self.maxSpeed, self.speed + self.speedStep)
        elseif scrollDown then
            self.speed = math.max(self.minSpeed, self.speed - self.speedStep)
        end
    end
end

---WASD along where the camera looks (looking up and pressing W climbs); Shift is faster, Ctrl slower
---@private
function TgiFreeCam:_move()
    if not self.canMove then return end
    local radZ = math.rad(self.rot.z)
    local radX = math.rad(self.rot.x)
    local cosX = math.cos(radX)
    local forward = vector3(-math.sin(radZ) * cosX, math.cos(radZ) * cosX, math.sin(radX))
    local right = vector3(math.cos(radZ), math.sin(radZ), 0.0)

    local moveDir = vector3(0.0, 0.0, 0.0)
    if IsDisabledControlPressed(0, 32) then moveDir = moveDir + forward end -- W
    if IsDisabledControlPressed(0, 33) then moveDir = moveDir - forward end -- S
    if IsDisabledControlPressed(0, 35) then moveDir = moveDir + right end   -- D
    if IsDisabledControlPressed(0, 34) then moveDir = moveDir - right end   -- A
    local len = #moveDir
    if len <= 0.001 then return end

    local currentSpeed = self.speed
    if IsDisabledControlPressed(0, 21) then currentSpeed = currentSpeed * self.shiftMultiplier end -- Shift
    if IsDisabledControlPressed(0, 36) then currentSpeed = currentSpeed * self.slowMultiplier end  -- Ctrl

    local newPos = self.pos + (moveDir / len * currentSpeed * GetFrameTime() * 60.0)
    if self.maxDistance then
        local dist = #(newPos - self.origin)
        if dist > self.maxDistance then
            newPos = self.origin + ((newPos - self.origin) / dist * self.maxDistance)
        end
    end

    self.pos = newPos
    SetCamCoord(self.cam, self.pos.x, self.pos.y, self.pos.z)
    SetFocusPosAndVel(self.pos.x, self.pos.y, self.pos.z, 0.0, 0.0, 0.0)
    if self.onMove then self:_callback(self.onMove) end
end

---Runs onMove / onDestroy; the script that gave it may have stopped or may throw, the camera goes on
---@private
---@param fn fun(pos: vector3, rot: vector3)
function TgiFreeCam:_callback(fn)
    local ok, err = pcall(fn, self.pos, self.rot)
    if not ok then lib.print.error(("free camera callback (%s): %s"):format(self.resource or cache.resource, err)) end
end

---One frame: the game's controls off except the allowed ones, then look, scroll and move
---@private
function TgiFreeCam:_frame()
    DisableAllControlActions(0)
    for i = 1, #self.enabledControls do
        EnableControlAction(0, self.enabledControls[i], true)
    end
    self:_look()
    self:_scroll()
    self:_move()
end

---@return vector3 pos
---@return vector3 rot
function TgiFreeCam:GetCoords()
    return self.pos, self.rot
end

---@param coords vector3
---@param rot? vector3
function TgiFreeCam:SetCoords(coords, rot)
    self.pos = vector3(coords.x, coords.y, coords.z)
    if rot then
        self.rot = vector3(rot.x, rot.y, rot.z)
        SetCamRot(self.cam, self.rot.x, self.rot.y, self.rot.z, 2)
    end
    SetCamCoord(self.cam, self.pos.x, self.pos.y, self.pos.z)
    SetFocusPosAndVel(self.pos.x, self.pos.y, self.pos.z, 0.0, 0.0, 0.0)
end

---@param newSpeed number
function TgiFreeCam:SetSpeed(newSpeed)
    self.speed = newSpeed
end

---@return number
function TgiFreeCam:GetSpeed()
    return self.speed
end

---@param newFov number
function TgiFreeCam:SetFov(newFov)
    self.fov = newFov
    SetCamFov(self.cam, newFov)
end

---@return boolean
function TgiFreeCam:IsActive()
    return self.active
end

---Goes back to the game camera, unfreezes the player and runs onDestroy
---@param transTime? integer ms of the blend (default: transitionTime)
function TgiFreeCam:Destroy(transTime)
    if not self.active then return end
    self.active = false
    if activeFreeCam == self then activeFreeCam = nil end

    RenderScriptCams(false, true, transTime or self.transitionTime, true, false)
    DestroyCam(self.cam, false)
    if self.freezePlayer then FreezeEntityPosition(cache.ped, false) end
    ClearFocus()

    if self.onDestroy then self:_callback(self.onDestroy) end
end

---Opens a free camera; one that is already open closes first
---@param data? TgiFreeCamData
---@return TgiFreeCam
function CreateFreeCam(data)
    if activeFreeCam then activeFreeCam:Destroy(0) end
    activeFreeCam = TgiFreeCam:new(data or {})
    activeFreeCam.resource = GetInvokingResource()
    return activeFreeCam
end

---@return TgiFreeCam?
local function getFreeCam()
    return activeFreeCam
end

-- the lib's stop closes the camera, and so does the stop of the script that opened it (the player would stay frozen)
AddEventHandler("onResourceStop", function(resource)
    if not activeFreeCam then return end
    if resource == cache.resource or resource == activeFreeCam.resource then
        activeFreeCam:Destroy(0)
    end
end)

Export("CreateFreeCam", CreateFreeCam)
Export("GetFreeCam", getFreeCam)
---@param transTime? integer
Export("DestroyFreeCam", function(transTime)
    if activeFreeCam then activeFreeCam:Destroy(transTime) end
end)
