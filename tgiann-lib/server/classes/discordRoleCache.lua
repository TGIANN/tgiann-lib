---Discord roles of a user per guild for `ms` milliseconds (false: not in that guild). Off while
---configCore.discordConfig.cacheDiscordRoles is false. Also keeps the last roles Discord gave for an hour (stand-ins
---while Discord rate limits, fails or the lookup queue is long) and the time member lookups wait until.
---@class DiscordRoleCache : OxClass
---@field ms integer
---@field users table<string, table<string, table | false>> user id -> guild id -> roles
---@field known table<string, { roles: table, at: integer }> "user:guild" -> last roles Discord answered with
---@field blockedUntil integer GetGameTimer() before which Discord is not asked
DiscordRoleCache = Class("DiscordRoleCache")

local KNOWN_MS = 60 * 60 * 1000 -- last roles older than this are not used as stand-ins any more
local KNOWN_SWEEP_MS = 10 * 60 * 1000

---@param ms integer
function DiscordRoleCache:constructor(ms)
    self.ms = ms
    self.users = {}
    self.known = {}
    self.blockedUntil = 0
    CreateThread(function()
        while true do
            Wait(KNOWN_SWEEP_MS)
            local now = GetGameTimer()
            for key, entry in pairs(self.known) do
                if now - entry.at >= KNOWN_MS then self.known[key] = nil end
            end
        end
    end)
end

---@param ms number
function DiscordRoleCache:block(ms)
    self.blockedUntil = math.max(self.blockedUntil, GetGameTimer() + math.floor(ms))
end

---@return integer # ms until Discord may be asked again (0: now)
function DiscordRoleCache:blockedFor()
    return math.max(self.blockedUntil - GetGameTimer(), 0)
end

---@param user string
---@param guild string
---@return table?
function DiscordRoleCache:lastKnown(user, guild)
    local entry = self.known[user .. ":" .. guild]
    if not entry or GetGameTimer() - entry.at >= KNOWN_MS then return nil end
    return entry.roles
end

---@param user string # User ID
---@param guild string # Guild ID
---@return table|nil|false # Returns roles or nil if not cached
function DiscordRoleCache:get(user, guild)
    if not configCore.discordConfig.cacheDiscordRoles then return end
    assert(type(user) == "string", "getCachedUser requires user ID to be a string")
    assert(type(guild) == "string", "getCachedUser requires guild ID to be a string")
    return self.users[user] and self.users[user][guild]
end

---@param user string # User ID
---@param guild string # Guild ID
---@param roles table|false # Roles in guild or false if not in it
function DiscordRoleCache:set(user, guild, roles)
    self.known[user .. ":" .. guild] = roles and { roles = roles, at = GetGameTimer() } or nil
    if not configCore.discordConfig.cacheDiscordRoles then return end
    assert(type(user) == "string", "setCachedUser requires user ID to be a string")
    assert(type(guild) == "string", "setCachedUser requires guild ID to be a string")
    assert(type(roles) == "table" or roles == false, "setCachedUser requires roles to be a table")

    local guilds = self.users[user] or {}
    self.users[user] = guilds
    guilds[guild] = roles
    SetTimeout(self.ms, function()
        -- a newer answer for the same user keeps its own expiry
        local current = self.users[user]
        if not current or current[guild] ~= roles then return end
        current[guild] = nil
        if not next(current) then self.users[user] = nil end
    end)
end
