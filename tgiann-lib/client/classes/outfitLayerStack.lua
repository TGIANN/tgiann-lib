---Work outfits put on through the lib with tgiann-clothing (client/player/changeClothe.lua), oldest first.
---tgiann-clothing keeps the player's own outfit; the layers sit on top of it in this order, so a script taking its
---outfit off leaves the others on instead of dropping to the own clothes.
---@class OutfitLayerStack : OxClass
---@field layers { owner: string, data: table }[] owner resource + tgiann outfit
---@field outsideLook? table look of a work outfit that was already on (put on outside the lib) when the first layer went on
OutfitLayerStack = Class("OutfitLayerStack")

function OutfitLayerStack:constructor()
    self.layers = {}
    self.outsideLook = nil
end

---Puts the owner's outfit on, or swaps it when the owner already has one
---@param ped number
---@param owner string resource
---@param outfit table tgiann outfit (only the parts that change)
function OutfitLayerStack:put(ped, owner, outfit)
    local clothing = exports["tgiann-clothing"]
    self:_dropStale()

    local i = self:_find(owner)
    if i then
        -- the resource swaps its outfit: the parts of the old one must come off
        self.layers[i].data = outfit
        return self:_rebuild()
    end

    -- already in a work outfit that was put on outside the lib: its look is kept to come back to
    -- (one left over from before a reconnect is not: the job puts it on again and takes it off)
    if #self.layers == 0 and clothing:ScriptClotheIsActive(true) then
        local skin = clothing:GetPedSkinData(ped)
        self.outsideLook = skin and { components = skin.components, props = skin.props } or nil
    end
    self.layers[#self.layers + 1] = { owner = owner, data = outfit }
    return clothing:ChangeScriptClothe(outfit)
end

---Takes the owner's outfit off; the other layers stay on
---@param owner string resource
function OutfitLayerStack:takeOff(owner)
    local clothing = exports["tgiann-clothing"]
    self:_dropStale()
    if not clothing:ScriptClotheIsActive() then return end
    local i = self:_find(owner)
    if i then
        table.remove(self.layers, i)
        return self:_rebuild()
    end
    -- no layers: the outfit was put on outside the lib
    if #self.layers == 0 then clothing:ChangeScriptClothe() end
end

---A stopped resource's outfit comes off
---@param resource string
function OutfitLayerStack:dropOwner(resource)
    local i = self:_find(resource)
    if not i then return end
    table.remove(self.layers, i)
    self:_rebuild()
end

---@private
---@param owner string
---@return integer?
function OutfitLayerStack:_find(owner)
    for i = 1, #self.layers do
        if self.layers[i].owner == owner then return i end
    end
end

---Layers are forgotten when no work outfit is on any more (taken off outside the lib, skin reset)
---@private
function OutfitLayerStack:_dropStale()
    if (#self.layers > 0 or self.outsideLook) and not exports["tgiann-clothing"]:ScriptClotheIsActive() then
        self.layers, self.outsideLook = {}, nil
    end
end

---Own outfit, then the outside work outfit, then every layer in order
---@private
function OutfitLayerStack:_rebuild()
    local clothing = exports["tgiann-clothing"]
    clothing:ChangeScriptClothe()
    if self.outsideLook then clothing:ChangeScriptClothe(self.outsideLook) end
    if #self.layers == 0 then self.outsideLook = nil end
    for i = 1, #self.layers do clothing:ChangeScriptClothe(self.layers[i].data) end
end

WorkOutfits = OutfitLayerStack:new()
