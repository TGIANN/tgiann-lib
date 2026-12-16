-- tgiann-lib admin lib: a clothes grid tab (schema tab `grid`, `sidePreview`) for any script. The script calls
-- AdminPanel.ClotheGrid once on its client: the catalog lookup lists the drawables of the admin's game by collection
-- (base game = ""), and the preview action dresses a freemode ped standing in the free area right of the panel,
-- turned and framed by the panel's preview controls. Grid keys and runtime matching use the collection and the local
-- index (GetPedCollectionNameFromDrawable / GetPedCollectionLocalIndexFromDrawable), never the global drawable number,
-- which shifts with game builds and added clothes. tgiann-clothing keeps its own preview (the admin's face, masks).

local MODELS = { male = joaat("mp_m_freemode_01"), female = joaat("mp_f_freemode_01") }
-- freemode ped height (m): turns the panel's view (a share of the ped's height on screen) into a distance
local PED_HEIGHT = 1.85
-- degrees per second of a held turn button and of the slow auto turn
local TURN_SPEED = 90.0
local AUTO_SPEED = 30.0

---@param name string|nil
---@return string collection name of a grid key: the base game is ""
local function collectionName(name)
    if not name or name:lower() == "base" then return "" end
    return name
end

---Every collection of every clothes slot of one freemode model: { ["components_8"] = { { c, l } } }
---@param model integer
---@return table
local function gather(model)
    lib.requestModel(model)
    local pos = GetEntityCoords(cache.ped)
    local ped = CreatePed(0, model, pos.x, pos.y, pos.z - 50.0, 0.0, false, false)
    SetModelAsNoLongerNeeded(model)
    SetEntityVisible(ped, false, false)
    FreezeEntityPosition(ped, true)
    local out = {}
    local count = GetPedCollectionsCount(ped)
    for kind, ids in pairs(AdminPanel.Outfit.CLOTHES) do
        for _, id in ipairs(ids) do
            local colls = {}
            for i = 0, count - 1 do
                local name = GetPedCollectionName(ped, i)
                local total = kind == "props" and GetNumberOfPedCollectionPropDrawableVariations(ped, id, name)
                    or GetNumberOfPedCollectionDrawableVariations(ped, id, name)
                if total > 0 then
                    local list = {}
                    for index = 0, total - 1 do list[#list + 1] = index end
                    colls[#colls + 1] = { c = collectionName(name), l = list }
                end
            end
            out[kind .. "_" .. id] = colls
        end
    end
    DeleteEntity(ped)
    return out
end

---The panel's clothes grid of a script: catalog lookup, preview ped on the listed tabs, the preview action.
---`play` (a grid `select = { play = true }`): plays a picked value on the preview ped and returns what undoes it
---(deletes its props); the lib calls that before the next play and when the ped goes.
---@param opts { catalog: string, preview: string, tabs: table<string, true>, play?: fun(ped: integer, value: string): (fun()|nil) }
function AdminPanel.ClotheGrid(opts)
    ---@type table|nil the game's clothes do not change while it runs: read once
    local catalog = nil
    AdminPanel.ClientLookup(opts.catalog, function()
        if catalog then return catalog end
        -- pictures of tgiann-clothing when it runs (the same names its own grids use), else the tiles show an icon
        local image = ""
        if GetResourceState("tgiann-clothing") == "started" then
            -- the .webp of the name comes back in the format tgiann-clothing reads its pictures in
            local ok, url = pcall(function() return exports["tgiann-clothing"]:GetClothingImageUrl("__NAME__.webp") end)
            if ok and type(url) == "string" then image = url:gsub("__NAME__", "{gender}_{kind1}_{id}_{collection}_{index}_0") end
        end
        catalog = { image = image, male = gather(MODELS.male), female = gather(MODELS.female) }
        return catalog
    end)

    -- open: a preview tab is open; model: the ped's model, set while it still loads
    local ped, model, gender, open, shown, previewX = nil, nil, "male", false, false, 0.84
    -- a start / delete newer than a start still loading its model wins (each panel action runs in its own thread)
    local gen = 0
    ---@type { id: integer, isProp: boolean, drawable: integer, texture: integer }|nil the slot the last tile dressed
    local dressed = nil
    ---@type AdminPanelPreviewView the view the admin left the preview in
    local view = { yaw = 0.0, span = 1.3, height = 0.5, auto = false, turn = 0, reset = false }
    -- turn added here (a held button, the auto turn) on top of the panel's yaw
    local spin = 0.0

    AdminPanel.OnPreviewView(function(v)
        view = v
        if v.reset then spin = 0.0 end
    end)

    ---@type fun()|nil undoes what the last play left on the ped
    local stopPlay = nil
    -- a play waits for its dict and prop model: a newer play or the ped going meanwhile makes it stale
    local playId = 0
    local function stopPlaying()
        playId = playId + 1
        if stopPlay then stopPlay() end
        stopPlay = nil
    end

    local function deletePed()
        stopPlaying()
        gen = gen + 1
        view.turn = 0
        shown = false
        if ped and DoesEntityExist(ped) then DeleteEntity(ped) end
        ped, model, dressed = nil, nil, nil
    end

    ---@param want integer
    local function startPed(want)
        -- the same model standing or still loading: nothing to do; another one replaces it, even mid load
        if model == want and (not shown or (ped and DoesEntityExist(ped))) then return end
        deletePed()
        local mine = gen
        model = want
        lib.requestModel(want)
        if mine ~= gen then return SetModelAsNoLongerNeeded(want) end
        local made = CreatePed(26, want, 0.0, 0.0, 0.0, 0.0, false, false)
        SetModelAsNoLongerNeeded(want)
        ped, shown = made, true
        SetEntityCollision(made, false, true)
        SetEntityInvincible(made, true)
        NetworkSetEntityInvisibleToNetwork(made, true)
        SetBlockingOfNonTemporaryEvents(made, true)
        SetPedDefaultComponentVariation(made)
        -- stands in the middle of the free screen right of the panel, framed and turned as the admin set it
        CreateThread(function()
            while shown and ped == made and DoesEntityExist(made) do
                if view.turn ~= 0 then
                    spin = (spin + view.turn * TURN_SPEED * GetFrameTime()) % 360.0
                elseif view.auto then
                    spin = (spin + AUTO_SPEED * GetFrameTime()) % 360.0
                end
                -- the depth at which the shown share of the ped fills the screen height, walked along the off-centre
                -- ray through the free area (longer than the depth by 1 / cos of its angle)
                local depth = view.span * PED_HEIGHT / (2.0 * math.tan(math.rad(GetGameplayCamFov()) / 2.0))
                local world, normal = GetWorldCoordFromScreenCoord(previewX, 0.5)
                local _, forward = GetWorldCoordFromScreenCoord(0.5, 0.5)
                local cos = normal.x * forward.x + normal.y * forward.y + normal.z * forward.z
                local middle = world + normal * (depth / math.max(cos, 0.2))
                SetEntityCoords(made, middle.x, middle.y, middle.z - view.height * PED_HEIGHT, false, false, false, true)
                SetEntityHeading(made, GetGameplayCamRot(2).z + 180.0 + view.yaw + spin)
                ForcePedMotionState(made, joaat("MotionState_None"), false, 1, true)
                SetGameplayCamRelativeHeading(0.0)
                Wait(0)
            end
        end)
    end

    AdminPanel.OnTab(function(tabId, info)
        if info and info.previewX then previewX = math.min(math.max(info.previewX, 0.5), 0.95) end
        open = tabId and opts.tabs[tabId] == true or false
        if open then startPed(MODELS[gender]) else deletePed() end
    end)
    AdminPanel.OnClose(function()
        open = false
        deletePed()
    end)
    AddEventHandler("onResourceStop", function(resource)
        if resource == cache.resource then deletePed() end
    end)

    -- the grid's gender switch (values = { gender }) and a tile click (values = { gender, kind, id, collection, index })
    AdminPanel.OnAction(opts.preview, function(data)
        local v = type(data.values) == "table" and data.values or {}
        gender = v.gender == "female" and "female" or "male"
        if open then startPed(MODELS[gender]) end
        local id, index = math.tointeger(tonumber(v.id)), math.tointeger(tonumber(v.index))
        if not ped or not DoesEntityExist(ped) or not id or not index then return { ok = true } end
        local isProp = v.kind == "props"
        -- the slot shown before goes back to what the ped had there
        if dressed then
            if dressed.isProp then
                if dressed.drawable < 0 then ClearPedProp(ped, dressed.id) else SetPedPropIndex(ped, dressed.id, dressed.drawable, dressed.texture, true) end
            else
                SetPedComponentVariation(ped, dressed.id, dressed.drawable, dressed.texture, 0)
            end
        end
        if isProp then
            dressed = { id = id, isProp = true, drawable = GetPedPropIndex(ped, id), texture = GetPedPropTextureIndex(ped, id) }
            SetPedCollectionPropIndex(ped, id, tostring(v.collection or ""), index, 0, true)
        else
            dressed = { id = id, isProp = false, drawable = GetPedDrawableVariation(ped, id), texture = GetPedTextureVariation(ped, id) }
            SetPedCollectionComponentVariation(ped, id, tostring(v.collection or ""), index, 0, 0)
        end
        if opts.play and type(v.play) == "string" and v.play ~= "" then
            stopPlaying()
            local mine, onPed = playId, ped
            local undo = opts.play(onPed, v.play)
            if mine == playId and ped == onPed then
                stopPlay = undo
            elseif undo then
                undo()
            end
        end
        return { ok = true }
    end)
end
