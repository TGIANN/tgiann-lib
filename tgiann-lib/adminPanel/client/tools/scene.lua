-- tgiann-lib admin lib: a scene of many things edited where it stands. A free camera with the mouse cursor: a click
-- picks a thing, Ctrl+click adds / removes one, dragging over empty space picks by box; the gizmo moves what is
-- picked (a group turns around its centre); Shift held when a drag starts leaves a copy behind. Copy / paste, add
-- from a catalog, delete, undo / redo, put on the ground. Everything is a local preview: Enter returns the list,
-- the tool saves nothing. The screen (toolbar, selection panel, lists, hints) is drawn by core's NUI
-- (client/adminPanel/sceneEditor.lua): the mouse works on it while the game keeps every key, and a click on the
-- screen never reaches the world.
local Tools = AdminPanel.Tools
local Core = exports["tgiann-lib"]

local PED_Z <const> = 1.0            -- a ped's root stands this high over its feet
local PICK_MIN_RADIUS <const> = 0.6  -- small props and point handles stay clickable
local MARKER_SIZE <const> = 0.45
local UNDO_MAX <const> = 60
local BOX_MIN <const> = 0.012        -- cursor travel (share of the screen) that turns a click into a box
local GIZMO_KEEP <const> = 0.06      -- a click this close to the gizmo on screen that hits nothing keeps the pick
local RAY_LENGTH <const> = 500.0
local ROTATE_STEP <const> = 15.0
local ROTATE_FINE <const> = 1.0
local DISCARD_MS <const> = 3000
local ACCENT <const> = { 54, 255, 159 }
local LABEL_DISTANCE <const> = 40.0
local MAP_PICK_RANGE <const> = 150.0 -- map objects the box search looks at, from the camera
local MAP_PICK_PAD <const> = 0.25    -- a thin pole is this much wider to the cursor
local MAP_PICK_EVERY <const> = 4     -- frames between box searches while hovering
local MAP_PICK_POOL_MS <const> = 500 -- the objects near the camera are gathered again after this long
local AXES <const> = { "x", "y", "z" }
local TYPING_GUARD_MS <const> = 300  -- Enter / Esc that closed a text box do not also save or cancel the editor
local UI_EVENT <const> = "tgiann-lib:sceneEditor:ui"

local KEY <const> = {
    CLICK = 24, LOOK = 25, SHIFT = 21, CTRL = 36, DELETE = 178, ADD = 23, GROUND = 47,
    C = 26, V = 0, Z = 20, Y = 246, WHEEL_UP = 241, WHEEL_DOWN = 242,
}

---@class SceneEditorItem
---@field kind "prop"|"ped"|"vehicle"
---@field model string|integer
---@field pos vector3 props and vehicles: entity origin; peds: feet
---@field rot vector3 degrees, rotation order 2 (a ped keeps only its heading)
---@field data? table the script's own fields, copied with the item
---@field marker? integer[] { r, g, b }: a point handle drawn as a sphere, not a model (closure ends, zone centres)
---@field label? string text drawn over a marker
---@field locked? boolean picked and removed only: no gizmo, no copy
---@field noCopy? boolean
---@field group? string items of one group are copied and removed together (both ends of a line)
---@field entity? integer the preview, set by the editor
---@field selected? boolean only in an undo snapshot

---@class SceneEditorTemplate : SceneEditorItem
---@field off vector3 x / y from the placing point, z over the ground
---@field ground? boolean z comes from the model: its lowest point on the ground

---@class SceneEditorKey a tool of the script: a toolbar button (or a button of the selection panel) and its key
---@field icon string icon name of the admin UI (src/admin/icons.ts)
---@field label string|fun(api: SceneEditorApi): string
---@field key? string the shortcut as shown on the button ("K", "Insert")
---@field control? integer the shortcut's control
---@field ctrl? boolean the shortcut needs Ctrl held
---@field place? "toolbar"|"selection" default toolbar; selection: shown in the panel while things are picked
---@field when? fun(api: SceneEditorApi): boolean usable only while true (toolbar: dimmed, selection: hidden)
---@field active? fun(api: SceneEditorApi): boolean drawn as switched on (a layer shown)
---@field onPress? fun(api: SceneEditorApi)

---@class SceneEditorField a setting of the picked things in the selection panel
---@field id string
---@field type "select"|"toggle"|"slider"|"info"
---@field label string
---@field value? any
---@field options? { label: string, value: any }[] select
---@field min? number slider
---@field max? number slider
---@field step? number slider
---@field unit? string slider ("m")

---@class SceneEditorPanel
---@field title? string default "{n} picked"
---@field fields? SceneEditorField[]

---@class SceneEditorCatalogEntry
---@field label string
---@field kind "prop"|"ped"|"vehicle"
---@field model string
---@field data? table

---@class SceneEditorOptions
---@field items SceneEditorItem[]
---@field origin vector3 the camera stays within maxDistance of it
---@field camera? { coords: vector3, heading: number, pitch: number }
---@field maxDistance? number default 300
---@field maxItems? integer default 500
---@field catalog? { label: string, items: SceneEditorCatalogEntry[] }[]
---@field customModel? boolean the catalog also asks for a typed model name
---@field keys? SceneEditorKey[]
---@field properties? fun(api: SceneEditorApi, picked: SceneEditorItem[]): SceneEditorPanel|nil the selection panel's fields
---@field onProperty? fun(api: SceneEditorApi, picked: SceneEditorItem[], id: string, value: any) a field changed (undo is marked)
---@field onFrame? fun(api: SceneEditorApi) every frame: draw the script's layers
---@field onSpawn? fun(item: SceneEditorItem, entity: integer) a preview was made (play a pose, hide a map object)
---@field onDespawn? fun(item: SceneEditorItem) a preview goes (undo what onSpawn did outside the entity)

---@class SceneEditorApi
local api = {}

local opts ---@type SceneEditorOptions
local items ---@type SceneEditorItem[]
local selected ---@type table<SceneEditorItem, true>
local undoStack, redoStack, clipboard
local dirty, discardUntil
local pivot, group ---@type integer|nil, table|nil
local target, lastTargetPos, lastTargetRot
local sessionLang ---@type table<string, string> core texts, read once per editor session
local inSub = false -- a sub mode (pick, place, a script key) runs
local uiDirty -- the screen shows an old state
local overUi = false -- the cursor is over the toolbar or a panel: the world gets no click, hover or wheel
local typingGuard = 0 -- GetGameTimer until Enter / Esc count again after a text box closed
local queue = {} ---@type { name: string, value: any }[] toolbar clicks, run by the main loop
local backRequested = false -- the hint's back button (or the active tool clicked again) ends the sub mode
local answers = {} ---@type table<integer, { value: any }>
local requestId = 0
local hintDirty = false -- only the hint line changed: sent alone
local quietFrame = -1 -- the frame a sub mode ended in: its Esc / Enter must not reach the main loop as well
local hookFailed = false -- a script hook (onFrame, properties, key labels) threw: printed once
local hint ---@type { keys: string[], label: string }[]|nil a sub mode's hint line
local activeTool ---@type string|nil the tool whose sub mode runs
local lastState ---@type string|nil
local gizmoShown ---@type integer|nil
local groupCounter = 0
local dimsCache = {}

---@param text string
---@return string
local function fmt(text, ...)
    local args = { ... }
    return (text:gsub("{(%d+)}", function(i)
        local v = args[tonumber(i) --[[@as integer]] + 1] -- `i` matched digits
        return v ~= nil and tostring(v) or ""
    end))
end

