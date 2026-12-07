-- Credit: https://github.com/DemiAutomatic/object_gizmo/tree/main
-- Credit: https://github.com/citizenfx/lua/blob/luaglm-dev/cfx/libs/scripts/examples/dataview.lua
local dataView
dataView = setmetatable({
    EndBig = ">",
    EndLittle = "<",
    Types = {
        Int8 = { code = "i1" },
        Uint8 = { code = "I1" },
        Int16 = { code = "i2" },
        Uint16 = { code = "I2" },
        Int32 = { code = "i4" },
        Uint32 = { code = "I4" },
        Int64 = { code = "i8" },
        Uint64 = { code = "I8" },
        Float32 = { code = "f", size = 4 },  -- a float (native size)
        Float64 = { code = "d", size = 8 },  -- a double (native size)

        LuaInt = { code = "j" },             -- a lua_Integer
        UluaInt = { code = "J" },            -- a lua_Unsigned
        LuaNum = { code = "n" },             -- a lua_Number
        String = { code = "z", size = -1, }, -- zero terminated string
    },

    FixedTypes = {
        String = { code = "c" }, -- a fixed-sized string with n bytes
        Int = { code = "i" },    -- a signed int with n bytes
        Uint = { code = "I" },   -- an unsigned int with n bytes
    },
}, {
    __call = function(_, length)
        return dataView.ArrayBuffer(length)
    end
})
dataView.__index = dataView

---Creates an ArrayBuffer with a size in bytes
---@param length integer
---@return table
function dataView.ArrayBuffer(length)
    return setmetatable({
        ---@diagnostic disable-next-line: undefined-field
        blob = string.blob(length),
        length = length,
        offset = 1,
        cangrow = true,
    }, dataView)
end

---Wraps a non-internalized string
---@param blob string
---@return table
function dataView.Wrap(blob)
    return setmetatable({
        blob = blob,
        length = blob:len(),
        offset = 1,
        cangrow = true,
    }, dataView)
end

---The underlying byte buffer
---@return string
function dataView:Buffer() return self.blob end

---@return integer
function dataView:ByteLength() return self.length end

---@return integer
function dataView:ByteOffset() return self.offset end

---A view on part of the same buffer
---@param offset integer
---@param length? integer
---@return table
function dataView:SubView(offset, length)
    return setmetatable({
        blob = self.blob,
        length = length or self.length,
        offset = 1 + offset,
        cangrow = false,
    }, dataView)
end

---The endianness format character
---@param big? boolean
---@return string
local function ef(big) return (big and dataView.EndBig) or dataView.EndLittle end

---Writes a fixed size value into the buffer
---@param self table
---@param offset integer
---@param value any
---@param code string string.pack format
---@return boolean
local function packblob(self, offset, value, code)
    -- If cangrow is false the dataview represents a subview, i.e., a subset
    -- of some other string view. Ensure the references are the same before
    -- updating the subview
    local packed = self.blob:blob_pack(offset, code, value)
    if self.cangrow or packed == self.blob then
        self.blob = packed
        self.length = packed:len()
        return true
    else
        return false
    end
end

--[[
    Create the API by using dataView.Types
--]]
for label, datatype in pairs(dataView.Types) do
    if not datatype.size then -- cache fixed encoding size
        datatype.size = string.packsize(datatype.code)
    elseif datatype.size >= 0 and string.packsize(datatype.code) ~= datatype.size then
        local msg = "Pack size of %s (%d) does not match cached length: (%d)"
        error(msg:format(label, string.packsize(datatype.code), datatype.size))
        return nil
    end

    ---@diagnostic disable-next-line: assign-type-mismatch
    dataView["Get" .. label] = function(self, offset, endian)
        offset = offset or 0
        if offset >= 0 then
            local o = self.offset + offset
            local v, _ = self.blob:blob_unpack(o, ef(endian) .. datatype.code)
            return v
        end
        return nil
    end

    ---@diagnostic disable-next-line: assign-type-mismatch
    dataView["Set" .. label] = function(self, offset, value, endian)
        if offset >= 0 and value then
            local o = self.offset + offset
            local vSize = (datatype.size < 0 and value:len()) or datatype.size
            if self.cangrow or ((o + (vSize - 1)) <= self.length) then
                if not packblob(self, o, value, ef(endian) .. datatype.code) then
                    error("cannot grow subview")
                end
            else
                error("cannot grow dataview")
            end
        end
        return self
    end
