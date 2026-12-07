---@class TgiCameraData
---@field coords vector3 the point the camera orbits and looks at (where it stands when distance is 0)
---@field heading? number heading the camera starts behind
---@field focusEntity? integer streaming focus (default: the camera's position)
---@field zoom? number field of view, 50 by default
---@field height? number height over coords, 0.1 by default
---@field distance? number orbit radius; 0 puts the camera on coords
---@field minHeight? number the camera does not orbit lower than this over coords, 0.5 by default
---@field maxDegree? number highest orbit angle in degrees, 65 by default
---@field time? integer ms of the switch from the game camera

-- Methods scripts call through the handle (camera.Function.X), see TgiCamera:constructor
local HANDLE_METHODS = {
    "GetCamData", "GetCameraCoord", "DetachCam", "AttachCamToEntity", "AttachCamToPedBone", "reRenderCam",
    "ChangeRotate", "ChangeZoom", "ChangeHeight", "ChangeHorizontal", "SetDof", "Destroy", "ChangeCamData",
    "GetCamCoords", "Shake", "PointCamAtCoord", "PointCamAtEntity", "StartMoveLeftRight", "StopMoveLeftRight", "Move",
}

---@type table<string, TgiCamera>
local cameras = {}

---coords moved sideways along the camera's right axis
---@param coords vector3
---@param distance number negative moves left
---@param rot vector3 camera rotation (order 2)
---@return vector3
local function sideways(coords, distance, rot)
    local rx, ry, rz = math.rad(rot.x), math.rad(rot.y), math.rad(rot.z)
    return vector3(
        coords.x + distance * (math.cos(rz) * math.cos(ry) - math.sin(rz) * math.sin(rx) * math.sin(ry)),
        coords.y + distance * (math.cos(ry) * math.sin(rz) + math.cos(rz) * math.sin(rx) * math.sin(ry)),
        coords.z + distance * (-math.cos(rx) * math.sin(ry))
    )
end

---A scripted camera orbiting a point (createCam export). An export hands out a copy of the camera without its class,
---so every method is also in camera.Function as a plain function: camera.Function.ChangeZoom(true, 20.0)
---@class TgiCamera : OxClass
---@field id string
---@field cam integer
---@field coords vector3
---@field heading number
---@field focusEntity? integer
---@field zoom number
---@field height number
---@field distance number
---@field horizontalAngle number
---@field verticalAngle number
---@field rollAngle number
---@field minHeight number
---@field maxDegree number
---@field changingHeight number height moved with ChangeHeight
---@field changingHorizontal number sideways move with ChangeHorizontal
---@field startingCoords? vector3 where Move started
---@field isMoving boolean StartMoveLeftRight runs
---@field moveInterval? number
---@field swingToken? table the running StartMoveLeftRight; an older swing that is still called sees it changed
---@field dofActive? boolean
---@field destroyed? boolean Destroy was called
---@field resource? string the resource that created it (through the export); its stop destroys the camera
---@field dofFar? number
---@field dofNear? number
---@field dofStrength? number
---@field dofThreadRunning? boolean
---@field Function table<string, function>
TgiCamera = Class("TgiCamera")

---@param data TgiCameraData
---@param id? string
function TgiCamera:constructor(data, id)
    self.id = id or (GetCloudTimeAsInt() .. "_" .. math.random(1, 9999))
    self.coords = data.coords
    self.heading = data.heading
    self.cam = CreateCam("DEFAULT_SCRIPTED_CAMERA", true)
    RenderScriptCams(true, true, data.time or 0, true, true)

    self.focusEntity = data.focusEntity
    self.zoom = data.zoom or 50.0
    self.height = data.height or 0.1
    self.distance = data.distance or 0.0
    self.horizontalAngle = 0.0
    self.verticalAngle = 0.0
    self.rollAngle = 0.0
    self.minHeight = data.minHeight or 0.5
    self.maxDegree = data.maxDegree or 65
    self.changingHeight = 0.0
    self.changingHorizontal = 0.0
    self.isMoving = false

    self.Function = {}
    for _, name in ipairs(HANDLE_METHODS) do
        local method = self[name]
        self.Function[name] = function(...) return method(self, ...) end
    end

    self:reRenderCam(true)
    cameras[self.id] = self
end

---A field of the camera ("zoom", "coords"...)
---@param key string
---@return any
function TgiCamera:GetCamData(key)
    return self[key]
end

---Where the camera stands; forceHeading puts it behind the heading again
---@param forceHeading? boolean
---@param heading? number default: the camera's heading
---@return vector3
function TgiCamera:GetCameraCoord(forceHeading, heading)
    if forceHeading and self.distance > 0.0 then
        local h = math.rad(heading or self.heading)
        local forwardVector = vector3(math.cos(h), math.sin(h), 0.0)
        local rightVector = vector3(-forwardVector.y, forwardVector.x, 0.0)
        local heightAdjustment = self.height + self.changingHeight

        self.horizontalAngle = math.atan(rightVector.y, rightVector.x)
        self.verticalAngle = -math.atan(forwardVector.z - heightAdjustment, math.sqrt(forwardVector.x * forwardVector.x + forwardVector.y * forwardVector.y))
        self.rollAngle = self.verticalAngle
    end

    local xOffset = self.distance * math.cos(self.horizontalAngle) * math.cos(self.verticalAngle)
    local yOffset = self.distance * math.sin(self.horizontalAngle) * math.cos(self.verticalAngle)
    local zOffset = self.distance * math.sin(self.rollAngle)

    return vector3(self.coords.x + xOffset, self.coords.y + yOffset, self.coords.z + zOffset)
end

function TgiCamera:DetachCam()
    DetachCam(self.cam)
end

---@param entity integer
---@param xOffset number
---@param yOffset number
---@param zOffset number
---@param isRelative? boolean true by default
function TgiCamera:AttachCamToEntity(entity, xOffset, yOffset, zOffset, isRelative)
    if isRelative == nil then isRelative = true end
    AttachCamToEntity(self.cam, entity, xOffset, yOffset, zOffset, isRelative)
end

---@param entity integer
---@param boneIndex integer
---@param xOffset number
---@param yOffset number
---@param zOffset number
function TgiCamera:AttachCamToPedBone(entity, boneIndex, xOffset, yOffset, zOffset)
    AttachCamToPedBone(self.cam, entity, boneIndex, xOffset, yOffset, zOffset, true)
end

---Puts the camera where its fields say
---@param forceHeading? boolean
function TgiCamera:reRenderCam(forceHeading)
    local newCoord = self:GetCameraCoord(forceHeading)
    SetCamParams(self.cam, newCoord.x, newCoord.y, newCoord.z, self.horizontalAngle, self.verticalAngle, self.rollAngle, self.zoom, 0, 0, 0, 2)
    if self.distance > 0.0 then PointCamAtCoord(self.cam, self.coords.x, self.coords.y, self.coords.z) end
    if self.focusEntity then
        SetFocusEntity(self.focusEntity)
    else
        SetFocusPosAndVel(newCoord.x, newCoord.y, newCoord.z, 0.0, 0.0, 0.0)
    end
end

---Orbits the camera around its point
---@param rotateData { vertical?: number, horizontal?: number } angles to add, in radians
function TgiCamera:ChangeRotate(rotateData)
    local verticalAngleValue = rotateData.vertical or 0.0
    self.horizontalAngle = self.horizontalAngle + (rotateData.horizontal or 0.0)

    -- the camera does not go lower than minHeight over the point, nor higher than maxDegree
    local zOffset = self.height + (self.distance * math.sin(self.verticalAngle + verticalAngleValue))
    if zOffset >= self.minHeight then
        self.verticalAngle = math.min(self.verticalAngle + verticalAngleValue, math.rad(self.maxDegree))
    end
    self.rollAngle = self.verticalAngle

    self:reRenderCam()
end

---Zooms in or out by 3 degrees of fov
---@param isIn boolean
---@param maxValue number the fov it stops at
---@return number zoom
function TgiCamera:ChangeZoom(isIn, maxValue)
    if isIn then
        self.zoom = math.max(self.zoom - 3.0, maxValue + 0.0)
    else
        self.zoom = math.min(self.zoom + 3.0, maxValue + 0.0)
    end
    SetCamFov(self.cam, self.zoom)
    return self.zoom
end

---Moves the camera's point 2 cm up or down
---@param isUp boolean
---@param maxValue number how far it may move from where it started
function TgiCamera:ChangeHeight(isUp, maxValue)
    if isUp and self.changingHeight >= maxValue then return end
    if not isUp and self.changingHeight <= maxValue then return end
    local step = isUp and 0.02 or -0.02
    self.changingHeight = self.changingHeight + step
    self.coords = vector3(self.coords.x, self.coords.y, self.coords.z + step)
    self:reRenderCam()
end

---Moves the camera's point 1 cm sideways
---@param isRight boolean
---@param maxValue number how far it may move from where it started
function TgiCamera:ChangeHorizontal(isRight, maxValue)
    if isRight and self.changingHorizontal >= maxValue then return end
    if not isRight and self.changingHorizontal <= maxValue then return end
    self.changingHorizontal = self.changingHorizontal + (isRight and 0.02 or -0.02)
    self.coords = sideways(self.coords, isRight and 0.01 or -0.01, GetCamRot(self.cam, 2))
    self:reRenderCam()
end

---Depth of field (background blur). Applied again every frame on the current self.cam, so it survives ChangeCamData
---swapping the camera
---@param enabled boolean
---@param farDof? number
---@param strength? number 0 - 100
---@param nearDof? number
function TgiCamera:SetDof(enabled, farDof, strength, nearDof)
    self.dofActive = enabled and true or false
    if farDof then self.dofFar = farDof + 0.0 end
    if strength then self.dofStrength = (strength + 0.0) / 100 end
    if nearDof then self.dofNear = nearDof + 0.0 end
    self.dofFar = self.dofFar or 2.0
    self.dofStrength = self.dofStrength or 1.0
    self.dofNear = self.dofNear or 0.0

    if not self.dofActive then
        if self.cam then SetCamUseShallowDofMode(self.cam, false) end
        return
    end

    SetCamUseShallowDofMode(self.cam, true)
    SetCamNearDof(self.cam, self.dofNear)
    SetCamFarDof(self.cam, self.dofFar)
    SetCamDofStrength(self.cam, self.dofStrength)

    -- SetUseHiDof lasts one frame: called every frame while the blur is on
    if self.dofThreadRunning then return end
    self.dofThreadRunning = true
    CreateThread(function()
        while self.dofActive and self.cam do
            SetUseHiDof()
            Wait(0)
        end
        self.dofThreadRunning = false
    end)
end

---Goes back to the game camera and deletes this one
---@param time? integer ms of the switch back
function TgiCamera:Destroy(time)
    time = time or 1
    self.destroyed = true
    self.dofActive = false
    self:StopMoveLeftRight()
    RenderScriptCams(false, true, time, false, false)
    ClearFocus()
    -- a new camera may already use this id
    if cameras[self.id] == self then cameras[self.id] = nil end
    SetTimeout(time, function()
        DestroyCam(self.cam, false)
    end)
end

---Changes fields and glides to the new position (blocks until the glide ends)
---@param newData table fields of TgiCameraData
---@param timeData? integer ms, 500 by default
---@param forceHeading? boolean true by default
---@return vector3 coords
function TgiCamera:ChangeCamData(newData, timeData, forceHeading)
    StopCamPointing(self.cam)
    local time = timeData or 500
    for key, val in pairs(newData) do
        self[key] = val
        if key == "height" then self.changingHeight = 0.0 end
    end

    if forceHeading == nil then forceHeading = true end
    local newCoord = self:GetCameraCoord(forceHeading)
    local newCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", newCoord.x, newCoord.y, newCoord.z, self.horizontalAngle, self.verticalAngle, self.rollAngle, self.zoom, false, 2)
    SetCamActiveWithInterp(newCam, self.cam, time, 1, 1)
    if self.distance > 0.0 then PointCamAtCoord(newCam, self.coords.x, self.coords.y, self.coords.z) end
    SetFocusPosAndVel(newCoord.x, newCoord.y, newCoord.z, 0.0, 0.0, 0.0)
    local deadline = GetGameTimer() + time + 150
    while IsCamInterpolating(newCam) and deadline > GetGameTimer() do Wait(10) end
    DestroyCam(self.cam, false)
    self.cam = newCam
    return newCoord
end

---@return vector3 coords
---@return vector3 rotation
function TgiCamera:GetCamCoords()
    return GetCamCoord(self.cam), GetCamRot(self.cam, 2)
end

---Hand shake; 0 stops it
---@param value number
function TgiCamera:Shake(value)
    if value > 0 then
        ShakeCam(self.cam, "HAND_SHAKE", value)
    elseif IsCamShaking(self.cam) then
        StopCamShaking(self.cam, true)
    end
end

---@param coords vector3
function TgiCamera:PointCamAtCoord(coords)
    PointCamAtCoord(self.cam, coords.x, coords.y, coords.z)
end

---@param entity integer
---@param xOffset number
---@param yOffset number
---@param zOffset number
function TgiCamera:PointCamAtEntity(entity, xOffset, yOffset, zOffset)
    PointCamAtEntity(self.cam, entity, xOffset, yOffset, zOffset, true)
end

---Swings the camera from one side of its heading to the other until StopMoveLeftRight
---@param moveRange number degrees to each side
---@param moveSpeed integer ms of one swing
function TgiCamera:StartMoveLeftRight(moveRange, moveSpeed)
    -- nothing could stop it any more: a destroyed camera is gone from the list the resource stop clears
    if self.destroyed then return end
    self:StopMoveLeftRight()
    self.isMoving = true
    -- ox_lib still runs the callback once after a ClearInterval from outside it: a swing of a stopped (or restarted)
    -- move does nothing
    local swingToken = {}
    self.swingToken = swingToken
    local isMovingRight = true
    local function swing()
        if self.swingToken ~= swingToken then return end
        local camCoords = self:GetCameraCoord(true, isMovingRight and (self.heading + moveRange) or (self.heading - moveRange))
        SetCamParams(self.cam, camCoords.x, camCoords.y, camCoords.z, 0.0, 0.0, 0.0, self.zoom, moveSpeed, 0, 0, 2)
        SetFocusPosAndVel(camCoords.x, camCoords.y, camCoords.z, 0.0, 0.0, 0.0)
        isMovingRight = not isMovingRight
    end
    swing()
    self.moveInterval = SetInterval(swing, moveSpeed)
end

function TgiCamera:StopMoveLeftRight()
    self.isMoving = false
    self.swingToken = nil
    if self.moveInterval then
        ClearInterval(self.moveInterval)
        self.moveInterval = nil
    end
end

---Moves the camera's point flat on the ground plane, relative to where the camera looks
---@param direction "forward"|"backward"|"left"|"right"
---@param distance number
---@param maxDistance? number how far the point may get from where the first Move started
function TgiCamera:Move(direction, distance, maxDistance)
    local camHeading = math.rad(GetCamRot(self.cam, 2).z)
    local forwardVector = vector3(math.cos(camHeading), math.sin(camHeading), 0.0)
    local rightVector = vector3(-forwardVector.y, forwardVector.x, 0.0)

    local movement = vector3(0.0, 0.0, 0.0)
    if direction == "right" then
        movement = forwardVector * distance
    elseif direction == "left" then
        movement = forwardVector * -distance
    elseif direction == "backward" then
        movement = rightVector * -distance
    elseif direction == "forward" then
        movement = rightVector * distance
    end

    if not self.startingCoords then self.startingCoords = self.coords end
    local newCoord = self.coords + movement
    if maxDistance and #(self.startingCoords - newCoord) >= maxDistance then return end

    self.coords = newCoord
    self:reRenderCam()
end

---@param data TgiCameraData
---@param id? string
---@return TgiCamera
local function createCam(data, id)
    local camera = TgiCamera:new(data, id)
    camera.resource = GetInvokingResource()
    return camera
end

---@param id string
---@return TgiCamera?
local function getCam(id)
    return cameras[id]
end

Export("createCam", createCam)
Export("getCam", getCam)

-- the lib's stop destroys every camera, a script's stop the cameras it created
AddEventHandler("onResourceStop", function(resourceName)
    local all = resourceName == cache.resource
    for _, camera in pairs(cameras) do
        if all or camera.resource == resourceName then camera:Destroy() end
    end
end)
