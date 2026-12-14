-- tgiann-lib admin lib: the game side of the outfit block (shared/outfit.lua). Reads what a ped wears by collection,
-- puts an outfit on a ped of this client and shows outfits on two peds in front of the admin.
local Tools = AdminPanel.Tools
local Outfit = AdminPanel.Outfit

local BASE = "base"
local MODEL_GENDER = { [joaat("mp_m_freemode_01")] = "male", [joaat("mp_f_freemode_01")] = "female" }
local GENDER_MODEL = { male = joaat("mp_m_freemode_01"), female = joaat("mp_f_freemode_01") }
-- keys that would reach other scripts (phone, pause menu) while the try peds wait for Backspace
local TRY_BLOCKED = { 177, 194, 199, 200, 202 }

---@param name string|nil
---@return string
local function collectionName(name)
    return (name and name ~= "") and name or BASE
end

---The gender of a freemode ped, nil for any other model
---@param ped integer
---@return "male"|"female"|nil
function Tools.OutfitGender(ped)
    return MODEL_GENDER[GetEntityModel(ped)]
end

---What a ped wears in the given slots, by collection; a prop slot with nothing on is stored as index -1
---@param ped integer
---@param slots? { components?: integer[], props?: integer[] } default: the clothes (no face, no hair)
---@return table { components, props }
function Tools.CaptureOutfit(ped, slots)
    slots = slots or Outfit.CLOTHES
    local out = { components = {}, props = {} }

    for _, id in ipairs(slots.components or {}) do
        local drawable = GetPedDrawableVariation(ped, id)
        out.components[tostring(id)] = {
            collection = collectionName(GetPedCollectionNameFromDrawable(ped, id, drawable)),
            index = math.max(0, GetPedCollectionLocalIndexFromDrawable(ped, id, drawable)),
            texture = math.max(0, GetPedTextureVariation(ped, id)),
        }
    end

    for _, id in ipairs(slots.props or {}) do
        local index = GetPedPropIndex(ped, id)
        if index >= 0 then
            out.props[tostring(id)] = {
                collection = collectionName(GetPedCollectionNameFromProp(ped, id, index)),
                index = math.max(0, GetPedCollectionLocalIndexFromProp(ped, id, index)),
                texture = math.max(0, GetPedPropTextureIndex(ped, id)),
            }
        else
            out.props[tostring(id)] = { collection = BASE, index = -1, texture = 0 }
        end
    end

    return out
end

---@param part table
---@return integer
local function textureOf(part)
    local list = part.textures
    if type(list) == "table" and #list > 0 then return list[math.random(1, #list)] end
    return part.texture or 0
end