---@param model string|integer
---@return integer
local function hashOf(model)
    return type(model) == "number" and model or joaat(model)
end

---@param hash integer
---@return { min: vector3, max: vector3, center: vector3, radius: number }
local function dims(hash)
    local d = dimsCache[hash]
    if d then return d end
    local min, max = GetModelDimensions(hash)
    local size = max - min
    d = { min = min, max = max, center = (min + max) / 2, radius = math.max(math.max(size.x, size.y, size.z) * 0.55, PICK_MIN_RADIUS) }
    dimsCache[hash] = d
    return d
end

---@param v vector3
---@param deg number
---@return vector3
local function rotateZ(v, deg)
    local r = math.rad(deg)
    local c, s = math.cos(r), math.sin(r)
    return vector3(v.x * c - v.y * s, v.x * s + v.y * c, v.z)
end

---Ray from the rendered camera through a screen point (0-1)
---@param x number
---@param y number
---@return vector3 origin
---@return vector3 direction
local function screenRay(x, y)
    local camCoords = GetFinalRenderedCamCoord()
    local camRot = GetFinalRenderedCamRot(2)
    local w, h = GetActualScreenResolution()
    local aspect = h > 0 and w / h or 16 / 9
    local tanHalf = math.tan(math.rad(GetFinalRenderedCamFov() * 0.5))
    local sx, sy = (x * 2.0 - 1.0) * aspect * tanHalf, -(y * 2.0 - 1.0) * tanHalf
    local rx, rz = math.rad(camRot.x), math.rad(camRot.z)
    local cp, sp, cy, syw = math.cos(rx), math.sin(rx), math.cos(rz), math.sin(rz)
    local dir = vector3(-syw * cp + cy * sx + syw * sp * sy, cy * cp + syw * sx - cy * sp * sy, sp + cp * sy)
    return camCoords, dir / #dir
end

---@return number, number
local function cursor()
    return GetDisabledControlNormal(0, 239), GetDisabledControlNormal(0, 240)
end

---Ground under a screen point (map collision only: previews never get in the way)
---@param x number
---@param y number
---@return vector3|nil
local function groundAt(x, y)
    local o, d = screenRay(x, y)
    local to = o + d * RAY_LENGTH
    local _, hit, coords = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(o.x, o.y, o.z, to.x, to.y, to.z, 1, 0, 7))
    if hit and hit ~= 0 then return coords end
    return nil
end

---@param x number
---@param y number
---@param z number start height (the ray goes down from 10 m over it)
---@return number
local function groundZ(x, y, z)
    local found, gz = GetGroundZFor_3dCoord(x + 0.0, y + 0.0, z + 10.0, false)
    return found and gz or z
end

---@param item SceneEditorItem
---@return boolean
local function isPed(item)
    return item.kind == "ped" and not item.marker
end

---@param item SceneEditorItem
---@param ghost boolean|nil half transparent placing preview
---@return integer|nil
local function makeEntity(item, ghost)
    local hash = item.marker and Tools.HELPER_MODEL or hashOf(item.model)
    if not IsModelInCdimage(hash) or not pcall(lib.requestModel, hash, 10000) then return nil end
    local p, r = item.pos, item.rot
    local e
    if isPed(item) then
        e = CreatePed(4, hash, p.x, p.y, p.z + PED_Z, r.z, false, false)
        SetBlockingOfNonTemporaryEvents(e, true)
        SetPedCanRagdoll(e, false)
    elseif item.kind == "vehicle" and not item.marker then
        e = CreateVehicle(hash, p.x, p.y, p.z, r.z, false, false)
        SetVehicleDoorsLocked(e, 2)
    else
        e = CreateObjectNoOffset(hash, p.x, p.y, p.z, false, false, false)
    end
    SetModelAsNoLongerNeeded(hash)
    if not e or e == 0 then return nil end
    if not isPed(item) then SetEntityRotation(e, r.x, r.y, r.z, 2, false) end
    SetEntityInvincible(e, true)
    FreezeEntityPosition(e, true)
    SetEntityCollision(e, false, false)
    if item.marker then SetEntityVisible(e, false, false) end
    if ghost then SetEntityAlpha(e, 150, false) end
    return e
end

---@param item SceneEditorItem
local function readTransform(item)
    local e = item.entity
    if not e or not DoesEntityExist(e) then return end
    local c = GetEntityCoords(e)
    item.pos = isPed(item) and c - vector3(0.0, 0.0, PED_Z) or c
    item.rot = GetEntityRotation(e, 2)
end

---@param item SceneEditorItem
---@param pos vector3
---@param rot vector3
local function writeTransform(item, pos, rot)
    item.pos, item.rot = pos, rot
    local e = item.entity
    if not e then return end
    local ped = isPed(item)
    SetEntityCoordsNoOffset(e, pos.x, pos.y, pos.z + (ped and PED_Z or 0.0), false, false, false)
    if ped then SetEntityHeading(e, rot.z) else SetEntityRotation(e, rot.x, rot.y, rot.z, 2, false) end
end

---@param item SceneEditorItem
---@param on boolean
local function outline(item, on)
    if item.entity and not item.marker and item.kind ~= "ped" then SetEntityDrawOutline(item.entity, on) end
end

---@param item SceneEditorItem
---@return SceneEditorItem
local function copyOf(item)
    return {
        kind = item.kind, model = item.model, pos = item.pos, rot = item.rot,
        data = item.data and lib.table.deepclone(item.data) or nil,
        marker = item.marker, label = item.label, locked = item.locked, noCopy = item.noCopy, group = item.group,
    }
end

---@return string
local function newGroup()
    groupCounter += 1
    return ("g%d_%d"):format(GetGameTimer(), groupCounter)
end

---@param item SceneEditorItem
local function despawn(item)
    if opts.onDespawn then opts.onDespawn(item) end
    if item.entity and DoesEntityExist(item.entity) then DeleteEntity(item.entity) end
    item.entity = nil
end

---Deletes the group pivot
local function clearPivot()
    if pivot and DoesEntityExist(pivot) then DeleteEntity(pivot) end
    pivot, group = nil, nil
end