end

for label, datatype in pairs(dataView.FixedTypes) do
    datatype.size = -1 -- Ensure cached encoding size is invalidated

    ---@diagnostic disable-next-line: assign-type-mismatch
    dataView["GetFixed" .. label] = function(self, offset, typelen, endian)
        if offset >= 0 then
            local o = self.offset + offset
            if (o + (typelen - 1)) <= self.length then
                local code = ef(endian) .. "c" .. tostring(typelen)
                local v, _ = self.blob:blob_unpack(o, code)
                return v
            end
        end
        return nil -- Out of bounds
    end

    ---@diagnostic disable-next-line: assign-type-mismatch
    dataView["SetFixed" .. label] = function(self, offset, typelen, value, endian)
        if offset >= 0 and value then
            local o = self.offset + offset
            if self.cangrow or ((o + (typelen - 1)) <= self.length) then
                local code = ef(endian) .. "c" .. tostring(typelen)
                if not packblob(self, o, value, code) then
                    error("cannot grow subview")
                end
            else
                error("cannot grow dataview")
            end
        end
        return self
    end
end

local activeGizmo = nil
local gizmoCam = nil
local lastMode = "Translate"
local relativeMode = false
-- Default comes from config; the UI remembers the player's last choice and
-- pushes it on load (see the gizmoSetPreferredMode NUI callback).
local preferredUiMode = configCore.gizmoDefaultUiMode == true

---@param x number
---@param y number
---@param z number
---@return number, number, number
local function normalize(x, y, z)
    local length = math.sqrt(x * x + y * y + z * z)
    if length == 0 then
        return 0, 0, 0
    end
    return x / length, y / length, z / length
end


---The entity's matrix in the buffer the gizmo native reads
---@param entity integer
---@return table
local function makeEntityMatrix(entity)
    local f, r, u, a = GetEntityMatrix(entity)
    local view = dataView.ArrayBuffer(60)

    view:SetFloat32(0, r[1])
        :SetFloat32(4, r[2])
        :SetFloat32(8, r[3])
        :SetFloat32(12, 0)
        :SetFloat32(16, f[1])
        :SetFloat32(20, f[2])
        :SetFloat32(24, f[3])
        :SetFloat32(28, 0)
        :SetFloat32(32, u[1])
        :SetFloat32(36, u[2])
        :SetFloat32(40, u[3])
        :SetFloat32(44, 0)
        :SetFloat32(48, a[1])
        :SetFloat32(52, a[2])
        :SetFloat32(56, a[3])
        :SetFloat32(60, 1)

    return view
end

---@param matrixBuffer table
---@return vector3
local function getPositionFromMatrix(matrixBuffer)
    return vector3(matrixBuffer:GetFloat32(48), matrixBuffer:GetFloat32(52), matrixBuffer:GetFloat32(56))
end

---@param matrixBuffer table
---@return vector3 rotation pitch, roll, yaw in degrees
local function getRotationFromMatrix(matrixBuffer)
    local fx, fy, fz = normalize(matrixBuffer:GetFloat32(16), matrixBuffer:GetFloat32(20), matrixBuffer:GetFloat32(24))
    local _, _, rz = normalize(matrixBuffer:GetFloat32(0), matrixBuffer:GetFloat32(4), matrixBuffer:GetFloat32(8))
    local _, _, uz = normalize(matrixBuffer:GetFloat32(32), matrixBuffer:GetFloat32(36), matrixBuffer:GetFloat32(40))

    local pitch = math.deg(math.asin(math.max(-1.0, math.min(1.0, fz))))
    local roll = math.deg(math.atan(-rz, uz))
    local yaw = math.deg(math.atan(-fx, fy))

    return vector3(pitch, roll, yaw)
end

