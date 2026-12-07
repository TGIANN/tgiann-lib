-- Text over players' heads. The server keeps each player's text in their state bag ("tgiHeadText", see
-- server/interface/headTextUi.lua); this side follows those bags into HeadTexts (client/classes/headTextBoard.lua),
-- which draws the texts in range while there are any.

local STATE_KEY = "tgiHeadText"

---@class HeadTextPart
---@field text string
---@field color? string css color of this part
---@field talkOnly? boolean shown only while the player talks

---@class HeadTextData
---@field text? string the whole text (a single part); `parts` wins when both are given
---@field parts? HeadTextPart[] pieces shown side by side, each with its own color / talkOnly
---@field color? string css color of `text`
---@field talkOnly? boolean `text` is shown only while the player talks
---@field dist number meters the text is visible from
---@field bone? number ped bone the text sits on (default SKEL_Head)
---@field offset? vector3|{x: number, y: number, z: number} offset from the bone (default 0.3 over the head)
---@field disableWhowOnMe? boolean the player does not see his own text
---@field cd? number legacy, ignored
---@field showTime? number legacy, ignored

---@class HeadTextEntry
---@field parts HeadTextPart[]
---@field dist number
---@field bone integer
---@field offset vector3

---@type string? the resource that set this player's text: it goes when that resource stops
local ownerResource = nil

---Shows a text over the player's head to every player in range (the server checks it)
---@param data HeadTextData
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.AddHeadTextUi = function(data)
    ownerResource = GetInvokingResource()
    TriggerServerEvent("tgiann-lib:headTextUi:server:add", data)
end

---Removes the text over the player's head
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.RemoveHeadTextUi = function()
    ownerResource = nil
    TriggerServerEvent("tgiann-lib:headTextUi:server:remove")
end

AddEventHandler("onClientResourceStop", function(resource)
    if resource == ownerResource then tgiLib.RemoveHeadTextUi() end
end)

AddStateBagChangeHandler(STATE_KEY, nil, function(bagName, _, value)
    local serverId = tonumber(bagName:match("^player:(%d+)$"))
    if serverId then HeadTexts:set(serverId --[[@as integer]], value) end
end)

-- texts set before this resource started on this client: the handler only sees later changes
for _, player in ipairs(GetActivePlayers()) do
    local serverId = GetPlayerServerId(player)
    HeadTexts:set(serverId, Player(serverId).state[STATE_KEY])
end