---Puts a stored outfit on a ped of this client (preview peds; the player's own character goes through the script)
---@param ped integer
---@param one table { components, props }
function Tools.DressOutfit(ped, one)
    for id, part in pairs(type(one.components) == "table" and one.components or {}) do
        local collection = part.collection == BASE and "" or part.collection
        SetPedCollectionComponentVariation(ped, tonumber(id) --[[@as integer]], collection, part.index, textureOf(part), 0)
    end
    for id, part in pairs(type(one.props) == "table" and one.props or {}) do
        local n = tonumber(id) --[[@as integer]]
        if part.index < 0 then
            ClearPedProp(ped, n)
        else
            SetPedCollectionPropIndex(ped, n, part.collection == BASE and "" or part.collection, part.index, textureOf(part), false)
        end
    end
end

---A global drawable / prop number saved by an older version, as collection + local index. Only a ped of the gender the
---number was saved for reads it right (Tools.WithFreemodePeds).
---@param ped integer
---@param id integer component or prop id
---@param number any the global number; not an integer or out of the ped's range gives nil
---@param isProp? boolean
---@return { collection: string, index: integer }|nil collection "base" for the game's own clothes
function Tools.PartFromDrawable(ped, id, number, isProp)
    if math.type(number) ~= "integer" or number < 0 then return nil end
    local count = isProp and GetNumberOfPedPropDrawableVariations(ped, id) or GetNumberOfPedDrawableVariations(ped, id)
    if number >= count then return nil end
    local collection, index
    if isProp then
        collection, index = GetPedCollectionNameFromProp(ped, id, number), GetPedCollectionLocalIndexFromProp(ped, id, number)
    else
        collection, index = GetPedCollectionNameFromDrawable(ped, id, number), GetPedCollectionLocalIndexFromDrawable(ped, id, number)
    end
    if index < 0 then return nil end
    return { collection = collectionName(collection), index = index }
end

---Runs fn(gender, ped) on a hidden male and a hidden female freemode ped under the admin, then deletes both, also when
---fn fails. For reading looks an older version saved as global numbers (Tools.PartFromDrawable).
---@param fn fun(gender: "male"|"female", ped: integer)
---@return boolean done false when a ped could not be made: a missing ped reads every look as "does not exist", so the
---caller sends nothing then
function Tools.WithFreemodePeds(fn)
    local peds = {}
    local ok, result = pcall(function()
        local coords = GetEntityCoords(cache.ped)
        for gender, model in pairs(GENDER_MODEL) do
            lib.requestModel(model)
            local ped = CreatePed(4, model, coords.x, coords.y, coords.z - 50.0, 0.0, false, false)
            SetModelAsNoLongerNeeded(model)
            if not DoesEntityExist(ped) then return false end
            peds[#peds + 1] = ped
            SetEntityVisible(ped, false, false)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            fn(gender, ped)
        end
        return true
    end)
    for i = 1, #peds do DeleteEntity(peds[i]) end
    if not ok then error(result, 2) end
    return result
end

---@param one any
---@return boolean
local function hasParts(one)
    if type(one) ~= "table" then return false end
    return next(type(one.components) == "table" and one.components or {}) ~= nil or next(type(one.props) == "table" and one.props or {}) ~= nil
end

---Shows the outfits on a male and a female ped in front of the admin until Backspace. naked: the clothes every
---other slot starts from (the script's naked set), so a partial outfit (hair only) is seen on a plain body.
---@param value table { male?, female? }
---@param naked? { male?: table, female?: table }
---@return boolean shown false = no outfit to show
function Tools.TryOutfits(value, naked)
    local peds = {}
    local side = { male = -0.6, female = 0.6 }

    for gender, model in pairs(GENDER_MODEL) do
        local one = value[gender]
        if hasParts(one) then
            lib.requestModel(model)
            local coords = GetOffsetFromEntityInWorldCoords(cache.ped, side[gender], 2.0, 0.0)
            local ped = CreatePed(4, model, coords.x, coords.y, coords.z - 1.0, GetEntityHeading(cache.ped) + 180.0, false, false)
            SetModelAsNoLongerNeeded(model)
            SetPedDefaultComponentVariation(ped)
            local parent = gender == "male" and 0 or 21
            SetPedHeadBlendData(ped, parent, parent, 0, parent, parent, 0, 0.5, 0.5, 0.0, false)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            if naked and hasParts(naked[gender]) then Tools.DressOutfit(ped, naked[gender]) end
            Tools.DressOutfit(ped, one)
            peds[#peds + 1] = ped
        end
    end

    if #peds == 0 then return false end

    exports["tgiann-lib"]:OpenKeyHelpMenu({ { icon = "backspaceKey", label = Tools.Lang().ADMIN_OUTFIT_TRY_CLOSE } })
    while true do
        for i = 1, #TRY_BLOCKED do DisableControlAction(0, TRY_BLOCKED[i], true) end
        if IsDisabledControlJustPressed(0, 194) then break end
        Wait(0)
    end
    exports["tgiann-lib"]:CloseKeyHelpMenu()
    for i = 1, #peds do DeleteEntity(peds[i]) end

    -- the key is let go before the panel takes the focus back
    while IsDisabledControlPressed(0, 194) do
        for i = 1, #TRY_BLOCKED do DisableControlAction(0, TRY_BLOCKED[i], true) end
        Wait(0)
    end
    return true
end

-- built-in actions of the outfit widget: values = { path, gender?, slots?, value?, naked? }
AdminPanel.OnAction("lib:outfitCapture", function(data)
    local values = type(data.values) == "table" and data.values or {}
    local gender = Tools.OutfitGender(cache.ped)
    if not gender then return { ok = false, msgKey = "ADMIN_OUTFIT_NEED_MP" } end
    if values.gender and values.gender ~= gender then
        return { ok = false, msgKey = values.gender == "male" and "ADMIN_OUTFIT_NEED_MALE" or "ADMIN_OUTFIT_NEED_FEMALE" }
    end
    return { ok = true, value = Tools.CaptureOutfit(cache.ped, values.slots), msgKey = "ADMIN_OUTFIT_TAKEN" }
end)

-- the gender row "Take what I wear" may write: checked before the panel asks to replace it
AdminPanel.OnAction("lib:outfitGender", function(data)
    local values = type(data.values) == "table" and data.values or {}
    local gender = Tools.OutfitGender(cache.ped)
    if not gender then return { ok = false, msgKey = "ADMIN_OUTFIT_NEED_MP" } end
    if values.gender and values.gender ~= gender then
        return { ok = false, msgKey = values.gender == "male" and "ADMIN_OUTFIT_NEED_MALE" or "ADMIN_OUTFIT_NEED_FEMALE" }
    end
    return { ok = true }
end)

AdminPanel.OnAction("lib:outfitTry", function(data)
    local values = type(data.values) == "table" and data.values or {}
    local value = type(values.value) == "table" and values.value or {}
    local naked = AdminPanel.hooks.outfitBase and AdminPanel.hooks.outfitBase() or nil
    if not Tools.TryOutfits(value, naked) then return { ok = false, msgKey = "ADMIN_OUTFIT_EMPTY" } end
    return { ok = true }
end)

---Client: the outfit every try ped starts from ({ male?, female? } in the outfit shape), e.g. the script's naked set
---@param fn fun(): table|nil
function AdminPanel.OnOutfitBase(fn) AdminPanel.hooks.outfitBase = fn end
