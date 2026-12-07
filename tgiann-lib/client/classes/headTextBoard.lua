local DEFAULT_BONE = 31086                    -- SKEL_Head
local DEFAULT_OFFSET = vector3(0.3, 0.0, 0.0) -- the head bone's x axis points up: just over the hair
local MAX_RENDER_DIST = 30.0                  -- camera distance the text shrinks over
local MIN_SCALE = 0.3
local IDLE_MS = 500                           -- check interval while no text is in range; every frame while one is

---The texts over players' heads this client knows (from the players' state bags, client/interface/headTextUi.lua)
---and the loop that draws the ones in range. The loop runs only while there are texts.
---@class HeadTextBoard : OxClass
---@field list table<integer, HeadTextEntry> server id -> text
---@field interval? number the draw loop
---@field wait integer the loop's current interval
---@field uiHasData boolean the NUI shows texts now
HeadTextBoard = Class("HeadTextBoard")

function HeadTextBoard:constructor()
    self.list = {}
    self.interval = nil
    self.wait = IDLE_MS
    self.uiHasData = false
end

---Sets or clears a player's text
---@param serverId integer
---@param value table? what the server stored, nil = no text
function HeadTextBoard:set(serverId, value)
    if type(value) ~= "table" or type(value.parts) ~= "table" or (value.disableWhowOnMe and serverId == cache.serverId) then
        self.list[serverId] = nil
        return
    end
    local offset = value.offset
    self.list[serverId] = {
        parts = value.parts,
        dist = tonumber(value.dist) or 10.0,
        bone = value.bone or DEFAULT_BONE,
        offset = offset and vector3(offset.x + 0.0, offset.y + 0.0, offset.z + 0.0) or DEFAULT_OFFSET,
    }
    if not self.interval then
        self.wait = IDLE_MS
        self.interval = SetInterval(function() self:_draw() end, IDLE_MS)
    end
end

---@param player number
---@return boolean
local function isTalking(player)
    return NetworkIsPlayerTalking(player) or MumbleIsPlayerTalking(player)
end

---@param entry HeadTextEntry
---@param player number
---@return HeadTextPart[]
local function visibleParts(entry, player)
    local out = {}
    local talking
    for _, part in ipairs(entry.parts) do
        if part.talkOnly then
            if talking == nil then talking = isTalking(player) end
            if talking then out[#out + 1] = part end
        else
            out[#out + 1] = part
        end
    end
    return out
end

---@private
---@param uiData table[]
function HeadTextBoard:_send(uiData)
    if uiData[1] then
        self.uiHasData = true
        SendUiMessage("headTextUi", uiData)
    elseif self.uiHasData then
        self.uiHasData = false
        SendUiMessage("headTextUi", {})
    end
end

---@private
function HeadTextBoard:_draw()
    if not next(self.list) then
        ClearInterval(self.interval --[[@as number]])
        self.interval = nil
        self:_send({})
        return
    end

    local uiData = {}
    if not IsPauseMenuActive() then
        local playerCoords = GetEntityCoords(cache.ped)
        local camCoords = GetGameplayCamCoord()
        for serverId, entry in pairs(self.list) do
            local player = GetPlayerFromServerId(serverId)
            if player ~= -1 then
                local ped = GetPlayerPed(player)
                local offset = entry.offset
                local headCoords = GetPedBoneCoords(ped, entry.bone, offset.x, offset.y, offset.z)
                if #(headCoords - playerCoords) <= entry.dist and IsEntityVisible(ped) then
                    local parts = visibleParts(entry, player)
                    if parts[1] then
                        local onScreen, x, y = GetScreenCoordFromWorldCoord(headCoords.x, headCoords.y, headCoords.z)
                        if onScreen then
                            local scale = math.max(MIN_SCALE, 1.0 - #(camCoords - headCoords) / MAX_RENDER_DIST)
                            uiData[#uiData + 1] = { playerSrc = serverId, x = x, y = y, scale = scale, parts = parts }
                        end
                    end
                end
            end
        end
    end
    self:_send(uiData)

    local wait = uiData[1] and 0 or IDLE_MS
    if wait ~= self.wait then
        self.wait = wait
        SetInterval(self.interval --[[@as number]], wait)
    end
end

HeadTexts = HeadTextBoard:new()
