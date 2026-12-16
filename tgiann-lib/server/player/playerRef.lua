---What a script's tgiLib.getPlayer (lib/player.lua) builds its player from: nil when the server id has no loaded
---character. Only these three fields cross the export, not the framework's player object.
---@param source integer|string|nil server id (nil gives nil)
---@return { source: integer, cid: string, tgiPlayer: true }?
function tgiLib.getPlayerRef(source)
    local get, id = tgiLib.getFrameworkPlayer, tonumber(source)
    local player = get and id and get(id)
    if not player then return nil end
    return { source = tgiLib.getSource(player), cid = tgiLib.getCid(player), tgiPlayer = true }
end

---The framework's player behind a TgiPlayer (lib/player.lua getFrameworkPlayer): nil when the server id has no
---character now, or another one than the TgiPlayer was made for.
---@param ref { source: integer, cid: string }
---@return table?
function tgiLib.getFrameworkPlayerOf(ref)
    local get, id = tgiLib.getFrameworkPlayer, type(ref) == "table" and tonumber(ref.source)
    local player = get and id and get(id)
    if not player or tgiLib.getCid(player) ~= ref.cid then return nil end
    return player
end
