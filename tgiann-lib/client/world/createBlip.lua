---@class TgiBlipData
---@field coords vector3|vector4|{ x: number, y: number, z: number }
---@field sprite integer
---@field color integer
---@field scale number
---@field label string
---@field shortRange? boolean shown only near the player on the minimap, default true
---@field display? integer SetBlipDisplay id, left as the game sets it when omitted

---A map blip at a point. It runs in the calling script (init.lua), so the blip is that script's and goes when it stops.
---@param data TgiBlipData
---@return integer blip
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.CreateBlip = function(data)
    local coords = data.coords
    local blip = AddBlipForCoord(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0)
    SetBlipSprite(blip, data.sprite)
    SetBlipColour(blip, data.color)
    SetBlipScale(blip, data.scale + 0.0)
    if data.display then SetBlipDisplay(blip, data.display) end
    SetBlipAsShortRange(blip, data.shortRange ~= false)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentSubstringPlayerName(data.label or "")
    EndTextCommandSetBlipName(blip)
    return blip
end