---Moves the entity to the matrix the gizmo changed
---@param entity integer
---@param matrixBuffer table
---@param entityType integer GetEntityType
local function applyEntityMatrix(entity, matrixBuffer, entityType)
    if entityType == 2 then
        local location = getPositionFromMatrix(matrixBuffer)
        local rotation = getRotationFromMatrix(matrixBuffer)

        SetEntityCoordsNoOffset(entity, location.x, location.y, location.z, false, false, false)
        SetEntityRotation(entity, rotation.x, rotation.y, rotation.z, 2, false)
    else
        local x1, y1, z1 = matrixBuffer:GetFloat32(16), matrixBuffer:GetFloat32(20), matrixBuffer:GetFloat32(24)
        local x2, y2, z2 = matrixBuffer:GetFloat32(0), matrixBuffer:GetFloat32(4), matrixBuffer:GetFloat32(8)
        local x3, y3, z3 = matrixBuffer:GetFloat32(32), matrixBuffer:GetFloat32(36), matrixBuffer:GetFloat32(40)
        local tx, ty, tz = matrixBuffer:GetFloat32(48), matrixBuffer:GetFloat32(52), matrixBuffer:GetFloat32(56)

        x1, y1, z1 = normalize(x1, y1, z1)
        x2, y2, z2 = normalize(x2, y2, z2)
        x3, y3, z3 = normalize(x3, y3, z3)

        SetEntityMatrix(entity,
            x1, y1, z1,
            x2, y2, z2,
            x3, y3, z3,
            tx, ty, tz
        )
    end
end

---@class GizmoData
---@field camera? table CreateFreeCam options for the gizmo camera (none when nil)
---@field disables? { drawOutline?: boolean, freezeEntityPosition?: boolean, entityCollision?: boolean, rotation?: boolean, snapToGround?: boolean }
---@field keys? table[] extra key help entries; one with a control is disabled for the game
---@field maxDistance? { xy: number, z: number } how far the entity may move from where it started
---@field customSnapGround? fun() replaces the snap to ground key

---@class GizmoResult
---@field handle integer
---@field success boolean? true: confirmed, false: cancelled (the entity went back)
---@field model integer
---@field position vector3
---@field rotation vector3

