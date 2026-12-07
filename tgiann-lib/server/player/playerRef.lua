---What a script's tgiLib.getPlayer (lib/player.lua) builds its player from: nil when the server id has no loaded
---character. Only these three fields cross the export, not the framework's player object.
---@param source integer|string server id
---@return { source: integer, cid: string, tgiPlayer: true }?
function tgiLib.getPlayerRef(source)
    local get = tgiLib.getFrameworkPlayer
    local player = get and get(tonumber(source))
    if not player then return nil end
    return { source = tgiLib.getSource(player), cid = tgiLib.getCid(player), tgiPlayer = true }
end

---The framework's player behind a TgiPlayer (lib/player.lua getFrameworkPlayer): nil when the server id has no
---character now, or another one than the TgiPlayer was made for.
---@param ref { source: integer, cid: string }
---@return table?
function tgiLib.getFrameworkPlayerOf(ref)
    local get = tgiLib.getFrameworkPlayer
    local player = type(ref) == "table" and get and get(tonumber(ref.source))
    if not player or tgiLib.getCid(player) ~= ref.cid then return nil end
    return player
end