---@return SceneEditorItem[]
local function selectionList()
    local list = {}
    for i = 1, #items do
        if selected[items[i]] then list[#list + 1] = items[i] end
    end
    return list
end

---The entity the gizmo moves (nil: none)
---@param entity integer?
local function setTarget(entity)
    target = entity
    lastTargetPos = entity and GetEntityCoords(entity) or nil
    lastTargetRot = entity and GetEntityRotation(entity, 2) or nil
end

---Draws the gizmo where it belongs this frame: nowhere in a sub mode, nowhere while the cursor is over the screen
---(a handle under a panel would take the click), except during a drag that started in the world
---@param dragging? boolean
local function syncGizmo(dragging)
    local want = (not inSub and (dragging or not overUi)) and target or nil
    if want == gizmoShown then return end
    gizmoShown = want
    Core:SetGizmoSessionTarget(want)
end

---The gizmo goes on the one picked thing, or on a hidden pivot in the middle of a group
local function rebuildGizmo()
    clearPivot()
    uiDirty = true
    local movable = {}
    for _, item in ipairs(selectionList()) do
        if not item.locked then movable[#movable + 1] = item end
    end
    if #movable == 0 then return setTarget(nil) end
    if #movable == 1 then
        readTransform(movable[1])
        return setTarget(movable[1].entity)
    end
    local sum = vector3(0.0, 0.0, 0.0)
    for _, item in ipairs(movable) do
        readTransform(item)
        sum = sum + item.pos
    end
    local centre = sum / #movable
    pivot = Tools.Helper(centre, vector3(0.0, 0.0, 0.0))
    SetEntityVisible(pivot, false, false)
    group = { pos = centre, members = {} }
    for i, item in ipairs(movable) do
        group.members[i] = { item = item, off = item.pos - centre, rot = item.rot }
    end
    setTarget(pivot)
end

---@param a vector3
---@param b vector3|nil
---@param eps number
---@return boolean
local function differs(a, b, eps)
    return not b or math.abs(a.x - b.x) > eps or math.abs(a.y - b.y) > eps or math.abs(a.z - b.z) > eps
end

---Moves the group after the pivot; keeps a ped upright. True when the gizmo moved something this frame.
---@return boolean
local function followGizmo()
    if not target or not DoesEntityExist(target) then return false end
    local p, r = GetEntityCoords(target), GetEntityRotation(target, 2)
    -- reading a transform back is not exact: only a real move counts, or every click would look like a drag
    if not differs(p, lastTargetPos, 0.0005) and not differs(r, lastTargetRot, 0.01) then return false end
    if target == pivot and (math.abs(r.x) > 0.01 or math.abs(r.y) > 0.01) then
        r = vector3(0.0, 0.0, r.z)
        SetEntityRotation(pivot, 0.0, 0.0, r.z, 2, false)
    end
    lastTargetPos, lastTargetRot = p, r
    if target == pivot and group then
        for _, m in ipairs(group.members) do
            writeTransform(m.item, p + rotateZ(m.off, r.z), vector3(m.rot.x, m.rot.y, m.rot.z + r.z))
        end
        return true
    end
    for item in pairs(selected) do
        if item.entity == target then
            if isPed(item) and (math.abs(r.x) > 0.01 or math.abs(r.y) > 0.01) then SetEntityRotation(target, 0.0, 0.0, r.z, 2, false) end
            readTransform(item)
        end
    end
    return true
end

---@return SceneEditorItem[]
local function snapshot()
    local list = {}
    for i, item in ipairs(items) do
        readTransform(item)
        local c = copyOf(item)
        c.selected = selected[item]
        list[i] = c
    end
    return list
end

---@param snap SceneEditorItem[]|nil taken before the change (a drag takes it when the mouse goes down)
local function pushUndo(snap)
    undoStack[#undoStack + 1] = snap or snapshot()
    if #undoStack > UNDO_MAX then table.remove(undoStack, 1) end
    redoStack = {}
    dirty = true
    uiDirty = true
end

---@param spec SceneEditorItem
---@return SceneEditorItem|nil
local function addItem(spec)
    if #items >= (opts.maxItems or 500) then return nil end
    local item = copyOf(spec)
    item.entity = makeEntity(item)
    if not item.entity then return nil end
    items[#items + 1] = item
    if opts.onSpawn then opts.onSpawn(item, item.entity) end
    uiDirty = true
    return item
end

---@param list SceneEditorItem[]
local function restore(list)
    for _, item in ipairs(items) do despawn(item) end
    items, selected = {}, {}
    for _, c in ipairs(list) do
        local item = addItem(c)
        if item and c.selected then
            selected[item] = true
            outline(item, true)
        end
    end
    rebuildGizmo()
end

---@param list SceneEditorItem[]
---@return SceneEditorItem[] the list with every group mate of its items
local function withGroups(list)
    local groups, seen, out = {}, {}, {}
    for _, item in ipairs(list) do
        seen[item] = true
        if item.group then groups[item.group] = true end
    end
    for _, item in ipairs(items) do
        if seen[item] or (item.group and groups[item.group]) then out[#out + 1] = item end
    end
    return out
end

---Templates of things, laid out around their middle, z over the ground under each
---@param list SceneEditorItem[]
---@return SceneEditorTemplate[]
local function templatesOf(list)
    local out = {}
    if #list == 0 then return out end
    local sum = vector3(0.0, 0.0, 0.0)
    for _, item in ipairs(list) do
        readTransform(item)
        sum = sum + item.pos
    end
    local centre = sum / #list
    for _, item in ipairs(list) do
        if not item.locked and not item.noCopy then
            local t = copyOf(item) --[[@as SceneEditorTemplate]]
            t.off = vector3(item.pos.x - centre.x, item.pos.y - centre.y, item.pos.z - groundZ(item.pos.x, item.pos.y, item.pos.z))
            out[#out + 1] = t
        end
    end
    return out
end

---@param item SceneEditorItem|nil
---@param add boolean Ctrl: toggle it in the pick
local function pick(item, add)
    if not add then
        for old in pairs(selected) do outline(old, false) end
        selected = {}
    end
    if item then
        if add and selected[item] then
            selected[item] = nil
            outline(item, false)
        else
            selected[item] = true
            outline(item, true)
        end
    end
    rebuildGizmo()
end

---@param x number
---@param y number
---@return SceneEditorItem|nil
local function itemAt(x, y)
    local origin, dir = screenRay(x, y)
    local best, bestT
    for _, item in ipairs(items) do
        local e = item.entity
        if e and DoesEntityExist(e) then
            local centre, radius
            if item.marker then
                centre, radius = GetEntityCoords(e), PICK_MIN_RADIUS
            else
                local d = dims(GetEntityModel(e))
                centre, radius = GetOffsetFromEntityInWorldCoords(e, d.center.x, d.center.y, d.center.z), d.radius
            end
            -- distance along the ray (dot product: vector * vector multiplies per component in CfxLua)
            local to = centre - origin
            local t = to.x * dir.x + to.y * dir.y + to.z * dir.z
            if t > 0.0 and #(centre - (origin + dir * t)) <= radius and (not bestT or t < bestT) then
                best, bestT = item, t
            end
        end
    end
    return best
end

---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
---@return SceneEditorItem[]
local function itemsInBox(x1, y1, x2, y2)
    local minX, maxX, minY, maxY = math.min(x1, x2), math.max(x1, x2), math.min(y1, y2), math.max(y1, y2)
    local out = {}
    for _, item in ipairs(items) do
        if item.entity then
            local c = GetEntityCoords(item.entity)
            local on, sx, sy = GetScreenCoordFromWorldCoord(c.x, c.y, c.z)
            if on and sx >= minX and sx <= maxX and sy >= minY and sy <= maxY then out[#out + 1] = item end
        end
    end
    return out
end

---@param x1 number
---@param y1 number
---@param x2 number
---@param y2 number
local function drawBox(x1, y1, x2, y2)
    local cx, cy, w, h = (x1 + x2) / 2, (y1 + y2) / 2, math.abs(x2 - x1), math.abs(y2 - y1)
    DrawRect(cx, cy, w, h, ACCENT[1], ACCENT[2], ACCENT[3], 40)
    DrawRect(cx, y1, w, 0.0015, ACCENT[1], ACCENT[2], ACCENT[3], 220)
    DrawRect(cx, y2, w, 0.0015, ACCENT[1], ACCENT[2], ACCENT[3], 220)
    DrawRect(x1, cy, 0.001, h, ACCENT[1], ACCENT[2], ACCENT[3], 220)
    DrawRect(x2, cy, 0.001, h, ACCENT[1], ACCENT[2], ACCENT[3], 220)
end

---@param pos vector3
---@param text string
local function drawLabel(pos, text)
    SetDrawOrigin(pos.x, pos.y, pos.z, 0)
    SetTextFont(4)
    SetTextScale(0.0, 0.32)
    SetTextColour(255, 255, 255, 230)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText("STRING")
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.0, 0.0)
    ClearDrawOrigin()
end

---@param hovered SceneEditorItem|nil
local function drawItems(hovered)
    local cam = GetFinalRenderedCamCoord()
    for _, item in ipairs(items) do
        local e = item.entity
        if e then
            local on = selected[item]
            if item.marker then
                local c = GetEntityCoords(e)
                local col = on and ACCENT or item.marker
                local size = on and MARKER_SIZE * 1.3 or MARKER_SIZE
                DrawMarker(28, c.x, c.y, c.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, size, col[1], col[2], col[3], item == hovered and 230 or 170, false, false, 2, false, nil, nil, false)
                -- a label costs eight natives: only close ones and the ones being worked on
                if item.label and (on or item == hovered or #(c - cam) < LABEL_DISTANCE) then drawLabel(c + vector3(0.0, 0.0, 0.6), item.label) end
            elseif on and isPed(item) or item == hovered then
                local c = GetEntityCoords(e)
                local top = c.z + (isPed(item) and 1.2 or dims(GetEntityModel(e)).max.z + 0.4)
                local col = on and ACCENT or { 255, 255, 255 }
                DrawMarker(2, c.x, c.y, top, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.3, 0.3, 0.3, col[1], col[2], col[3], 200, false, false, 2, false, nil, nil, false)
            end
        end
    end
end

---@param key SceneEditorKey
---@return string
local function keyLabel(key)
    return type(key.label) == "function" and key.label(api) or key.label --[[@as string]]
end

---@param key SceneEditorKey
---@return string|nil
local function shortcut(key)
    if not key.key then return nil end
    return key.ctrl and ("Ctrl+" .. key.key) or key.key
end

---@return table hint rows of the main mode
local function mainHint()
    local lang = sessionLang
    if target then
        return {
            { keys = { lang.ADMIN_KEY_DRAG }, label = lang.ADMIN_TOOL_SCENE_MOVE_ROTATE },
            { keys = { "E", "R" }, label = lang.ADMIN_TOOL_SCENE_MODE },
            { keys = { "Q" }, label = lang.ADMIN_TOOL_SCENE_AXES },
            { keys = { "Shift" }, label = lang.ADMIN_TOOL_SCENE_DRAG_COPY },
            { keys = { lang.ADMIN_KEY_RIGHT }, label = lang.ADMIN_TOOL_CAMERA_LOOK },
        }
    end
    return {
        { keys = { lang.ADMIN_KEY_CLICK }, label = lang.ADMIN_TOOL_SCENE_PICK },
        { keys = { "Ctrl", lang.ADMIN_KEY_CLICK }, label = lang.ADMIN_TOOL_SCENE_PICK_ADD },
        { keys = { lang.ADMIN_KEY_DRAG }, label = lang.ADMIN_TOOL_SCENE_PICK_BOX },
        { keys = { lang.ADMIN_KEY_RIGHT }, label = lang.ADMIN_TOOL_CAMERA_LOOK },
        { keys = { "W", "A", "S", "D" }, label = lang.ADMIN_TOOL_CAMERA_MOVE },
    }
end

---Everything the screen shows, built again when something changed
---@return table
local function uiState()
    local lang = sessionLang
    local sel = selectionList()
    local tools = {
        { id = "select", icon = "hand-pointer", label = lang.ADMIN_TOOL_SCENE_SELECT_TOOL, active = not inSub },
    }
    if opts.catalog then tools[#tools + 1] = { id = "add", icon = "plus", label = lang.ADMIN_TOOL_SCENE_ADD, key = "F", active = activeTool == "add" } end
    local actions = {}
    for i, key in ipairs(opts.keys or {}) do
        local usable = not key.when or key.when(api)
        local id = "k" .. i
        local entry = { id = id, icon = key.icon, label = keyLabel(key), key = shortcut(key), active = activeTool == id or (key.active and key.active(api)) or nil }
        if key.place == "selection" then
            if usable then actions[#actions + 1] = entry end
        else
            entry.disabled = not usable or nil
            tools[#tools + 1] = entry
        end
    end
    local selection
    if #sel > 0 then
        local panel = opts.properties and opts.properties(api, sel) or {}
        local copyable = false
        for _, item in ipairs(sel) do
            if not item.locked and not item.noCopy then copyable = true end
        end
        local list = {}
        if copyable then list[#list + 1] = { id = "copy", icon = "copy", label = lang.ADMIN_TOOL_SCENE_COPY, key = "Ctrl+C" } end
        list[#list + 1] = { id = "ground", icon = "arrow-down", label = lang.ADMIN_TOOL_SCENE_GROUND, key = "G" }
        for _, a in ipairs(actions) do list[#list + 1] = a end
        list[#list + 1] = { id = "delete", icon = "trash-can", label = fmt(lang.ADMIN_TOOL_SCENE_DELETE, #withGroups(sel)), key = "Delete", tone = "danger" }
        selection = { title = panel.title or fmt(lang.ADMIN_TOOL_SCENE_SELECTED, #sel), fields = panel.fields or {}, actions = list }
    end
    return {
        busy = inSub,
        tools = tools,
        canUndo = #undoStack > 0,
        canRedo = #redoStack > 0,
        canPaste = clipboard ~= nil,
        count = #items,
        max = opts.maxItems or 500,
        discarding = (discardUntil and GetGameTimer() < discardUntil) or false,
        selection = selection,
        hint = hint or mainHint(),
        back = hint ~= nil,
    }
end

---Sends the screen's state when it changed
local function pushUi()
    uiDirty, hintDirty = false, false
    -- a script hook throwing (or a value json cannot write) keeps the last screen; the edit itself goes on
    local ok, state = pcall(function() return json.encode(uiState()) end)
    if not ok then
        if not hookFailed then
            hookFailed = true
            lib.print.error(("scene editor screen: %s"):format(tostring(state)))
        end
        return
    end
    if state == lastState then return end
    lastState = state
    TriggerEvent(UI_EVENT, cache.resource, "state", state)
end

---controls the game must not act on while the editor runs (the free camera disables the rest); the cursor is the
---NUI's, which keeps the mouse
local function holdControls()
    DisableFrontendThisFrame()
    DisablePlayerFiring(cache.playerId, true)
end

---@return boolean
local function cancelPressed()
    return GetGameTimer() >= typingGuard and GetFrameCount() ~= quietFrame and Tools.JustPressed(Tools.CANCEL_KEYS)
end

---@return boolean
local function confirmPressed()
    return GetGameTimer() >= typingGuard and GetFrameCount() ~= quietFrame and Tools.JustPressed(Tools.CONFIRM_KEYS)
end

---The script's onFrame; an error in it is printed once and the editor goes on
local function runOnFrame()
    if not opts.onFrame then return end
    local ok, err = pcall(opts.onFrame, api)
    if not ok and not hookFailed then
        hookFailed = true
        lib.print.error(("scene editor onFrame: %s"):format(tostring(err)))
    end
end

---A left click in the world this frame (not on the screen, not while looking around)
---@return boolean
local function worldClick()
    return not overUi and not IsDisabledControlPressed(0, KEY.LOOK) and IsDisabledControlJustPressed(0, KEY.CLICK)
end

---A sub mode ends: Esc / Backspace, the hint's back button, or a toolbar click waiting to run
---@return boolean
local function subCancel()
    if backRequested then
        backRequested = false
        return true
    end
    return #queue > 0 or cancelPressed()
end

---One frame of a sub mode (placing, picking a point): layers stay drawn, the gizmo stays off
---@return number x
---@return number y
local function subFrame()
    Wait(0)
    holdControls()
    syncGizmo()
    drawItems(nil)
    runOnFrame()
    if uiDirty then
        pushUi()
    elseif hintDirty then
        -- a live readout changes every frame: the hint line alone, not the whole screen
        hintDirty = false
        lastState = nil
        TriggerEvent(UI_EVENT, cache.resource, "hint", { rows = hint })
    end
    return cursor()
end

---The hint line of a sub mode; the camera rows come after the given ones
---@param rows { keys: string[], label: string }[]
local function subHint(rows)
    local lang = sessionLang
    rows[#rows + 1] = { keys = { lang.ADMIN_KEY_RIGHT }, label = lang.ADMIN_TOOL_CAMERA_LOOK }
    rows[#rows + 1] = { keys = { "W", "A", "S", "D" }, label = lang.ADMIN_TOOL_CAMERA_MOVE }
    rows[#rows + 1] = { keys = { "Esc" }, label = lang.ADMIN_TOOL_SCENE_BACK }
    hint = rows
    hintDirty = true
end

---Runs a sub mode with the gizmo hidden; the main screen comes back after it
---@param fn fun(): any
---@return any
local function subMode(fn)
    local outer = inSub
    local outerHint = hint
    inSub = true
    uiDirty = true
    local ok, result = pcall(fn)
    inSub = outer
    hint = outerHint
    backRequested = false
    quietFrame = GetFrameCount()
    if not ok then lib.print.error(("scene editor: %s"):format(tostring(result))) end
    uiDirty = true
    return ok and result or nil
end

---Shows a list, a text box or the catalog on the screen and waits for the answer (frames go on meanwhile: the
---layers stay drawn and Esc closes it). nil when closed.
---@param kind "menu"|"input"|"catalog"
---@param payload table
---@return any
local function ask(kind, payload)
    return subMode(function()
        requestId += 1
        local id = requestId
        payload.id = id
        subHint({})
        TriggerEvent(UI_EVENT, cache.resource, kind, payload)
        local value
        while true do
            subFrame()
            local answer = answers[id]
            if answer then
                value = answer.value
                -- the Enter that sent it must not save the scene once the keys are back
                typingGuard = GetGameTimer() + TYPING_GUARD_MS
                break
            end
            if subCancel() then break end
        end
        answers[id] = nil
        TriggerEvent(UI_EVENT, cache.resource, "dismiss", { id = id })
        return value
    end)
end

-- Script API ------------------------------------------------------------------------------------------------------

---Every thing in the scene (live: do not keep it across frames)
---@return SceneEditorItem[]
function api.items() return items end

---True while a pick, a placement or a script key runs (onFrame keeps running then: leave the wheel to them)
---@return boolean
function api.busy() return inSub end

---@return SceneEditorItem[]
function api.selected() return selectionList() end

---Call before a change the script makes, so Ctrl+Z takes it back
function api.mark() pushUndo() end

---@param spec SceneEditorItem
---@return SceneEditorItem|nil nil when the scene is full or the model does not exist
function api.add(spec) return addItem(spec) end

---@param item SceneEditorItem
function api.remove(item)
    for i = #items, 1, -1 do
        if items[i] == item then table.remove(items, i) end
    end
    selected[item] = nil
    despawn(item)
    rebuildGizmo()
end

---@param list SceneEditorItem[]
function api.select(list)
    pick(nil, false)
    for _, item in ipairs(list) do
        selected[item] = true
        outline(item, true)
    end
    rebuildGizmo()
end

---@param item SceneEditorItem
---@param pos vector3
---@param rot vector3
function api.move(item, pos, rot)
    writeTransform(item, pos, rot)
    if selected[item] then rebuildGizmo() end
end

---Makes the preview again (a changed model or data the preview shows)
---@param item SceneEditorItem
function api.respawn(item)
    readTransform(item)
    despawn(item)
    item.entity = makeEntity(item)
    if item.entity then
        if opts.onSpawn then opts.onSpawn(item, item.entity) end
        if selected[item] then outline(item, true) end
    end
    if selected[item] then rebuildGizmo() end
end

---Redraws the screen (a tool label or a field the script changed)
function api.refreshKeys() uiDirty = true end

---The cursor is over the toolbar or a panel (the script's own world clicks wait)
---@return boolean
function api.overUi() return overUi end

---The wheel this frame: 1 up, -1 down, 0 (also 0 over the screen, where it scrolls a list)
---@return integer
function api.wheel()
    if overUi then return 0 end
    if IsDisabledControlJustPressed(0, KEY.WHEEL_UP) then return 1 end
    if IsDisabledControlJustPressed(0, KEY.WHEEL_DOWN) then return -1 end
    return 0
end

---A short message on the editor's screen
---@param text string
---@param tone? "info"|"error"
function api.toast(text, tone)
    TriggerEvent(UI_EVENT, cache.resource, "toast", { text = text, tone = tone == "error" and "error" or "info" })
end

---@param pos vector3
---@param text string
function api.label(pos, text) drawLabel(pos, text) end

---@return vector3|nil ground under the cursor
function api.cursorGround() return groundAt(cursor()) end

---@param x number
---@param y number
---@param z number
---@return number
function api.groundZ(x, y, z) return groundZ(x, y, z) end

api.templatesOf = templatesOf
api.withGroups = withGroups
api.rotateZ = rotateZ
api.fmt = fmt

---A list on the screen (searchable when long); the value of the row clicked, nil when closed
---@param title string
---@param elements { label: string, value: any }[]
---@return any
function api.menu(title, elements)
    local labels = {}
    for i, e in ipairs(elements) do labels[i] = e.label end
    local index = ask("menu", { title = title, items = labels })
    local e = type(index) == "number" and elements[index]
    return e and e.value or nil
end

---A text box on the screen; nil when closed or empty
---@param title string
---@return string|nil
function api.input(title)
    local value = ask("input", { title = title })
    if type(value) ~= "string" or value == "" then return nil end
    return value
end

---Click a point on the ground; preview(point) draws what it would make. nil when cancelled.
---@param label string
---@param preview? fun(point: vector3|nil): string|nil a label for the key row (a live readout)
---@return vector3|nil
function api.pickGround(label, preview)
    return subMode(function()
        local shown = false
        while true do
            local x, y = subFrame()
            local point = not overUi and groundAt(x, y) or nil
            local readout = preview and preview(point)
            if readout ~= shown then
                shown = readout
                subHint({ { keys = { sessionLang.ADMIN_KEY_CLICK }, label = readout and ("%s (%s)"):format(label, readout) or label } })
            end
            if point then DrawMarker(28, point.x, point.y, point.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.25, 0.25, 0.25, ACCENT[1], ACCENT[2], ACCENT[3], 220, false, false, 2, false, nil, nil, false) end
            if point and worldClick() then return point end
            if subCancel() then return nil end
        end
    end)
end

---@param e integer
---@param mine table<integer, true>
---@return boolean
local function isMapObject(e, mine)
    return e ~= 0 and GetEntityType(e) == 3 and not mine[e] and not NetworkGetEntityIsNetworked(e)
end

---The map object the ray passes through first, by its model box in its own frame (padded so a thin pole is
---clickable). For objects the collision probe misses: poles and posts whose collision lies in the map itself.
---@param o vector3 ray origin
---@param d vector3 ray direction (unit)
---@param maxDist number what the collision probe hit first is this far: an object behind it is hidden
---@param near integer[] map objects around the camera (nearMapObjects)
---@return integer|nil
local function mapObjectByBox(o, d, maxDist, near)
    local best
    local bestT = math.min(maxDist, MAP_PICK_RANGE) / MAP_PICK_RANGE
    local far = o + d * MAP_PICK_RANGE
    for _, e in ipairs(near) do
        if DoesEntityExist(e) then
            local box = dims(GetEntityModel(e))
            local a = GetOffsetFromEntityGivenWorldCoords(e, o.x, o.y, o.z)
            local b = GetOffsetFromEntityGivenWorldCoords(e, far.x, far.y, far.z)
            local dir = b - a
            local tMin, tMax = 0.0, 1.0
            for _, axis in ipairs(AXES) do
                local lo, hi = box.min[axis] - MAP_PICK_PAD, box.max[axis] + MAP_PICK_PAD
                local s, v = a[axis], dir[axis]
                if math.abs(v) < 1e-6 then
                    if s < lo or s > hi then
                        tMin = 2.0
                        break
                    end
                else
                    local t1, t2 = (lo - s) / v, (hi - s) / v
                    if t1 > t2 then t1, t2 = t2, t1 end
                    tMin, tMax = math.max(tMin, t1), math.min(tMax, t2)
                    if tMin > tMax then break end
                end
            end
            if tMin <= tMax and tMin < bestT then best, bestT = e, tMin end
        end
    end
    return best
end

---Map objects in reach of the box search from o (the object pool is walked only here)
---@param o vector3
---@param mine table<integer, true>
---@return integer[]
local function nearMapObjects(o, mine)
    local out = {}
    for _, e in ipairs(GetGamePool("CObject")) do
        if #(GetEntityCoords(e) - o) < MAP_PICK_RANGE and isMapObject(e, mine) then out[#out + 1] = e end
    end
    return out
end

---Click an object of the map (not one of the scene). nil when cancelled.
---@param label string
---@return { entity: integer, model: integer, pos: vector3, rot: vector3 }|nil
function api.pickMapObject(label)
    local mine = {}
    for _, item in ipairs(items) do
        if item.entity then mine[item.entity] = true end
    end
    return subMode(function()
        subHint({ { keys = { sessionLang.ADMIN_KEY_CLICK }, label = label } })
        local lit
        ---Outlines the entity under the cursor
        ---@param e integer?
        local function light(e)
            if lit == e then return end
            if lit and DoesEntityExist(lit) then SetEntityDrawOutline(lit, false) end
            lit = e
            if e then SetEntityDrawOutline(e, true) end
        end
        local frame, boxHit = 0, nil
        local near, nearAt, nearFrom = {}, 0, nil
        while true do
            local x, y = subFrame()
            local o, d = screenRay(x, y)
            local to = o + d * RAY_LENGTH
            local _, hit, hitAt, _, e = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(o.x, o.y, o.z, to.x, to.y, to.z, 17, cache.ped, 7))
            local hitSomething = hit and hit ~= 0
            local found = not overUi and hitSomething and isMapObject(e, mine) and e or nil
            -- the box search walks every object: every few frames, and only when the probe found no object; it
            -- takes nothing behind what the probe hit (a wall, the ground), a pole standing in front of it is fine
            frame += 1
            if found or overUi then
                boxHit = nil
            elseif frame % MAP_PICK_EVERY == 0 or IsDisabledControlJustPressed(0, KEY.CLICK) then
                local now = GetGameTimer()
                if not nearFrom or now - nearAt > MAP_PICK_POOL_MS or #(o - nearFrom) > 10.0 then
                    near, nearAt, nearFrom = nearMapObjects(o, mine), now, o
                end
                boxHit = mapObjectByBox(o, d, hitSomething and #(hitAt - o) + MAP_PICK_PAD * 2 or MAP_PICK_RANGE, near)
            end
            found = found or (boxHit and DoesEntityExist(boxHit) and boxHit) or nil
            light(found)
            if found and worldClick() then
                light(nil)
                return { entity = found, model = GetEntityModel(found), pos = GetEntityCoords(found), rot = GetEntityRotation(found, 2) }
            end
            if subCancel() then
                light(nil)
                return nil
            end
        end
    end)
end

---Places templates where the cursor points; the wheel turns them (Ctrl: fine). repeatPlace keeps placing until
---Esc. Returns the things made by the last click.
---@param templates SceneEditorTemplate[]
---@param repeatPlace? boolean
---@return SceneEditorItem[]
function api.place(templates, repeatPlace)
    return subMode(function()
        local lang = sessionLang
        local ghosts = {}
        local start = groundAt(cursor()) or opts.origin
        for i, t in ipairs(templates) do
            local off = t.off or vector3(0.0, 0.0, 0.0)
            if t.ground and not t.marker and t.kind ~= "ped" then
                off = vector3(off.x, off.y, -dims(hashOf(t.model)).min.z)
            end
            local g = copyOf(t) --[[@as SceneEditorTemplate]]
            g.off = off
            g.rot = t.rot or vector3(0.0, 0.0, 0.0)
            g.pos = start + vector3(off.x, off.y, off.z)
            g.entity = makeEntity(g, true)
            ghosts[i] = g
        end
        local yaw, placed = 0.0, {}
        local lastPoint, lastYaw
        ---Key hints of placing
        ---@param full boolean the scene holds maxItems already
        local function rows(full)
            subHint({
                { keys = { lang.ADMIN_KEY_CLICK }, label = full and fmt(lang.ADMIN_TOOL_SCENE_FULL, opts.maxItems or 500) or lang.ADMIN_TOOL_SCENE_PLACE },
                { keys = { lang.ADMIN_KEY_WHEEL }, label = fmt(lang.ADMIN_TOOL_SCENE_TURN, math.floor(yaw % 360 + 0.5)) },
            })
        end
        rows()
        while true do
            local x, y = subFrame()
            local step = IsDisabledControlPressed(0, KEY.CTRL) and ROTATE_FINE or ROTATE_STEP
            local wheel = api.wheel()
            if wheel ~= 0 then
                yaw += step * wheel
                rows()
            end
            local point = not overUi and groundAt(x, y) or nil
            if point and (yaw ~= lastYaw or not lastPoint or #(point - lastPoint) > 0.001) then
                lastPoint, lastYaw = point, yaw
                for i, g in ipairs(ghosts) do
                    local o = rotateZ(g.off, yaw)
                    local px, py = point.x + o.x, point.y + o.y
                    local pos = vector3(px, py, groundZ(px, py, point.z) + g.off.z)
                    local rot = templates[i].rot or vector3(0.0, 0.0, 0.0)
                    writeTransform(g, pos, vector3(rot.x, rot.y, rot.z + yaw))
                end
            end
            if point and worldClick() then
                if #items + #ghosts > (opts.maxItems or 500) then
                    rows(true)
                else
                    pushUndo()
                    placed = {}
                    local groups = {}
                    for _, g in ipairs(ghosts) do
                        local spec = copyOf(g)
                        if g.group then
                            groups[g.group] = groups[g.group] or newGroup()
                            spec.group = groups[g.group]
                        end
                        placed[#placed + 1] = addItem(spec)
                    end
                    if not repeatPlace then break end
                end
            end
            if subCancel() then break end
        end
        for _, g in ipairs(ghosts) do
            if g.entity and DoesEntityExist(g.entity) then DeleteEntity(g.entity) end
        end
        if #placed > 0 then api.select(placed) end
        return placed
    end) or {}
end

-- Main loop pieces --------------------------------------------------------------------------------------------------

---The catalog drawer, searchable, with a typed model at the end; places the chosen thing until Esc
local function addFromCatalog()
    local lang = sessionLang
    local groups, entries = {}, {}
    for gi, c in ipairs(opts.catalog or {}) do
        local labels = {}
        entries[gi] = {}
        for _, e in ipairs(c.items) do
            if IsModelInCdimage(joaat(e.model)) then
                labels[#labels + 1] = e.label
                entries[gi][#labels] = e
            end
        end
        groups[gi] = { label = c.label, items = labels }
    end
    local kinds = opts.customModel and {
        { label = lang.ADMIN_TOOL_SCENE_KIND_PROP, value = "prop" },
        { label = lang.ADMIN_TOOL_SCENE_KIND_PED, value = "ped" },
        { label = lang.ADMIN_TOOL_SCENE_KIND_VEHICLE, value = "vehicle" },
    } or nil
    while true do
        local choice = ask("catalog", { title = lang.ADMIN_TOOL_SCENE_ADD, groups = groups, kinds = kinds })
        if type(choice) ~= "table" then return end
        local entry
        if choice.model then
            local kind, model = choice.kind, tostring(choice.model):gsub("%s", "")
            local hash = joaat(model)
            local isKind = (kind == "ped" and IsModelAPed(hash)) or (kind == "vehicle" and IsModelAVehicle(hash))
                or (kind == "prop" and not IsModelAPed(hash) and not IsModelAVehicle(hash))
            if IsModelInCdimage(hash) and isKind then
                entry = { kind = kind, model = model }
            else
                api.toast(lang.ADMIN_TOOL_SCENE_MODEL_MISSING, "error")
            end
        else
            entry = entries[choice.group] and entries[choice.group][choice.item]
        end
        if entry then
            api.place({ { kind = entry.kind, model = entry.model, data = entry.data, pos = vector3(0.0, 0.0, 0.0), rot = vector3(0.0, 0.0, 0.0), off = vector3(0.0, 0.0, 0.0), ground = true } }, true)
            return
        end
    end
end

---Deletes the selection (whole groups), undoable
local function deleteSelected()
    local list = withGroups(selectionList())
    if #list == 0 then return end
    pushUndo()
    for _, item in ipairs(list) do
        for i = #items, 1, -1 do
            if items[i] == item then table.remove(items, i) end
        end
        selected[item] = nil
        despawn(item)
    end
    rebuildGizmo()
end

---Puts the selection on the ground, undoable
local function groundSelected()
    local list = selectionList()
    if #list == 0 then return end
    pushUndo()
    for _, item in ipairs(list) do
        if not item.locked and item.entity then
            readTransform(item)
            local p = item.pos
            if item.kind == "vehicle" and not item.marker then
                SetVehicleOnGroundProperly(item.entity)
                readTransform(item)
            elseif item.kind == "prop" and not item.marker then
                local z = groundZ(p.x, p.y, p.z) - dims(GetEntityModel(item.entity)).min.z
                writeTransform(item, vector3(p.x, p.y, z), vector3(0.0, 0.0, item.rot.z))
                PlaceObjectOnGroundProperly(item.entity)
                readTransform(item)
            else
                writeTransform(item, vector3(p.x, p.y, groundZ(p.x, p.y, p.z)), item.rot)
            end
        end
    end
    rebuildGizmo()
end

---Copies left where the dragged things started (their group mates come along)
---@param before table<SceneEditorItem, { pos: vector3, rot: vector3 }>
local function copyBehind(before)
    local groups = {}
    local list = withGroups(selectionList())
    for _, item in ipairs(list) do
        if not item.locked and not item.noCopy then
            local spec = copyOf(item)
            local b = before[item]
            if b then spec.pos, spec.rot = b.pos, b.rot end
            if item.group then
                groups[item.group] = groups[item.group] or newGroup()
                spec.group = groups[item.group]
            end
            addItem(spec)
        end
    end
end

---@return SceneEditorItem[]
local function result()
    local out = {}
    for _, item in ipairs(items) do
        readTransform(item)
        local c = copyOf(item)
        c.pos = vector3(Tools.Round(item.pos.x, 3), Tools.Round(item.pos.y, 3), Tools.Round(item.pos.z, 3))
        c.rot = vector3(Tools.Round(item.rot.x, 2), Tools.Round(item.rot.y, 2), Tools.Round(item.rot.z % 360, 2))
        out[#out + 1] = c
    end
    return out
end

---Ctrl+Z
local function undo()
    if #undoStack == 0 then return end
    redoStack[#redoStack + 1] = snapshot()
    restore(table.remove(undoStack))
    dirty, uiDirty = true, true
end

---Ctrl+Y
local function redo()
    if #redoStack == 0 then return end
    undoStack[#undoStack + 1] = snapshot()
    restore(table.remove(redoStack))
    dirty, uiDirty = true, true
end

---Copies the selection for paste
local function copySelected()
    local list = templatesOf(withGroups(selectionList()))
    if #list == 0 then return end
    clipboard = list
    uiDirty = true
    api.toast(sessionLang.ADMIN_TOOL_SCENE_COPIED)
end

---Esc / the cancel button: leaves at once without changes, else asks to press again
---@return boolean leave
local function askLeave()
    if not dirty or (discardUntil and GetGameTimer() < discardUntil) then return true end
    discardUntil = GetGameTimer() + DISCARD_MS
    uiDirty = true
    return false
end

---A tool of the toolbar or its key: "add" or "k<index>" (opts.keys)
---@param id string
local function runTool(id)
    activeTool = id
    uiDirty = true
    if id == "add" then
        if opts.catalog then addFromCatalog() end
    else
        local key = (opts.keys or {})[tonumber(id:sub(2))]
        if key and key.onPress and (not key.when or key.when(api)) then subMode(function() key.onPress(api) end) end
    end
    activeTool = nil
    uiDirty = true
end

local ACTIONS <const> = {
    undo = undo,
    redo = redo,
    copy = copySelected,
    paste = function() if clipboard then api.place(clipboard, false) end end,
    delete = function() deleteSelected() end,
    ground = function() groundSelected() end,
}

---Runs what the admin clicked on the screen
---@param entry { name: string, value: any }
---@return "save"|"leave"|nil
local function dispatch(entry)
    local value = entry.value
    if entry.name == "property" then
        local sel = selectionList()
        if type(value) == "table" and type(value.id) == "string" and opts.onProperty and #sel > 0 then
            pushUndo()
            opts.onProperty(api, sel, value.id, value.value)
            uiDirty = true
        end
        return nil
    end
    if value == "save" then return "save" end
    if value == "cancel" then return askLeave() and "leave" or nil end
    if ACTIONS[value] then
        ACTIONS[value]()
    elseif value == "add" or (type(value) == "string" and value:match("^k%d+$")) then
        runTool(value)
    end
    return nil
end

local running = false

---also runs when the editor fails or the resource stops mid edit: the gizmo, camera and screen belong to tgiann-lib
---and would stay for every later tool
local function cleanup()
    if not running then return end
    running = false
    -- the screen and the previews first: the Core exports below throw when tgiann-lib itself stopped
    TriggerEvent(UI_EVENT, cache.resource, "close")
    for _, item in ipairs(items or {}) do pcall(despawn, item) end
    pcall(clearPivot)
    items, selected, undoStack, redoStack, clipboard = {}, {}, {}, {}, nil
    queue, answers, overUi = {}, {}, false
    dimsCache = {}
    pcall(Core.StopGizmoSession, Core)
    pcall(Core.DestroyFreeCam, Core, 0)
end

AddEventHandler("onResourceStop", function(resource)
    if resource == cache.resource then cleanup() end
end)

-- what the admin does on the screen (client/adminPanel/sceneEditor.lua relays it); clicks wait in the queue for the
-- main loop, a click on the tool that is running ends it
AddEventHandler("tgiann-lib:sceneEditor:fromUi:" .. cache.resource, function(name, value)
    if not running then return end
    if name == "over" then
        overUi = value == true
    elseif name == "typing" then
        if not value then typingGuard = GetGameTimer() + TYPING_GUARD_MS end
    elseif name == "answer" then
        -- only the list on the screen now: a late answer to a closed one would stay forever
        if type(value) == "table" and value.id == requestId and inSub then answers[value.id] = { value = value.value } end
    elseif name == "back" then
        backRequested = inSub
    elseif name == "tool" and inSub and value == activeTool then
        backRequested = true
    elseif (name == "tool" or name == "property") and #queue < 8 then
        queue[#queue + 1] = { name = name, value = value }
    end
end)

---Texts the screen writes itself (the rest comes in its state, already filled in)
---@return table<string, string>
local function uiLang()
    local out = {}
    for _, key in ipairs({
        "ADMIN_TOOL_SCENE_SAVE", "ADMIN_TOOL_CANCEL", "ADMIN_TOOL_SCENE_DISCARD_BUTTON", "ADMIN_TOOL_SCENE_UNDO",
        "ADMIN_TOOL_SCENE_REDO", "ADMIN_TOOL_SCENE_PASTE", "ADMIN_TOOL_SCENE_SEARCH", "ADMIN_TOOL_SCENE_NO_RESULT",
        "ADMIN_TOOL_SCENE_MODEL_TYPE", "ADMIN_TOOL_SCENE_ADD", "ADMIN_TOOL_SCENE_BACK", "ADMIN_TOOL_SCENE_OK", "ADMIN_TOOL_SCENE_DISCARD",
    }) do
        out[key] = sessionLang[key]
    end
    return out
end

---Edits a scene where it stands. Returns every thing as it ended (Enter), nil when cancelled.
---@param options SceneEditorOptions
---@return SceneEditorItem[]|nil
function Tools.SceneEditor(options)
    if running or not Core:StartGizmoSession(nil) then return nil end
    running = true
    inSub = false
    -- everything after the gizmo session runs protected: a failing onSpawn or camera still reaches cleanup()
    ---@return SceneEditorItem[]|nil
    local function loop()
        sessionLang = Tools.Lang()
        opts = options
        items, selected, undoStack, redoStack, clipboard = {}, {}, {}, {}, nil
        dirty, discardUntil, target, uiDirty = false, nil, nil, true
        queue, answers, overUi, backRequested, typingGuard = {}, {}, false, false, 0
        hint, activeTool, lastState, gizmoShown = nil, nil, nil, nil
        hintDirty, quietFrame, hookFailed = false, -1, false
        for _, spec in ipairs(opts.items or {}) do addItem(spec) end

        local cam = opts.camera
        local origin = opts.origin
        Core:CreateFreeCam({
            coords = cam and cam.coords or (origin + vector3(0.0, -12.0, 9.0)),
            heading = cam and cam.heading or 0.0,
            pitch = cam and cam.pitch or -35.0,
            speed = 0.12,
            shiftMultiplier = 4.0,
            slowMultiplier = 0.25,
            lookButton = "right",
            freezePlayer = true,
            transitionTime = 500,
            origin = origin,
            maxDistance = opts.maxDistance or 300.0,
        })
        TriggerEvent(UI_EVENT, cache.resource, "open", { lang = uiLang() })

        local press, out
        local hoverFrame, hovered = 0, nil
        while true do
            Wait(0)
            holdControls()
            if discardUntil and GetGameTimer() >= discardUntil then
                discardUntil = nil
                uiDirty = true
            end
            local x, y = cursor()
            local looking = IsDisabledControlPressed(0, KEY.LOOK)
            -- a real boolean under the fxv2 OAL runtime, 1 without it
            local ctrlValue = IsDisabledControlPressed(0, KEY.CTRL)
            local ctrl = ctrlValue == true or ctrlValue == 1
            syncGizmo(press ~= nil)
            local moved = followGizmo()

            if not looking and not overUi and IsDisabledControlJustPressed(0, KEY.CLICK) then
                local before = {}
                for item in pairs(selected) do
                    readTransform(item)
                    before[item] = { pos = item.pos, rot = item.rot }
                end
                press = { x = x, y = y, snap = snapshot(), before = before, shift = IsDisabledControlPressed(0, KEY.SHIFT) }
            end
            if press then
                if moved and not press.box then
                    if not press.drag then
                        press.drag = true
                        pushUndo(press.snap)
                        if press.shift then copyBehind(press.before) end
                    end
                elseif not press.drag and not press.box and math.abs(x - press.x) + math.abs(y - press.y) > BOX_MIN then
                    press.box = true
                end
                if press.box then drawBox(press.x, press.y, x, y) end
                if not IsDisabledControlPressed(0, KEY.CLICK) then
                    if press.drag then
                        rebuildGizmo()
                    elseif press.box then
                        local list = itemsInBox(press.x, press.y, x, y)
                        if not ctrl then pick(nil, false) end
                        for _, item in ipairs(list) do
                            selected[item] = true
                            outline(item, true)
                        end
                        rebuildGizmo()
                    else
                        local hit = itemAt(x, y)
                        local nearGizmo = false
                        if not hit and target then
                            local c = GetEntityCoords(target)
                            local on, sx, sy = GetScreenCoordFromWorldCoord(c.x, c.y, c.z)
                            nearGizmo = on and math.abs(sx - x) + math.abs(sy - y) < GIZMO_KEEP
                        end
                        if not nearGizmo then pick(hit, ctrl) end
                    end
                    press = nil
                end
            else
                hoverFrame += 1
                if hoverFrame % 3 == 0 then hovered = not looking and not overUi and itemAt(x, y) or nil end
            end

            drawItems(not press and hovered or nil)
            runOnFrame()

            if not press then
                local entry = table.remove(queue, 1)
                local outcome
                if entry then
                    outcome = dispatch(entry)
                elseif opts.catalog and IsDisabledControlJustPressed(0, KEY.ADD) then
                    runTool("add")
                elseif IsDisabledControlJustPressed(0, KEY.DELETE) then
                    deleteSelected()
                elseif IsDisabledControlJustPressed(0, KEY.GROUND) then
                    groundSelected()
                elseif ctrl and IsDisabledControlJustPressed(0, KEY.C) then
                    copySelected()
                elseif ctrl and clipboard and IsDisabledControlJustPressed(0, KEY.V) then
                    api.place(clipboard, false)
                elseif ctrl and IsDisabledControlJustPressed(0, KEY.Z) then
                    undo()
                elseif ctrl and IsDisabledControlJustPressed(0, KEY.Y) then
                    redo()
                else
                    for i, key in ipairs(opts.keys or {}) do
                        if key.control and key.onPress and (not key.ctrl or ctrl) and IsDisabledControlJustPressed(0, key.control) and (not key.when or key.when(api)) then
                            runTool("k" .. i)
                            break
                        end
                    end
                end
                if outcome == "save" or (not outcome and confirmPressed()) then
                    out = result()
                    break
                end
                if outcome == "leave" or (not outcome and cancelPressed() and askLeave()) then break end
            end
            if uiDirty then pushUi() end
        end
        return out
    end

    local ok, out = pcall(loop)
    cleanup()
    if not ok then
        lib.print.error(("scene editor failed: %s"):format(tostring(out)))
        return nil
    end
    return out
end