---Lets the player move and rotate an entity; blocks until they confirm or cancel
---@param handle integer
---@param gizmoData? GizmoData
---@return GizmoResult?
local function useGizmo(handle, gizmoData)
    if activeGizmo then return end

    gizmoData = gizmoData or {}
    local isPed = GetEntityType(handle) == 1
    local disables = gizmoData.disables

    local self = {
        Functions = {},
        handle = handle,
        success = nil,
        uiMode = false,
        disables = disables,

        startPosition = GetEntityCoords(handle),
        startRotation = GetEntityRotation(handle, 2),
        rotation = GetEntityRotation(handle, 2),
        entityType = GetEntityType(handle),
    }

    ---@param newMode? "Translate" | "Rotate"
    ---@param newRelativeMode? boolean
    self.Functions.updateKeyHelpMenuUi = function(newMode, newRelativeMode)
        lastMode = newMode or lastMode
        relativeMode = relativeMode == nil and relativeMode or (newRelativeMode or false)
        local isTranslate = lastMode == "Translate"
        local data
        if self.uiMode then
            data = {
                { icon = "mouseLeftClick",                   label = t("GIZMO_UI_DRAG") },
                { icon = "rKey",                             label = t("GIZMO_UI_SWAP_MODE") },
                { icon = "spaceKey",                         label = t("GIZMO_SNAP_TO_GROUND") },
                { icon = { "wKey", "aKey", "sKey", "dKey" }, label = t("GIZMO_CAMERA_MOVE") },
                { icon = "mouseRightClick",                  label = t("GIZMO_CAMERA_ROTATE") },
                { icon = "f11Key",                           label = t("GIZMO_TOGGLE_NATIVE_GIZMO") },
                { icon = "enterKey",                         label = t("GIZMO_DONE") },
                { icon = "escKey",                           label = t("GIZMO_CANCEL") },
            }
        else
            data = {
                { icon = isTranslate and "rKey" or "eKey",   label = isTranslate and t("GIZMO_ROTATE") or t("GIZMO_TRANSLATE") },
                { icon = "qKey",                             label = ("%s (%s)"):format(t("GIZMO_TOGGLE_RELATIVE"), relativeMode and t("GIZMO_RELATIVE") or t("GIZMO_WORLD")) },
                { icon = "spaceKey",                         label = t("GIZMO_SNAP_TO_GROUND") },
                { icon = { "wKey", "aKey", "sKey", "dKey" }, label = t("GIZMO_CAMERA_MOVE") },
                { icon = "mouseRightClick",                  label = t("GIZMO_CAMERA_ROTATE") },
                { icon = "f11Key",                           label = t("GIZMO_TOGGLE_UI_GIZMO") },
                { icon = "enterKey",                         label = t("GIZMO_DONE") },
                { icon = "escKey",                           label = t("GIZMO_CANCEL") },
            }
        end

        if disables?.snapToGround then
            for i = #data, 1, -1 do
                if data[i].icon == "spaceKey" then
                    table.remove(data, i)
                end
            end
        end

        if disables?.rotation then
            for i = #data, 1, -1 do
                local label = data[i].label
                if label == t("GIZMO_ROTATE") or label == t("GIZMO_UI_SWAP_MODE") then
                    table.remove(data, i)
                end
            end
        end

        if gizmoData.keys then
            for i = 1, #gizmoData.keys do
                local foundIndex = 0
                for x = 1, #data do
                    if data[x].icon == gizmoData.keys[i].icon then
                        foundIndex = x
                        break
                    end
                end
                if foundIndex ~= 0 then
                    data[foundIndex] = gizmoData.keys[i]
                else
                    data[#data + 1] = gizmoData.keys[i]
                end
            end
        end

        OpenKeyHelpMenu(data)
    end

    ---@param bool boolean true: confirmed, false: cancelled
    self.Functions.finishGizmo = function(bool)
        self.success = bool

        if self.uiMode then
            self.uiMode = false
            SendUiMessage("setGizmoEntity", { handle = nil })
            SetNuiFocus(false, false)
            SetNuiFocusKeepInput(false)
        end

        LeaveCursorMode()
        CloseKeyHelpMenu()

        if not disables?.drawOutline and not isPed then
            SetEntityDrawOutline(handle, false)
        end
        if not disables?.freezeEntityPosition then
            FreezeEntityPosition(handle, false)
        end
        if not disables?.entityCollision then
            SetEntityCollision(handle, true, true)
        end

        activeGizmo = nil
        if gizmoCam then
            gizmoCam.Function.Destroy(1000)
            gizmoCam = nil
        end
    end

    ---Puts the entity on the ground (rotation kept only around z)
    self.Functions.placeOnGroundProperly = function()
        if gizmoData.customSnapGround then
            gizmoData.customSnapGround()
        else
            self.rotation = vector3(0.0, 0.0, self.rotation.z)
            SetEntityRotation(handle, self.rotation.x, self.rotation.y, self.rotation.z, 2, false)

            if isPed then
                local entityCoord = GetEntityCoords(handle)
                local found, groundZ = GetGroundZFor_3dCoord(entityCoord.x, entityCoord.y, entityCoord.z, true)
                if found then
                    SetEntityCoordsNoOffset(handle, entityCoord.x, entityCoord.y, groundZ + 1, true, true, false)
                end
            elseif self.entityType == 2 then
                SetVehicleOnGroundProperly(handle)
            else
                PlaceObjectOnGroundProperly(handle)
            end
        end

        local entityNewCoord = GetEntityCoords(handle)
        self.startPosition = vector3(self.startPosition.x, self.startPosition.y, entityNewCoord.z)
        self.rotation = GetEntityRotation(handle, 2)

        if self.uiMode then
            self.Functions.syncUiEntity()
        end
    end

    ---Sends the entity's transform to the web gizmo
    self.Functions.syncUiEntity = function()
        SendUiMessage("setGizmoEntity", {
            handle = handle,
            position = GetEntityCoords(handle),
            rotation = GetEntityRotation(handle, 2),
            rotationOrder = 2,
            -- The web gizmo reads its own swap key, without this it would still show the rotate handles
            disableRotation = disables?.rotation and true or false,
        })
    end

    ---@param enable boolean
    self.Functions.setUiMode = function(enable)
        if self.success ~= nil then return end
        if enable == self.uiMode then return end
        self.uiMode = enable
        preferredUiMode = enable
        SendUiMessage("gizmoMode", { uiMode = enable })

        if enable then
            LeaveCursorMode()
            SetNuiFocus(true, true)
            SetNuiFocusKeepInput(true)
            self.Functions.syncUiEntity()
        else
            SendUiMessage("setGizmoEntity", { handle = nil })
            SetNuiFocus(false, false)
            SetNuiFocusKeepInput(false)
            EnterCursorMode()
        end

        self.Functions.updateKeyHelpMenuUi()
    end

    ---Switches between the native gizmo and the web one
    self.Functions.toggleUiMode = function()
        self.Functions.setUiMode(not self.uiMode)
    end

    ---Whether the position stays inside gizmoData.maxDistance of the start
    ---@param newPosition vector3
    ---@return boolean
    self.Functions.checkMaxDistance = function(newPosition)
        local maxDist = gizmoData.maxDistance
        if not maxDist then return true end

        local dx = newPosition.x - self.startPosition.x
        local dy = newPosition.y - self.startPosition.y
        if (dx * dx + dy * dy) > (maxDist.xy * maxDist.xy) then return false end

        if math.abs(newPosition.z - self.startPosition.z) > maxDist.z then return false end

        return true
    end

    -- Setup: freeze, collision, outline
    if not disables?.freezeEntityPosition then
        FreezeEntityPosition(handle, true)
    end
    if not disables?.entityCollision then
        SetEntityCollision(handle, false, false)
    end
    if not isPed and not disables?.drawOutline then
        SetEntityDrawOutline(handle, true)
        SetEntityDrawOutlineColor(54, 255, 159, 100)
    end

    -- Camera. Any CreateFreeCam option set on gizmoData.camera (speed,
    -- shiftMultiplier, sensitivity, fov, ...) is forwarded. Without camera.coords the
    -- gizmo places it relative to the entity; with camera.coords (+ heading/pitch) it
    -- starts exactly there so the view does not jump away from where the player looked.
    local cameraData = gizmoData.camera or {}
    local zOffset = cameraData.zOffset or 0.5
    local yOffset = cameraData.yOffset or 1.0
    local entityCoords = GetEntityCoords(handle) + vector3(0.0, 0.0, zOffset)
    local entityForward = GetEntityForwardVector(handle)

    local camOptions = {}
    for key, value in pairs(cameraData) do
        camOptions[key] = value
    end
    if cameraData.coords then
        camOptions.heading = cameraData.heading or 0.0
        camOptions.pitch = cameraData.pitch or 0.0
        camOptions.transitionTime = cameraData.transitionTime or 0
        camOptions.transition = cameraData.transition == true
    else
        camOptions.coords = entityCoords + (entityForward * yOffset)
        camOptions.heading = GetEntityHeading(handle) + 180.0
        camOptions.transitionTime = cameraData.transitionTime or 500
    end
    camOptions.maxDistance = cameraData.maxDistance or (gizmoData.maxDistance and math.max(gizmoData.maxDistance.xy, gizmoData.maxDistance.z) + 10.0 or nil)

    gizmoCam = CreateFreeCam(camOptions)

    EnterCursorMode()
    self.Functions.updateKeyHelpMenuUi(nil, nil)
    activeGizmo = self

    if preferredUiMode then
        self.Functions.setUiMode(true)
    end

    local prevPosition = GetEntityCoords(handle)
    local isPedHandle = handle == cache.ped

    -- Main loop
    while self.success == nil do
        Wait(0)

        if not DoesEntityExist(handle) then
            self.Functions.finishGizmo(false)
            break
        end

        if self.uiMode then
            SendUiMessage("setGizmoCamera", {
                position = GetFinalRenderedCamCoord(),
                rotation = GetFinalRenderedCamRot(2),
            })
        else
            local matrixBuffer = makeEntityMatrix(handle)
            local changed = Citizen.InvokeNative(0xEB2EDCA2, matrixBuffer:Buffer(), 'Editor1', Citizen.ReturnResultAnyway())

            if changed then
                local newPos = getPositionFromMatrix(matrixBuffer)

                if self.Functions.checkMaxDistance(newPos) then
                    applyEntityMatrix(handle, matrixBuffer, self.entityType)
                    self.rotation = GetEntityRotation(handle, 2)
                    prevPosition = GetEntityCoords(handle)
                else
                    SetEntityCoordsNoOffset(handle, prevPosition.x, prevPosition.y, prevPosition.z, isPed, isPed, false)
                    SetEntityRotation(handle, self.rotation.x, self.rotation.y, self.rotation.z, 2, false)
                end
            end
        end

        DisableControlAction(0, 24, true)
        DisableControlAction(0, 25, true)
        DisableControlAction(0, 140, true)
        DisableControlAction(0, 19, true)
        DisableControlAction(0, 191, true)
        DisableControlAction(0, 14, true)
        DisableControlAction(0, 15, true)
        DisablePlayerFiring(cache.playerId, true)
        HudWeaponWheelIgnoreSelection()
        InvalidateIdleCam()
        InvalidateVehicleIdleCam()
        DisableFrontendThisFrame()

        if isPedHandle then
            DisableControlAction(0, 30, true)
            DisableControlAction(0, 31, true)
            DisableControlAction(0, 32, true)
            DisableControlAction(0, 33, true)
            DisableControlAction(0, 34, true)
            DisableControlAction(0, 35, true)
            DisableControlAction(0, 22, true)
        end

        -- Custom action keys: a gizmoData.keys entry with a `control` is disabled
        -- and, when released, fires its `onPress(handle)` callback.
        if gizmoData.keys then
            for i = 1, #gizmoData.keys do
                local customKey = gizmoData.keys[i]
                if customKey.control then
                    DisableControlAction(0, customKey.control, true)
                    if customKey.onPress and IsDisabledControlJustReleased(0, customKey.control) then
                        customKey.onPress(handle)
                    end
                end
                -- A merged help row can cover multiple controls (one label, many keys)
                if customKey.controls then
                    for x = 1, #customKey.controls do
                        DisableControlAction(0, customKey.controls[x], true)
                    end
                end
            end
        end

        if IsDisabledControlJustReleased(0, 191) then
            self.Functions.finishGizmo(true)
        elseif IsDisabledControlJustReleased(0, 200) then
            SetEntityCoordsNoOffset(handle, self.startPosition.x, self.startPosition.y, self.startPosition.z, isPed, isPed, false)
            SetEntityRotation(handle, self.startRotation.x, self.startRotation.y, self.startRotation.z, 2, false)
            self.Functions.finishGizmo(false)
        elseif not disables?.snapToGround and IsDisabledControlJustReleased(0, 22) then
            self.Functions.placeOnGroundProperly()
        end
    end

    return {
        handle = handle,
        success = self.success,
        model = GetEntityModel(handle),
        position = GetEntityCoords(handle),
        rotation = self.rotation
    }
end

Export("UseGizmo", useGizmo)
Export("FinishGizmo", function(bool)
    if not activeGizmo or activeGizmo.session then return end
    activeGizmo.Functions.finishGizmo(bool)
end)

-- A gizmo that does not block: drawn on one entity every frame until stopped, moving it while the player drags a
-- handle. The caller owns the camera, the cursor and every other key (a scene editor picks things between drags).
-- Always the native gizmo: the web one takes NUI focus and world clicks would never reach the caller. The
-- translate / rotate / local keybinds above work on it because it is the active gizmo.
---@param handle number|nil entity the gizmo starts on (nil = drawn nowhere until a target is set)
---@return boolean started false while another gizmo runs
local function startGizmoSession(handle)
    if activeGizmo then return false end
    local session = { session = true, handle = handle, owner = GetInvokingResource(), Functions = {} }
    session.Functions.updateKeyHelpMenuUi = function(newMode) lastMode = newMode or lastMode end
    session.Functions.toggleUiMode = function() end
    activeGizmo = session
    EnterCursorMode()
    CreateThread(function()
        while activeGizmo == session do
            local target = session.handle
            if target and DoesEntityExist(target) then
                local matrixBuffer = makeEntityMatrix(target)
                if Citizen.InvokeNative(0xEB2EDCA2, matrixBuffer:Buffer(), 'Editor1', Citizen.ReturnResultAnyway()) then
                    applyEntityMatrix(target, matrixBuffer, GetEntityType(target))
                end
            end
            Wait(0)
        end
    end)
    return true
end

Export("StartGizmoSession", startGizmoSession)
---@param handle number|nil nil hides the gizmo, the session stays
Export("SetGizmoSessionTarget", function(handle)
    if activeGizmo and activeGizmo.session then activeGizmo.handle = handle end
end)
Export("StopGizmoSession", function()
    if not activeGizmo or not activeGizmo.session then return end
    activeGizmo = nil
    LeaveCursorMode()
end)
---@return "Translate"|"Rotate"
Export("GetGizmoMode", function() return lastMode end)

-- a session whose resource stopped mid edit would block every later gizmo on this client
AddEventHandler("onResourceStop", function(resource)
    if activeGizmo and activeGizmo.session and activeGizmo.owner == resource then
        activeGizmo = nil
        LeaveCursorMode()
    end
end)

-- The UI keeps the preferred gizmo mode in localStorage and pushes it on load,
-- so the choice survives even when the player fully closes the game.
RegisterNUICallback("gizmoSetPreferredMode", function(data, cb)
    cb("ok")
    if not data or data.uiMode == nil then return end
    preferredUiMode = data.uiMode and true or false
end)

-- The web (three.js) gizmo reports the new transform of the entity while in UI mode.
RegisterNUICallback("gizmoMoveEntity", function(data, cb)
    cb("ok")

    local self = activeGizmo
    if not self or not self.uiMode then return end

    local handle = self.handle
    if not DoesEntityExist(handle) or not data.position or not data.rotation then return end

    local newPos = vector3(data.position.x + 0.0, data.position.y + 0.0, data.position.z + 0.0)
    if not self.Functions.checkMaxDistance(newPos) then
        self.Functions.syncUiEntity()
        return
    end

    local isPed = GetEntityType(handle) == 1
    SetEntityCoordsNoOffset(handle, newPos.x, newPos.y, newPos.z, isPed, isPed, false)
    if not self.disables?.rotation then
        SetEntityRotation(handle, data.rotation.x + 0.0, data.rotation.y + 0.0, data.rotation.z + 0.0, 2, false)
    end
    self.rotation = GetEntityRotation(handle, 2)
end)

lib.addKeybind({
    name = '_gizmoSelect',
    description = t("GIZMO_SELECT_DESC"),
    defaultMapper = 'MOUSE_BUTTON',
    defaultKey = 'MOUSE_LEFT',
    onPressed = function()
        if not activeGizmo then return end
        ExecuteCommand('+gizmoSelect')
    end,
    onReleased = function()
        ExecuteCommand('-gizmoSelect')
    end
})

lib.addKeybind({
    name = '_gizmoTranslation',
    description = t("GIZMO_TRANSLATE_DESC"),
    defaultKey = configCore.gizmoKeys.translate,
    onPressed = function()
        if not activeGizmo then return end
        activeGizmo.Functions.updateKeyHelpMenuUi("Translate")
        ExecuteCommand('+gizmoTranslation')
    end,
    onReleased = function()
        ExecuteCommand('-gizmoTranslation')
    end
})

lib.addKeybind({
    name = '_gizmoRotation',
    description = t("GIZMO_ROTATE_DESC"),
    defaultKey = configCore.gizmoKeys.rotate,
    onPressed = function()
        if not activeGizmo or activeGizmo.disables?.rotation then return end
        ExecuteCommand('+gizmoRotation')
        activeGizmo.Functions.updateKeyHelpMenuUi("Rotate")
    end,
    onReleased = function()
        ExecuteCommand('-gizmoRotation')
    end
})

lib.addKeybind({
    name = '_gizmoLocal',
    description = t("GIZMO_TOGGLE_RELATIVE_DESC"),
    defaultKey = configCore.gizmoKeys.toggleRelative,
    onPressed = function()
        if not activeGizmo then return end
        ExecuteCommand('+gizmoLocal')
    end,
    onReleased = function()
        ExecuteCommand('-gizmoLocal')
    end
})

lib.addKeybind({
    name = 'gizmoToggleUiMode',
    description = t("GIZMO_TOGGLE_UI_GIZMO_DESC"),
    defaultKey = configCore.gizmoKeys.toggleUiGizmo,
    onPressed = function()
        if not activeGizmo then return end
        activeGizmo.Functions.toggleUiMode()
    end
})
