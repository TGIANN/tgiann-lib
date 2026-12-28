-- Generic freecam point/polygon creator.
-- Polygon drawing/controls are adapted from the ox_lib zone creator (LGPL-3.0, https://github.com/overextended/ox_lib):
-- flat polygon on a base Z, wall/line display modes, live value readout — placement is done with the freecam raycast.
--
-- exports["tgiann-lib"]:StartZoneCreator(data) — blocking, returns the created value or nil on cancel
--   data.mode: "point" (vector3) | "point4" (vector4 with heading) | "polygon" ({ points, thickness }) | "points" ({ points } free point list)
--              | "points4" ({ points } free vector4 list: E places a point with the current heading, X deletes the aimed point, scroll rotates)
--   data.onChange: "points4" only, called with { points = vector4[], change = { type = "add"|"remove", index } }
--     after every place/delete (live sync while the creator stays open); change tells which single
--     point was affected so the caller can patch deltas instead of the whole list
--   data.value: preload for editing (vector3/vector4 or { points, thickness } / { points })
--   data.preview: { pedModel?, clonePlayer?, anim = {dict, name}?, scenario?, prop?, models?, vehicle?, headingOffset?, followCursor? } ghost preview at the cursor
--     (clonePlayer: the ghost is a copy of the player with their clothes, for a point where the player is put)
--     preview.followCursor: the ghost keeps following the cursor even after a point is placed (disables the gizmo)
--     Point modes with a plain preview (no standBack/standOnGround/scenario) also get G: transform
--     gizmo on the placed ghost, G/Enter accepts and writes the position + heading back to the point
--     preview.models: prop model list, left/right arrows cycle the ghost model; the selected
--     model is the second return value (preview.prop picks the starting entry when it is listed)
--     preview.viewLine: { pitch?, heading?, fov?, offset?, length? } draws a view direction line
--     (and fov cone edges) from the placed point; heading is a yaw offset added to the point
--     heading (CCTV lenses usually face -y, so 180). preview.viewLines maps model name ->
--     viewLine for per-model settings while cycling (offset is prop local: x right, y forward, z up)
--     preview.marker: "point" only, { type, color = { r, g, b, a }, size, bob?, faceCamera? } the real DrawMarker at the
--     point (no ghost entity); R / F lift it off the ground, the mouse wheel changes its size (Shift = faster). The
--     result is the ground point + that height, the second return value the size; an edited value starts with its
--     height above the ground
--   data.keyHelp: OpenKeyHelpMenu rows, or a function(state) -> rows for a live value readout
--     state: { mode, points, thickness, zCoord, heading, displayMode, gizmoAllowed }
--   data.title / data.description: heading + explanation shown above the key rows (what is being placed)
--   data.allowEmpty: "points" only, Enter also finishes with an empty list (the caller treats it as "none")
--   data.maxDistance: raycast distance (default 200.0)
--   data.camera: { coords, heading, pitch } start the creator freecam exactly there (no jump, no transition);
--     overrides the "look at the edited value" placement. Callers that run their own freecam pass its pose
--   data.keepCamera: true = the freecam is not destroyed on exit, the caller takes over from the same view
--   data.heightMode: "polygon" only, "center" (default, half below and half above the points, ox_lib style)
--     | "up" (the points are the floor, the height grows upward); only changes the preview, the result is the same
--   data.detectWater: the cursor also hits the water surface (sea/rivers), the nearer of
--     ground/water wins — aiming at water places on the surface instead of the seabed

local CONTROLS = {
    place = 38,     -- E
    delete = 73,    -- X
    left = 174,     -- Arrow Left
    right = 175,    -- Arrow Right
    up = 172,       -- Arrow Up
    down = 173,     -- Arrow Down
    zUp = 45,       -- R
    zDown = 23,     -- F
    display = 47,   -- G
    propMode = 74,  -- H
    confirm = 191,  -- Enter
    cancel = 194,   -- Backspace
    fast = 21,      -- Shift
}

local active = false
local invokingResource = nil ---@type string? Resource that started the creator, its restart also closes the creator

-- Remembered between sessions: repeated placements keep the last prop mode, heading and prop offsets
-- propOffsets is keyed by prop model hash, every prop model keeps its own saved offset
local lastSession = { propMode = false, heading = 0.0, propOffsets = {} }

-- Rotates a vector around the Z axis, used to store/apply prop offsets in the prop's local space
---@param v vector3
---@param headingDeg number
---@return vector3
local function rotateByHeading(v, headingDeg)
    local rad = math.rad(headingDeg)
    local cos, sin = math.cos(rad), math.sin(rad)
    return vector3(v.x * cos - v.y * sin, v.x * sin + v.y * cos, v.z)
end

---@param rot vector3
---@return vector3
local function rotationToDirection(rot)
    local z = math.rad(rot.z)
    local x = math.rad(rot.x)
    local cosX = math.abs(math.cos(x))
    return vector3(-math.sin(z) * cosX, math.cos(z) * cosX, math.sin(x))
end

-- Non blocking camera raycast: one probe is always in flight, the last finished hit is reused
-- between results, so there is no per frame await like lib.raycast.fromCamera
local raycast = { probe = nil, hitCoord = nil, hitEntity = nil }

---@param maxDistance number
---@param detectWater? boolean
---@return vector3? hitCoord
---@return number? hitEntity
local function updateCameraRaycast(maxDistance, detectWater)
    local camCoord = GetFinalRenderedCamCoord()
    local dir = rotationToDirection(GetFinalRenderedCamRot(2))
    local dest = camCoord + dir * maxDistance

    if raycast.probe then
        local status, hit, endCoords, _, entityHit = GetShapeTestResult(raycast.probe)
        if status == 2 then
            raycast.probe = nil
            raycast.hitCoord = hit == 1 and endCoords or nil
            raycast.hitEntity = hit == 1 and entityHit or nil
        end
    end
    if not raycast.probe then
        -- Flags without peds (499 = 511 - 4 - 8), otherwise the ghost ped catches the ray and chases the camera
        -- an async probe read on later frames: lib.raycast would wait for it and stall the drawing
        ---@diagnostic disable-next-line: ox/raycast
        raycast.probe = StartShapeTestLosProbe(camCoord.x, camCoord.y, camCoord.z, dest.x, dest.y, dest.z, 499, cache.ped, 4)
    end

    if detectWater then
        -- The LOS probe passes through water (hits the seabed), this synchronous probe catches the
        -- surface; when the water hit is nearer than the world hit the cursor lands on the water
        local waterHit, waterCoord = TestProbeAgainstAllWater(camCoord.x, camCoord.y, camCoord.z, dest.x, dest.y, dest.z, 28)
        if waterHit and (not raycast.hitCoord or #(waterCoord - camCoord) < #(raycast.hitCoord - camCoord)) then
            return waterCoord, nil
        end
    end

    return raycast.hitCoord, raycast.hitEntity
end

---@param coord vector3
---@param r number
---@param g number
---@param b number
---@param scale? number
local function drawPointMarker(coord, r, g, b, scale)
    scale = scale or 0.1
    DrawMarker(28, coord.x, coord.y, coord.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, scale, scale, scale, r, g, b, 180, false, false, 2, false, nil, nil, false)
end

-- ox_lib zone creator wall rectangle
---@param rec vector3[]
local function drawRectangle(rec)
    DrawPoly(rec[1].x, rec[1].y, rec[1].z, rec[2].x, rec[2].y, rec[2].z, rec[3].x, rec[3].y, rec[3].z, 255, 42, 24, 100)
    DrawPoly(rec[2].x, rec[2].y, rec[2].z, rec[1].x, rec[1].y, rec[1].z, rec[3].x, rec[3].y, rec[3].z, 255, 42, 24, 100)
    DrawPoly(rec[1].x, rec[1].y, rec[1].z, rec[4].x, rec[4].y, rec[4].z, rec[3].x, rec[3].y, rec[3].z, 255, 42, 24, 100)
    DrawPoly(rec[4].x, rec[4].y, rec[4].z, rec[1].x, rec[1].y, rec[1].z, rec[3].x, rec[3].y, rec[3].z, 255, 42, 24, 100)
end

-- ox_lib zone creator poly drawing: flat polygon on zCoord, top/bottom edges at ±height/2,
-- the raycast hit acts as the active (not yet placed) point connected to the ring
---@param points vector3[] Flat points (z = zCoord)
---@param hitCoord? vector3
---@param zCoord number
---@param height number
---@param drawWalls boolean
---@param upOnly? boolean height grows upward from the points instead of centred on them
---@return number? nearestIndex Nearest placed point to the raycast hit
local function drawPolygonPreview(points, hitCoord, zCoord, height, drawWalls, upOnly)
    -- Top and bottom edge offsets: centred on the points, or floor at the points and height upward
    local top = upOnly and vector3(0.0, 0.0, height) or vector3(0.0, 0.0, height / 2)
    local bottom = upOnly and vector3(0.0, 0.0, 0.0) or vector3(0.0, 0.0, height / 2)
    local activePoint = hitCoord and vector3(hitCoord.x, hitCoord.y, zCoord) or nil

    local nearestIndex, nearestDist
    if activePoint then
        for i = 1, #points do
            local dist = #(points[i] - activePoint)
            if not nearestDist or dist < nearestDist then
                nearestIndex, nearestDist = i, dist
            end
        end
        local activeA, activeB = activePoint + top, activePoint - bottom
        DrawLine(activeA.x, activeA.y, activeA.z, activeB.x, activeB.y, activeB.z, 255, 42, 24, 225)
    end

    for i = 1, #points do
        local point = points[i]
        local nextPoint = points[i + 1] or points[1]
        local a, b = point + top, point - bottom
        local c, d = nextPoint + top, nextPoint - bottom

        DrawLine(a.x, a.y, a.z, b.x, b.y, b.z, 255, 42, 24, 225)

        if i == #points and activePoint then
            -- The ring closes through the active cursor point (ox_lib behaviour)
            local activeA, activeB = activePoint + top, activePoint - bottom
            DrawLine(a.x, a.y, a.z, activeA.x, activeA.y, activeA.z, 255, 42, 24, 225)
            DrawLine(b.x, b.y, b.z, activeB.x, activeB.y, activeB.z, 255, 42, 24, 225)
            DrawLine(activeA.x, activeA.y, activeA.z, c.x, c.y, c.z, 255, 42, 24, 225)
            DrawLine(activeB.x, activeB.y, activeB.z, d.x, d.y, d.z, 255, 42, 24, 225)
            DrawLine(point.x, point.y, point.z, activePoint.x, activePoint.y, activePoint.z, 255, 42, 24, 225)
            DrawLine(activePoint.x, activePoint.y, activePoint.z, nextPoint.x, nextPoint.y, nextPoint.z, 255, 42, 24, 225)

            if drawWalls then
                drawRectangle({ a, b, activeB, activeA })
                drawRectangle({ activeA, activeB, d, c })
            end
        else
            DrawLine(a.x, a.y, a.z, c.x, c.y, c.z, 255, 42, 24, 225)
            DrawLine(b.x, b.y, b.z, d.x, d.y, d.z, 255, 42, 24, 225)
            DrawLine(point.x, point.y, point.z, nextPoint.x, nextPoint.y, nextPoint.z, 255, 42, 24, 225)

            if drawWalls then
                drawRectangle({ a, b, d, c })
            end
        end

        if i == nearestIndex then
            drawPointMarker(point, 255, 60, 60, 0.15)
        else
            drawPointMarker(point, 0, 255, 0)
        end
    end

    return nearestIndex
end

-- Free point list ("points" mode): every point keeps its own z, the point near the cursor is
-- highlighted and returned so X only deletes the one the admin is aiming at
---@param points vector3[]
---@param hitCoord? vector3
---@return number? nearestIndex Point close enough to the cursor to delete
local function drawPointsPreview(points, hitCoord)
    local nearestIndex, nearestDist
    if hitCoord then
        for i = 1, #points do
            local dist = #(points[i] - hitCoord)
            if dist <= 2.0 and (not nearestDist or dist < nearestDist) then
                nearestIndex, nearestDist = i, dist
            end
        end
    end
    for i = 1, #points do
        local point = points[i]
        DrawLine(point.x, point.y, point.z, point.x, point.y, point.z + 0.5, 255, 42, 24, 200)
        if i == nearestIndex then
            drawPointMarker(point, 255, 60, 60, 0.15)
        else
            drawPointMarker(point, 0, 255, 0)
        end
    end
    return nearestIndex
end

---@param coord vector3
---@param heading number
local function drawHeadingMarker(coord, heading)
    local rad = math.rad(heading)
    local dir = vector3(-math.sin(rad), math.cos(rad), 0.0)
    local tip = coord + dir * 0.8
    drawPointMarker(coord, 0, 255, 0, 0.15)
    DrawLine(coord.x, coord.y, coord.z + 0.1, tip.x, tip.y, tip.z + 0.1, 255, 200, 0, 255)
    DrawMarker(27, tip.x, tip.y, tip.z + 0.02, 0.0, 0.0, 0.0, 0.0, 0.0, heading, 0.25, 0.25, 0.25, 255, 200, 0, 160, false, false, 2, false, nil, nil, false)
end

-- Free vector4 list ("points4" mode): every placed point draws its heading arrow, the point
-- near the cursor is highlighted and returned so X only deletes the aimed one
---@param points vector3[]
---@param headings number[]
---@param hitCoord? vector3
---@return number? nearestIndex Point close enough to the cursor to delete
local function drawPoints4Preview(points, headings, hitCoord)
    local nearestIndex, nearestDist
    if hitCoord then
        for i = 1, #points do
            local dist = #(points[i] - hitCoord)
            if dist <= 2.0 and (not nearestDist or dist < nearestDist) then
                nearestIndex, nearestDist = i, dist
            end
        end
    end
    for i = 1, #points do
        drawHeadingMarker(points[i], headings[i] or 0.0)
        if i == nearestIndex then
            drawPointMarker(points[i], 255, 60, 60, 0.2)
        end
    end
    return nearestIndex
end

---@param model string|number
---@return number? hash nil when the model does not exist (bad admin input must not deadlock the load wait)
local function requestModel(model)
    local hash = type(model) == "string" and joaat(model) or model
    if not IsModelValid(hash) or not pcall(lib.requestModel, hash) then return nil end
    return hash
end

local ghost = nil

---@param preview table
---@param coord vector3
local function createGhost(preview, coord)
    local entity
    if preview.prop then
        local hash = requestModel(preview.prop)
        entity = hash and CreateObject(hash, coord.x, coord.y, coord.z, false, false, false)
    elseif preview.vehicle then
        local hash = requestModel(preview.vehicle)
        entity = hash and CreateVehicle(hash, coord.x, coord.y, coord.z, 0.0, false, false)
    elseif preview.clonePlayer then
        entity = ClonePed(cache.ped, false, false, true)
        if entity == 0 then entity = nil end
        if entity then
            SetEntityCoordsNoOffset(entity, coord.x, coord.y, coord.z, false, false, false)
            SetBlockingOfNonTemporaryEvents(entity, true)
        end
    else
        local hash = requestModel(preview.pedModel or joaat("mp_m_freemode_01"))
        entity = hash and CreatePed(4, hash, coord.x, coord.y, coord.z, 0.0, false, false)
        if entity then
            SetBlockingOfNonTemporaryEvents(entity, true)
        end
    end
    if not entity then return end
    -- the clone shares the player's model, which must stay loaded
    if not preview.clonePlayer then SetModelAsNoLongerNeeded(GetEntityModel(entity)) end
    SetEntityCollision(entity, false, false)
    SetEntityInvincible(entity, true)
    if not preview.scenario then
        -- Scenario ghosts stay unfrozen, the scenario itself pins them to the position
        FreezeEntityPosition(entity, true)
    end
    SetEntityAlpha(entity, preview.alpha or 160, false)
    ghost = { entity = entity, isPed = not preview.prop and not preview.vehicle, preview = preview }

    -- a wrong dict from the admin only leaves the ghost without its anim
    if preview.anim and not pcall(lib.requestAnimDict, preview.anim.dict) then preview.anim = nil end
end

---Deletes the preview entity
local function destroyGhost()
    if not ghost then return end
    if DoesEntityExist(ghost.entity) then
        if ghost.isPed then tgiLib.DeleteScenarioProps(ghost.entity) end
        DeleteEntity(ghost.entity)
    end
    ghost = nil
end

-- Follows the target point, restarts the pose after every reposition.
-- preview.offset is a local space offset (x right, y forward, z up) rotated by the heading,
-- so the ghost sits exactly where the real system will place the ped (chairs etc.)
---@param coord vector3
---@param heading number
local function updateGhost(coord, heading)
    if not ghost or not DoesEntityExist(ghost.entity) then return end
    local preview = ghost.preview
    heading = (heading + (preview.headingOffset or 0.0)) % 360

    if preview.offset then
        local rad = math.rad(heading)
        local sinH, cosH = math.sin(rad), math.cos(rad)
        coord = coord + vector3(
            preview.offset.x * cosH - preview.offset.y * sinH,
            preview.offset.x * sinH + preview.offset.y * cosH,
            preview.offset.z
        )
    end

    local moved = not ghost.lastCoord or #(ghost.lastCoord - coord) > 0.05 or ghost.lastHeading ~= heading
    if not moved then
        if ghost.isPed and preview.anim and not IsEntityPlayingAnim(ghost.entity, preview.anim.dict, preview.anim.name, 3) then
            TaskPlayAnim(ghost.entity, preview.anim.dict, preview.anim.name, 3.0, 3.0, -1, 1, 0.0, false, false, false)
        end
        return
    end
    ghost.lastCoord = coord
    ghost.lastHeading = heading

    if ghost.isPed and preview.scenario then
        -- Position based scenario, it teleports and pins the ghost onto the coord (sitting scenarios)
        tgiLib.DeleteScenarioProps(ghost.entity)
        ClearPedTasksImmediately(ghost.entity)
        TaskStartScenarioAtPosition(ghost.entity, preview.scenario, coord.x, coord.y, coord.z, heading, 0, true, true)
        return
    end

    -- NoOffset for peds too: SetEntityCoords lifts a ped ~1.0 above the given z, which the
    -- gizmo (writing with NoOffset) does not do, so the ghost jumped on every gizmo accept
    SetEntityCoordsNoOffset(ghost.entity, coord.x, coord.y, coord.z, false, false, false)
    SetEntityHeading(ghost.entity, heading)
    if ghost.isPed and preview.anim then
        TaskPlayAnim(ghost.entity, preview.anim.dict, preview.anim.name, 3.0, 3.0, -1, 1, 0.0, false, false, false)
    end
end

---@param data table
---@return vector3|vector4|{ points: vector3[], thickness: number }|nil
---@return string|number? selectedModel Ghost model in use when preview.models is given, the marker size with preview.marker
local function startZoneCreator(data)
    if active then return nil end
    active = true
    invokingResource = GetInvokingResource()

    local mode = data.mode or "point"
    local maxDistance = data.maxDistance or 200.0
    local points = {}
    local headings = {} ---@type number[] Per point headings ("points4" mode)
    local thickness = 4.0
    local heading = lastSession.heading
    local zCoord = nil ---@type number? Polygon base Z, set by the first placed point
    local drawWalls = true
    -- Prop mode: the cursor snaps to the prop under it, placement needs a prop.
    -- Only single point modes use it, in multi point modes it would block the ground raycast (X could not delete)
    local propModeAllowed = mode ~= "polygon" and mode ~= "points" and mode ~= "points4"
    local propMode = propModeAllowed and lastSession.propMode or false
    local lastPropCoord = nil ---@type vector3? Prop coord of the last placed point, used to save the offset
    local lastPropModel = nil ---@type number? Model hash of that prop, the offset is stored per model
    local lastPropHeading = 0.0 -- Heading of that prop, the offset/heading is stored relative to it
    -- Gizmo fine tune only works when the ghost sits exactly on the stored point (offset math is
    -- invertible); standBack/standOnGround/scenario ghosts drift from it, so they are excluded
    local marker = mode == "point" and data.preview and data.preview.marker or nil
    local markerHeight = 0.0 -- metres the marker floats above the placed ground point
    local markerSize = marker and (marker.size or 0.5) + 0.0 or 0.5
    local gizmoAllowed = propModeAllowed and data.preview ~= nil and not data.preview.marker
        and not data.preview.standBack and not data.preview.standOnGround and not data.preview.scenario
        and not data.preview.followCursor

    local modelList = data.preview and data.preview.models or nil
    if modelList and #modelList == 0 then modelList = nil end
    local modelIndex = 1
    if modelList then
        if data.preview.prop then
            for i = 1, #modelList do
                if modelList[i] == data.preview.prop then
                    modelIndex = i
                    break
                end
            end
        end
        data.preview.prop = modelList[modelIndex]
    end

    ---preview.standBack / preview.standOnGround only move the GHOST, the stored point stays on the marker
    ---(interactions turn the player towards the stored coord, so it must be the marked spot itself)
    local function getGhostTarget(target)
        local preview = ghost and ghost.preview or {}
        if preview.standBack then
            local dirHeading = mode == "point4" and heading or GetFinalRenderedCamRot(2).z
            local rad = math.rad(dirHeading)
            target = target - vector3(-math.sin(rad), math.cos(rad), 0.0) * preview.standBack
        end
        if preview.standOnGround then
            local found, groundZ = GetGroundZFor_3dCoord(target.x, target.y, target.z + 1.0, false)
            if found then target = vector3(target.x, target.y, groundZ) end
        end
        return target
    end

    -- Live sync hook of the points4 mode, fired after every place/delete
    ---@param change { type: "add"|"remove", index: number }
    local function firePointsChanged(change)
        if not data.onChange then return end
        local out = {}
        for i = 1, #points do
            out[i] = vector4(points[i].x, points[i].y, points[i].z, headings[i] or 0.0)
        end
        data.onChange({ points = out, change = change })
    end

    local value = data.value
    local camTarget = nil
    if value then
        if mode == "polygon" then
            thickness = value.thickness or 4.0
            local sourcePoints = value.points or {}
            if sourcePoints[1] then
                zCoord = sourcePoints[1].z
                local center = vector3(0.0, 0.0, 0.0)
                for i = 1, #sourcePoints do
                    points[i] = vector3(sourcePoints[i].x, sourcePoints[i].y, zCoord)
                    center = center + points[i]
                end
                camTarget = center / #sourcePoints
            end
        elseif mode == "points" then
            local sourcePoints = value.points or {}
            if sourcePoints[1] then
                local center = vector3(0.0, 0.0, 0.0)
                for i = 1, #sourcePoints do
                    points[i] = vector3(sourcePoints[i].x, sourcePoints[i].y, sourcePoints[i].z)
                    center = center + points[i]
                end
                camTarget = center / #sourcePoints
            end
        elseif mode == "points4" then
            local sourcePoints = value.points or {}
            if sourcePoints[1] then
                local center = vector3(0.0, 0.0, 0.0)
                for i = 1, #sourcePoints do
                    points[i] = vector3(sourcePoints[i].x, sourcePoints[i].y, sourcePoints[i].z)
                    headings[i] = sourcePoints[i].w or 0.0
                    center = center + points[i]
                end
                camTarget = center / #sourcePoints
            end
        elseif mode == "point4" then
            points[1] = vector3(value.x, value.y, value.z)
            heading = value.w or 0.0
            camTarget = points[1]
        elseif value.x then
            points[1] = vector3(value.x, value.y, value.z)
            camTarget = points[1]
            if marker then
                -- a lifted marker point: split it into the ground under it and its height
                local found, groundZ = GetGroundZFor_3dCoord(value.x + 0.0, value.y + 0.0, value.z + 0.1, false)
                local height = found and value.z - groundZ or 0.0
                if height > 0.0 and height <= 10.0 then
                    markerHeight = height
                    points[1] = vector3(value.x, value.y, groundZ)
                end
            end
        end
    end

    ---Shows the key help, title and description of the creator
    local function updateKeyHelp()
        if not data.keyHelp and not data.title and not data.description then return end
        local rows = data.keyHelp
        -- A function passed through a cross-resource export arrives as a callable table (funcref)
        local rowsType = type(rows)
        if rowsType == "function" or (rowsType == "table" and getmetatable(rows) ~= nil) then
            rows = rows({
                mode = mode,
                points = #points,
                thickness = thickness,
                zCoord = zCoord,
                heading = heading,
                drawWalls = drawWalls,
                propMode = propMode,
                gizmoAllowed = gizmoAllowed,
                height = marker and markerHeight or nil,
                size = marker and markerSize or nil,
                model = modelList and modelList[modelIndex] or nil,
                modelIndex = modelList and modelIndex or nil,
                modelCount = modelList and #modelList or nil,
            })
        end
        if data.title or data.description then
            local withText = {}
            if data.title then withText[#withText + 1] = { label = data.title, style = "title" } end
            if data.description then withText[#withText + 1] = { label = data.description, style = "hint" } end
            for i = 1, #(rows or {}) do withText[#withText + 1] = rows[i] end
            rows = withText
        end
        exports["tgiann-lib"]:OpenKeyHelpMenu(rows)
    end

    local freeCamData = {
        scroll = false, -- The scroll rotates the heading here, the freecam speed scroll must not react to it
        speed = 0.15,
        alwaysLook = true,
        enabledControls = {
            CONTROLS.place, CONTROLS.delete, CONTROLS.left, CONTROLS.right,
            CONTROLS.up, CONTROLS.down, CONTROLS.zUp, CONTROLS.zDown,
            CONTROLS.display, CONTROLS.propMode,
            CONTROLS.confirm, CONTROLS.cancel, CONTROLS.fast,
        },
    }

    -- When editing an existing value the camera starts above it, looking at it.
    -- Far away values (over 100m) keep the camera at the player, flying there would dump
    -- the admin into unloaded world when the stored coord is stale or belongs elsewhere
    if camTarget and #(camTarget - GetEntityCoords(cache.ped)) > 100.0 then
        camTarget = nil
    end
    if camTarget then
        -- 1.0 in front of the edited value (along its heading) and 0.5 above, looking back at it
        local rad = math.rad(mode == "point4" and heading or 0.0)
        local camPos = camTarget + vector3(-math.sin(rad), math.cos(rad), 0.0) + vector3(0.0, 0.0, 0.5)
        local dir = camTarget - camPos
        freeCamData.coords = camPos
        freeCamData.heading = math.deg(math.atan(-dir.x, dir.y))
        freeCamData.pitch = math.deg(math.atan(dir.z, math.sqrt(dir.x * dir.x + dir.y * dir.y)))
    end

    -- Caller view wins: continue from where its own camera was looking
    if data.camera and data.camera.coords then
        freeCamData.coords = data.camera.coords
        freeCamData.heading = data.camera.heading or 0.0
        freeCamData.pitch = data.camera.pitch or 0.0
        freeCamData.transition = false
    end

    exports["tgiann-lib"]:CreateFreeCam(freeCamData)
    updateKeyHelp()

    if data.preview and not data.preview.marker and mode ~= "polygon" and mode ~= "points" then
        createGhost(data.preview, points[1] or GetEntityCoords(cache.ped))
    end

    ---G on a placed ghost: blocking transform gizmo session, G (or Enter) accepts.
    ---The gizmo swaps the freecam for its own camera, so the creator cam is recreated
    ---where the gizmo left off; on accept the ghost transform is mapped back to the
    ---stored point by inverting the preview offset/headingOffset
    local function runGhostGizmo()
        if not ghost then return end
        while IsDisabledControlPressed(0, CONTROLS.display) do Wait(0) end

        -- No ground snap: the ghost sits on a preview offset (seat surface, lounger...),
        -- snapping a ped adds a fixed +1 and the offset can no longer be inverted
        local gizmoResult = exports["tgiann-lib"]:UseGizmo(ghost.entity, {
            disables = { freezeEntityPosition = true, entityCollision = true, snapToGround = true },
            keys = {
                {
                    icon = "gKey",
                    label = t("GIZMO_CLOSE"),
                    control = CONTROLS.display,
                    onPress = function()
                        exports["tgiann-lib"]:FinishGizmo(true)
                    end,
                },
            },
        })

        -- The destroy transition has barely started, the rendered cam is still on the gizmo
        -- position; recreating the freecam there without a transition keeps the view seamless
        local camPos = GetFinalRenderedCamCoord()
        local camRot = GetFinalRenderedCamRot(2)
        local reopenData = {}
        for key, val in pairs(freeCamData) do reopenData[key] = val end
        reopenData.coords = camPos
        reopenData.heading = camRot.z
        reopenData.pitch = camRot.x
        reopenData.transition = false
        exports["tgiann-lib"]:CreateFreeCam(reopenData)

        raycast.probe, raycast.hitCoord, raycast.hitEntity = nil, nil, nil

        if gizmoResult and gizmoResult.success then
            local preview = ghost.preview
            local ghostHeading = gizmoResult.rotation.z % 360
            local pos = gizmoResult.position
            if preview.offset then
                local rad = math.rad(ghostHeading)
                local sinH, cosH = math.sin(rad), math.cos(rad)
                pos = pos - vector3(
                    preview.offset.x * cosH - preview.offset.y * sinH,
                    preview.offset.x * sinH + preview.offset.y * cosH,
                    preview.offset.z
                )
            end
            points[1] = pos
            heading = (ghostHeading - (preview.headingOffset or 0.0)) % 360
        end
        -- Forces updateGhost to re-place and replay the pose on the next frame (also snaps
        -- the ghost upright again after a cancelled or pitched/rolled gizmo session)
        if ghost then ghost.lastCoord = nil end
    end

    local result = nil
    raycast.probe, raycast.hitCoord = nil, nil

    local outlinedEntity = nil ---@type number? Prop under the cursor, highlighted with a draw outline
    ---Outlines the prop under the cursor
    ---@param entity number?
    local function setOutline(entity)
        if outlinedEntity == entity then return end
        if outlinedEntity and DoesEntityExist(outlinedEntity) then
            SetEntityDrawOutline(outlinedEntity, false)
        end
        outlinedEntity = entity
        if entity then
            SetEntityDrawOutlineColor(0, 200, 255, 255)
            SetEntityDrawOutline(entity, true)
        end
    end

    while active do
        Wait(0)

        local rawHit, hitEntity = updateCameraRaycast(maxDistance, data.detectWater)
        local hitCoord = rawHit

        if propMode then
            -- Only props are valid targets, the cursor snaps to the prop coords
            if hitEntity and hitEntity > 0 and GetEntityType(hitEntity) == 3 then
                hitCoord = GetEntityCoords(hitEntity)
                setOutline(hitEntity)
            else
                hitCoord = nil
                setOutline(nil)
            end
        else
            setOutline(nil)
        end

        if hitCoord then
            if propMode then
                drawPointMarker(hitCoord, 0, 200, 255, 0.12)
            else
                drawPointMarker(hitCoord, 255, 255, 255)
            end
        elseif propMode and rawHit then
            drawPointMarker(rawHit, 255, 60, 60) -- No prop under the cursor
        end

        -- View direction line: where the placed value will "look" (camera style presets)
        local viewLine = nil
        if data.preview then
            if data.preview.viewLines then
                local currentModel = modelList and modelList[modelIndex] or data.preview.prop
                viewLine = currentModel and data.preview.viewLines[currentModel] or nil
            end
            viewLine = viewLine or data.preview.viewLine
        end

        local nearestIndex
        if mode == "polygon" then
            nearestIndex = drawPolygonPreview(points, hitCoord, zCoord or (hitCoord and hitCoord.z) or 0.0, thickness, drawWalls, data.heightMode == "up")
        elseif mode == "points" then
            nearestIndex = drawPointsPreview(points, hitCoord)
        elseif mode == "points4" then
            nearestIndex = drawPoints4Preview(points, headings, hitCoord)
        elseif points[1] then
            if mode == "point4" then
                -- With a view line the arrow shows the actual look direction, not the prop forward
                drawHeadingMarker(points[1], heading + (viewLine and (viewLine.heading or 0.0) or 0.0))
            else
                drawPointMarker(points[1], 0, 255, 0, 0.15)
            end
        end
        if marker then
            local base = points[1] or hitCoord
            if base then
                local c = marker.color or {}
                DrawMarker(marker.type or 2, base.x, base.y, base.z + markerHeight, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, markerSize, markerSize, markerSize,
                    c.r or 255, c.g or 255, c.b or 255, c.a or 100, marker.bob or false, marker.faceCamera or false, 2, false,
                    ---@diagnostic disable-next-line: param-type-mismatch
                    nil, nil, false)
            end
        end
        if viewLine then
            local target = points[1] or hitCoord
            if target then
                local base = target
                if viewLine.offset then
                    base = base + rotateByHeading(vector3(viewLine.offset.x, viewLine.offset.y, viewLine.offset.z), heading)
                end
                local radP = math.rad(viewLine.pitch or 0.0)
                local cosP, sinP = math.cos(radP), math.sin(radP)
                ---@param h number heading in degrees
                ---@return vector3
                local function dirAt(h)
                    local r = math.rad(h)
                    return vector3(-math.sin(r) * cosP, math.cos(r) * cosP, sinP)
                end
                local viewHeading = heading + (viewLine.heading or 0.0)
                local length = viewLine.length or 3.0
                local center = base + dirAt(viewHeading) * length
                DrawLine(base.x, base.y, base.z, center.x, center.y, center.z, 0, 200, 255, 220)
                if viewLine.fov then
                    local half = viewLine.fov / 2
                    local leftTip = base + dirAt(viewHeading - half) * length
                    local rightTip = base + dirAt(viewHeading + half) * length
                    DrawLine(base.x, base.y, base.z, leftTip.x, leftTip.y, leftTip.z, 0, 200, 255, 100)
                    DrawLine(base.x, base.y, base.z, rightTip.x, rightTip.y, rightTip.z, 0, 200, 255, 100)
                    DrawLine(leftTip.x, leftTip.y, leftTip.z, center.x, center.y, center.z, 0, 200, 255, 100)
                    DrawLine(center.x, center.y, center.z, rightTip.x, rightTip.y, rightTip.z, 0, 200, 255, 100)
                end
            end
        end

        if ghost then
            -- preview.showAfterPlace: the ghost only appears once a point is placed.
            -- In points4 (and with preview.followCursor) the ghost always previews the cursor
            local target
            if mode == "points4" then
                target = hitCoord
            elseif ghost.preview.followCursor then
                target = hitCoord or points[1]
            else
                target = ghost.preview.showAfterPlace and points[1] or (points[1] or hitCoord)
            end
            if target then
                if ghost.hidden then
                    ghost.hidden = false
                    SetEntityVisible(ghost.entity, true, false)
                    SetEntityAlpha(ghost.entity, ghost.preview.alpha or 160, false)
                end
                updateGhost(getGhostTarget(target), heading)
            elseif not ghost.hidden then
                ghost.hidden = true
                SetEntityVisible(ghost.entity, false, false)
            end
        end

        local changed = false

        if propModeAllowed and IsDisabledControlJustPressed(0, CONTROLS.propMode) then
            changed = true
            propMode = not propMode
        end

        if IsDisabledControlJustPressed(0, CONTROLS.place) and hitCoord then
            changed = true
            if mode == "polygon" then
                if not zCoord then zCoord = hitCoord.z end
                points[#points + 1] = vector3(hitCoord.x, hitCoord.y, zCoord)
            elseif mode == "points" then
                points[#points + 1] = hitCoord
            elseif mode == "points4" then
                points[#points + 1] = hitCoord
                headings[#points] = heading
                firePointsChanged({ type = "add", index = #points })
            elseif propMode and hitEntity then
                -- The saved offset/heading of this prop model applies in the prop's local space,
                -- so a rotated copy of the same prop gets the same relative placement
                lastPropCoord = hitCoord
                lastPropModel = GetEntityModel(hitEntity)
                lastPropHeading = GetEntityHeading(hitEntity)
                local saved = lastSession.propOffsets[lastPropModel]
                if saved and saved.offset then
                    points[1] = hitCoord + rotateByHeading(saved.offset, lastPropHeading)
                    if mode == "point4" and saved.headingOffset then
                        heading = (lastPropHeading + saved.headingOffset) % 360
                    end
                else
                    points[1] = hitCoord
                end
            else
                points[1] = hitCoord
            end
        end

        if mode == "polygon" then
            local step = IsDisabledControlPressed(0, CONTROLS.fast) and 2.5 or 0.5

            if IsDisabledControlJustPressed(0, CONTROLS.delete) and nearestIndex then
                changed = true
                table.remove(points, nearestIndex)
                if #points == 0 then zCoord = nil end
            end
            if IsDisabledControlJustPressed(0, CONTROLS.right) then
                changed = true
                thickness = thickness + step
            elseif IsDisabledControlJustPressed(0, CONTROLS.left) then
                changed = true
                thickness = math.max(0.5, thickness - step)
            end
            if zCoord then
                if IsDisabledControlJustPressed(0, CONTROLS.zUp) then
                    changed = true
                    zCoord = zCoord + step
                elseif IsDisabledControlJustPressed(0, CONTROLS.zDown) then
                    changed = true
                    zCoord = zCoord - step
                end
                if changed then
                    for i = 1, #points do
                        points[i] = vector3(points[i].x, points[i].y, zCoord)
                    end
                end
            end
            if IsDisabledControlJustPressed(0, CONTROLS.display) then
                changed = true
                drawWalls = not drawWalls
            end
        elseif mode == "points" then
            if IsDisabledControlJustPressed(0, CONTROLS.delete) and nearestIndex then
                changed = true
                table.remove(points, nearestIndex)
            end
        elseif mode == "points4" then
            if IsDisabledControlJustPressed(0, CONTROLS.delete) and nearestIndex then
                changed = true
                table.remove(points, nearestIndex)
                table.remove(headings, nearestIndex)
                firePointsChanged({ type = "remove", index = nearestIndex })
            end
            -- Scroll rotates the heading of the NEXT placement, the ghost shows it live
            local step = IsDisabledControlPressed(0, CONTROLS.fast) and 15.0 or 5.0
            if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 241) then
                changed = true
                heading = (heading + step) % 360
            elseif IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 242) then
                changed = true
                heading = (heading - step) % 360
            end
        else
            local fast = IsDisabledControlPressed(0, CONTROLS.fast)

            if gizmoAllowed and ghost and points[1] and IsDisabledControlJustPressed(0, CONTROLS.display) then
                changed = true
                runGhostGizmo()
            end

            if marker then
                local step = fast and 0.25 or 0.05
                if IsDisabledControlJustPressed(0, CONTROLS.zUp) then
                    changed = true
                    markerHeight = math.min(10.0, markerHeight + step)
                elseif IsDisabledControlJustPressed(0, CONTROLS.zDown) then
                    changed = true
                    markerHeight = math.max(0.0, markerHeight - step)
                end
                local sizeStep = fast and 0.5 or 0.1
                if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 241) then
                    changed = true
                    markerSize = math.min(5.0, markerSize + sizeStep)
                elseif IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 242) then
                    changed = true
                    markerSize = math.max(0.1, markerSize - sizeStep)
                end
            end

            if mode == "point4" then
                -- Scroll rotates the heading, also before a point is placed (the ghost shows it live)
                local step = fast and 15.0 or 5.0
                if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 241) then
                    changed = true
                    heading = (heading + step) % 360
                elseif IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 242) then
                    changed = true
                    heading = (heading - step) % 360
                end
            end

            -- Left/right cycles the ghost model when a model list is given (the arrows are
            -- taken from the sideways nudge, up/down height nudge keeps working)
            if modelList and #modelList > 1 then
                local dir = 0
                if IsDisabledControlJustPressed(0, CONTROLS.right) then
                    dir = 1
                elseif IsDisabledControlJustPressed(0, CONTROLS.left) then
                    dir = -1
                end
                if dir ~= 0 then
                    changed = true
                    modelIndex = (modelIndex - 1 + dir) % #modelList + 1
                    data.preview.prop = modelList[modelIndex]
                    local wasHidden = ghost and ghost.hidden
                    destroyGhost()
                    createGhost(data.preview, points[1] or GetEntityCoords(cache.ped))
                    if ghost and wasHidden then
                        ghost.hidden = true
                        SetEntityVisible(ghost.entity, false, false)
                    end
                end
            end

            -- Fine tune offsets, only in prop mode: up/down arrows for height, left/right sideways
            if propMode and points[1] then
                local nudge = fast and 0.25 or 0.05
                local moveVec = nil

                if IsDisabledControlJustPressed(0, CONTROLS.up) then
                    moveVec = vector3(0.0, 0.0, nudge)
                elseif IsDisabledControlJustPressed(0, CONTROLS.down) then
                    moveVec = vector3(0.0, 0.0, -nudge)
                elseif not modelList then
                    -- With a model list the left/right arrows cycle the model instead
                    local dir = 0
                    if IsDisabledControlJustPressed(0, CONTROLS.right) then
                        dir = 1
                    elseif IsDisabledControlJustPressed(0, CONTROLS.left) then
                        dir = -1
                    end
                    if dir ~= 0 then
                        local camZ = math.rad(GetFinalRenderedCamRot(2).z)
                        moveVec = vector3(math.cos(camZ), math.sin(camZ), 0.0) * (nudge * dir)
                    end
                end

                if moveVec then
                    changed = true
                    points[1] = points[1] + moveVec
                end
            end
        end

        if changed then
            updateKeyHelp()
        end

        if IsDisabledControlJustPressed(0, CONTROLS.confirm) then
            if mode == "polygon" then
                if #points >= 3 then
                    result = { points = points, thickness = thickness }
                    active = false
                end
            elseif mode == "points" then
                if #points >= 1 or data.allowEmpty then
                    result = { points = points }
                    active = false
                end
            elseif mode == "points4" then
                -- The list may be live synced through onChange, leaving with an empty list is valid
                lastSession.heading = heading
                local out = {}
                for i = 1, #points do
                    out[i] = vector4(points[i].x, points[i].y, points[i].z, headings[i] or 0.0)
                end
                result = { points = out }
                active = false
            elseif points[1] then
                lastSession.propMode = propMode
                if mode == "point4" then
                    lastSession.heading = heading
                end
                if propMode and lastPropCoord and lastPropModel then
                    lastSession.propOffsets[lastPropModel] = {
                        offset = rotateByHeading(points[1] - lastPropCoord, -lastPropHeading),
                        headingOffset = mode == "point4" and (heading - lastPropHeading) % 360 or nil,
                    }
                end
                if mode == "point4" then
                    result = vector4(points[1].x, points[1].y, points[1].z, heading)
                else
                    result = points[1] + vector3(0.0, 0.0, markerHeight)
                end
                active = false
            end
        elseif IsDisabledControlJustPressed(0, CONTROLS.cancel) then
            active = false
        end
    end

    setOutline(nil)
    destroyGhost()
    if not data.keepCamera then
        exports["tgiann-lib"]:DestroyFreeCam(500)
    end
    exports["tgiann-lib"]:CloseKeyHelpMenu()
    -- second value: the ghost model picked from preview.models, or the size of preview.marker
    if marker then return result, result and math.floor(markerSize * 100 + 0.5) / 100 or nil end
    return result, modelList and modelList[modelIndex] or nil
end

Export("StartZoneCreator", startZoneCreator)

AddEventHandler('onResourceStop', function(resourceName)
    if not active then return end
    if cache.resource == resourceName then
        active = false
        destroyGhost()
    elseif invokingResource == resourceName then
        -- The caller restarted mid-session, ending the loop runs the normal cleanup
        -- (ghost, freecam, key help) instead of leaving the freecam stuck open.
        -- An open ghost gizmo blocks the loop, so it is cancelled too
        active = false
        exports["tgiann-lib"]:FinishGizmo(false)
    end
end)
