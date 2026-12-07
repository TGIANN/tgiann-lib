--- Normalize collection name: "base", "basegame", "base game" → ""
---@param name string|nil
---@return string
local function normalizeCollection(name)
    if not name or name == "" then return "" end
    local lower = string.lower(name)
    if lower == "base" or lower == "basegame" or lower == "base game" then return "" end
    return name
end

---@param ped number
---@param componentId number
---@param collection string|nil
---@param localIndex number
---@param textureId number
---@param paletteId number|nil
local function endapplyComponent(ped, componentId, collection, localIndex, textureId, paletteId)
    if collection ~= nil then
        collection = normalizeCollection(collection)
        SetPedCollectionComponentVariation(ped, componentId, collection, localIndex, textureId, paletteId or 2)
    else
        SetPedComponentVariation(ped, componentId, localIndex, textureId, paletteId or 2)
    end
end

---@param ped number
---@param propId number
---@param collection string|nil
---@param localIndex number
---@param textureId number
local function applyProp(ped, propId, collection, localIndex, textureId)
    if localIndex < 0 then
        return ClearPedProp(ped, propId)
    end

    if collection ~= nil then
        collection = normalizeCollection(collection)
        SetPedCollectionPropIndex(ped, propId, collection, localIndex, textureId, false)
    else
        SetPedPropIndex(ped, propId, localIndex, textureId, false)
    end
end

---@class ChangeClotheData
---@field isProp? boolean
---@field componentId number
---@field collection? string nil = localIndex is a global drawable id
---@field localIndex number
---@field textureId number
---@field paletteId? number

--- A part without a collection holds a global drawable id: tgiann-clothing takes collection + local index
---@param ped number
---@param item ChangeClotheData
local function toTgiannPart(ped, item)
    local collection, index = item.collection, item.localIndex
    if collection == nil then
        if index < 0 then
            collection = ""
        elseif item.isProp then
            collection = GetPedCollectionNameFromProp(ped, item.componentId, index)
            index = GetPedCollectionLocalIndexFromProp(ped, item.componentId, index)
        else
            collection = GetPedCollectionNameFromDrawable(ped, item.componentId, index)
            index = GetPedCollectionLocalIndexFromDrawable(ped, item.componentId, index)
        end
    end
    return { collection = collection, index = index, texture = item.textureId, palette = item.paletteId }
end

--- Only the given parts: the rest of what the player wears stays on
---@param ped number
---@param data ChangeClotheData[]
local function toTgiannOutfit(ped, data)
    local outfit = { components = {}, props = {} }
    for i = 1, #data do
        local item = data[i]
        local parts = item.isProp and outfit.props or outfit.components
        parts[tonumber(item.componentId)] = toTgiannPart(ped, item)
    end
    return outfit
end

-- with tgiann-clothing a work outfit is a layer of WorkOutfits (client/classes/outfitLayerStack.lua)
AddEventHandler("onResourceStop", function(resource)
    if not IsResourceStarted("tgiann-clothing") then return end
    WorkOutfits:dropOwner(resource)
end)

---Puts a work outfit on the player. With tgiann-clothing it is a layer owned by the calling resource:
---only the given parts change, calling again replaces the resource's outfit, ReloadPlayerSkin takes it off.
---@param data ChangeClotheData[]
function tgiLib.ChangeClothe(ped, data)
    if IsResourceStarted("tgiann-clothing") then
        return WorkOutfits:put(ped, GetInvokingResource() or cache.resource, toTgiannOutfit(ped, data))
    end

    for i = 1, #data do
        local item = data[i]
        if item.isProp then
            applyProp(ped, item.componentId, item.collection, item.localIndex, item.textureId)
        else
            endapplyComponent(ped, item.componentId, item.collection, item.localIndex, item.textureId, item.paletteId)
        end
    end
end

---Takes the calling resource's work outfit off (tgiann-clothing: only its own layer, the others stay on).
function tgiLib.ReloadPlayerSkin()
    if IsResourceStarted("tgiann-clothing") then
        WorkOutfits:takeOff(GetInvokingResource() or cache.resource)
    elseif config.framework == "aicore" then
        AiLib.appearance.reloadSkin()
    elseif IsResourceStarted("illenium-appearance") then
        TriggerEvent("illenium-appearance:client:reloadSkin")
    elseif IsResourceStarted("esx_skin") then
        tgiLib.core.TriggerServerCallback('esx_skin:getPlayerSkin', function(skin)
            TriggerEvent('skinchanger:loadSkin', skin)
        end)
    elseif config.framework == "qb" then
        TriggerServerEvent("qb-clothes:loadPlayerSkin")
        TriggerServerEvent("qb-clothing:loadPlayerSkin")
        TriggerEvent("qb-radialmenu:ResetClothing")
    else
        TriggerEvent("fivem-appearance:client:reloadSkin")
    end
end
