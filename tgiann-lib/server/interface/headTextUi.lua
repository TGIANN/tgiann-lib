-- Text over a player's head. The text lives in the player's state bag ("tgiHeadText"), so every player sees it, also one
-- who joins later; only the server writes it, after checking what a client sent.

local STATE_KEY = "tgiHeadText"
local MAX_TEXT = 256     -- characters of one text
local MAX_PARTS = 8      -- parts shown side by side
local MAX_COLOR = 32     -- characters of a css color
local MAX_DIST = 50.0    -- meters the text can be seen from
local MAX_OFFSET = 3.0   -- meters from the bone on each axis

---@param value any
---@param limit integer
---@return string?
local function shortString(value, limit)
    if type(value) ~= "string" or #value > limit then return nil end
    return value
end

---@param value any
---@return number
local function offsetAxis(value)
    local n = tonumber(value) or 0.0
    return math.max(-MAX_OFFSET, math.min(MAX_OFFSET, n)) + 0.0
end

---@param part any
---@return HeadTextPart?
local function cleanPart(part)
    if type(part) ~= "table" then return nil end
    local text = shortString(part.text, MAX_TEXT)
    if not text or text == "" then return nil end
    return { text = text, color = shortString(part.color, MAX_COLOR), talkOnly = part.talkOnly == true }
end

---The stored form of a head text: a list of parts, the distance capped, unknown fields dropped
---@param data any
---@return table?
local function cleanData(data)
    if type(data) ~= "table" then return nil end
    local parts = {}
    if type(data.parts) == "table" then
        for i = 1, math.min(#data.parts, MAX_PARTS) do
            parts[#parts + 1] = cleanPart(data.parts[i])
        end
    else
        parts[1] = cleanPart(data)
    end
    if not parts[1] then return nil end

    local dist = tonumber(data.dist) or 10.0
    local bone = tonumber(data.bone)
    local offset = type(data.offset) == "table" and data.offset or nil
    return {
        parts = parts,
        dist = math.max(0.0, math.min(MAX_DIST, dist)) + 0.0,
        bone = bone and math.tointeger(bone) or nil,
        offset = offset and { x = offsetAxis(offset.x), y = offsetAxis(offset.y), z = offsetAxis(offset.z) } or nil,
        disableWhowOnMe = data.disableWhowOnMe == true,
    }
end

---@type table<number, string> player -> server resource that set the text; it goes when that resource stops (a text the
---player's own client set is cleaned by the client)
local owners = {}

---@param src number
---@param data any
---@param owner? string
local function setHeadText(src, data, owner)
    local clean = cleanData(data)
    if not clean then return end
    owners[src] = owner
    Player(src).state:set(STATE_KEY, clean, true)
end

---Shows a text over a player's head to every player in range
---@param src number
---@param data HeadTextData
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.AddHeadTextUi = function(src, data)
    setHeadText(src, data, GetInvokingResource())
end

---Removes the text over a player's head
---@param src number
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.RemoveHeadTextUi = function(src)
    owners[src] = nil
    if Player(src).state[STATE_KEY] == nil then return end
    Player(src).state:set(STATE_KEY, nil, true)
end

RegisterNetEvent("tgiann-lib:headTextUi:server:add")
AddEventHandler("tgiann-lib:headTextUi:server:add", function(data)
    setHeadText(source, data, nil)
end)

AddEventHandler("onResourceStop", function(resource)
    for src, owner in pairs(owners) do
        if owner == resource then tgiLib.RemoveHeadTextUi(src) end
    end
end)

RegisterNetEvent("tgiann-lib:headTextUi:server:remove")
AddEventHandler("tgiann-lib:headTextUi:server:remove", function()
    tgiLib.RemoveHeadTextUi(source)
end)

-- the clients drop the text of a player who left (the bag goes away without a change they see)
AddEventHandler("playerDropped", function()
    tgiLib.RemoveHeadTextUi(source)
end)
