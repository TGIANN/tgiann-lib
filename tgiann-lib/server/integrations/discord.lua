--https://github.com/JaredScar/Badger_Discord_API/blob/main/server.lua#L85
local FormattedToken = "Bot " .. configCore.discordConfig.botToken
local connected = false

---Calls the Discord API with the bot token and waits for the answer
---@param method string
---@param endpoint string
---@param jsondata string|table json body (an empty table: none)
---@param reason? string audit log reason
---@return table answer { data, code, headers, errorData }
local function DiscordRequest(method, endpoint, jsondata, reason)
    local p = promise.new()

    PerformHttpRequest("https://discord.com/api/" .. endpoint, function(errorCode, resultData, resultHeaders, errorData)
        p:resolve({ data = resultData, code = errorCode, headers = resultHeaders, errorData = errorData })
    end, method, #jsondata > 0 and jsondata or "", { ["Content-Type"] = "application/json", ["Authorization"] = FormattedToken, ['X-Audit-Log-Reason'] = reason })

    return Citizen.Await(p)
end

---@return string
local function GetGuildId()
    return tostring(configCore.discordConfig.guildId)
end

local roleCache = DiscordRoleCache:new((configCore.discordConfig.cacheDiscordRolesTime or 60) * 1000)
local ERROR_BACKOFF_MS = 5000 -- no member lookups this long after a Discord error or no answer

local MAX_RETRY_AFTER_S = 60 -- a longer wait asked for is not trusted (the body's unit differs between API versions)

---Seconds Discord asked to wait in a 429 answer: the Retry-After header (always seconds) first, then the body
---@param answer table DiscordRequest answer
---@return number
local function retryAfter(answer)
    local seconds
    if type(answer.headers) == "table" then
        seconds = tonumber(answer.headers["Retry-After"] or answer.headers["retry-after"])
    end
    if not seconds then
        local jsonPart = type(answer.errorData) == "string" and answer.errorData:match("HTTP 429:%s*(%{.*%})")
        local ok, body = pcall(json.decode, jsonPart or "")
        seconds = ok and type(body) == "table" and tonumber(body.retry_after) or nil
    end
    return math.min(math.max(seconds or 5, 0), MAX_RETRY_AFTER_S)
end

---@param answer table DiscordRequest answer
---@param name string header name as Discord writes it
---@return string?
local function header(answer, name)
    local headers = answer.headers
    if type(headers) ~= "table" then return nil end
    return headers[name] or headers[name:lower()]
end

---The last answer used up the route's rate limit bucket: wait until Discord resets it, before a 429 comes
---@param answer table DiscordRequest answer
local function respectRateLimit(answer)
    if tonumber(header(answer, "X-RateLimit-Remaining")) ~= 0 then return end
    local resetAfter = tonumber(header(answer, "X-RateLimit-Reset-After")) or 1
    roleCache:block(math.min(math.max(resetAfter, 0), MAX_RETRY_AFTER_S) * 1000)
end

local MAX_429_TRIES = 3

---Asks Discord for one member; only the lookup queue calls it, one at a time
---@param user string
---@param guild string
---@return string[] roles
---@return boolean inGuild
local function fetchMember(user, guild)
    local endpoint = ("guilds/%s/members/%s"):format(guild, user)
    local member
    for _ = 1, MAX_429_TRIES do
        local wait = roleCache:blockedFor()
        if wait > 0 then Wait(wait) end
        member = DiscordRequest("GET", endpoint, {})
        respectRateLimit(member)
        if member.code ~= 429 then break end
        roleCache:block(retryAfter(member) * 1000)
    end

    if member.code == 404 then
        roleCache:set(user, guild, false)
        return {}, false
    end
    if member.code ~= 200 then
        if member.code ~= 429 then roleCache:block(ERROR_BACKOFF_MS) end
        local known = roleCache:lastKnown(user, guild)
        return known or {}, known ~= nil
    end

    local ok, data = pcall(json.decode, member.data)
    local roles = ok and type(data) == "table" and type(data.roles) == "table" and data.roles or {}
    roleCache:set(user, guild, roles)
    return roles, true
end

-- Member lookups run one after another in one queue, so a server start where every player asks at once does not end
-- in a 429 storm. A user already waiting is asked once for everyone who wants it.
local QUEUE_WAIT_MS = 15000 -- a caller waits at most this long; the lookup still finishes and fills the cache
---@type table<integer, string> "user:guild" keys in asking order
local queue = {}
local queueHead, queueTail = 1, 0
---@type table<string, { user: string, guild: string, waiters: (fun(roles: string[], inGuild: boolean))[] }>
local queued = {}
local queueRunning = false

local function runQueue()
    if queueRunning then return end
    queueRunning = true
    CreateThread(function()
        while queueHead <= queueTail do
            local key = queue[queueHead]
            queue[queueHead] = nil
            queueHead += 1
            local job = queued[key]
            local ok, roles, inGuild = pcall(fetchMember, job.user, job.guild)
            queued[key] = nil
            if not ok then
                lib.print.error(("Discord member lookup failed: %s"):format(roles))
                roles, inGuild = {}, false
            end
            for i = 1, #job.waiters do job.waiters[i](roles, inGuild) end
        end
        queue, queueHead, queueTail = {}, 1, 0
        queueRunning = false
    end)
end

---@param user string
---@param guild string
---@param waiter? fun(roles: string[], inGuild: boolean)
local function enqueue(user, guild, waiter)
    local key = user .. ":" .. guild
    local job = queued[key]
    if not job then
        job = { user = user, guild = guild, waiters = {} }
        queued[key] = job
        queueTail += 1
        queue[queueTail] = key
    end
    if waiter then job.waiters[#job.waiters + 1] = waiter end
    runQueue()
end

---@return string[] # Roles in guild
---@return boolean # In discord
local function GetUserRolesInGuild(user, guild)
    assert(type(user) == "string" or type(user) == "number", "GetUserRolesInGuild requires user ID to be a string or number")
    assert(type(guild) == "string" or type(guild) == "number", "GetUserRolesInGuild requires guild ID to be a string or number")

    user = tostring(user)
    guild = tostring(guild)

    -- Check for cached roles
    local cachedRoles = roleCache:get(user, guild)
    if cachedRoles ~= nil then
        -- false = not in the guild: callers get an empty list, never `false`
        return cachedRoles or {}, cachedRoles ~= false
    end

    -- Discord is limiting or the queue is busy: the last roles Discord gave stand in now, the queue refreshes them
    local known = roleCache:lastKnown(user, guild)
    if known and (queueRunning or roleCache:blockedFor() > 0) then
        enqueue(user, guild)
        return known, true
    end

    local p, settled = promise.new(), false
    ---@param roles string[]
    ---@param inGuild boolean
    local function settle(roles, inGuild)
        if settled then return end
        settled = true
        p:resolve({ roles, inGuild })
    end
    enqueue(user, guild, settle)
    SetTimeout(QUEUE_WAIT_MS, function()
        local stale = roleCache:lastKnown(user, guild)
        settle(stale or {}, stale ~= nil)
    end)
    local answer = Citizen.Await(p)
    return answer[1], answer[2]
end
Export("GetUserRolesInGuild", GetUserRolesInGuild)

---@param src number # Player source
---@return string[] # Roles in guild
---@return boolean # In discord
tgiLib.GetDiscordRoles = function(src)
    if not connected then return {}, false end
    local discordId = GetPlayerIdentifierByType(tostring(src), "discord")

    if discordId then
        local guildId = GetGuildId()
        return GetUserRolesInGuild(string.gsub(discordId, "discord:", ""), guildId)
    else
        return {}, false
    end
end
Export("GetDiscordRoles", tgiLib.GetDiscordRoles)

-- Scripts ask for a player's roles from the character screen on: the lookup starts while the player still loads in,
-- so after a restart the queue has mostly caught up by then and nobody gets an empty list for waiting too long
AddEventHandler("playerConnecting", function()
    if not connected then return end
    local discordId = GetPlayerIdentifierByType(tostring(source), "discord")
    if not discordId then return end
    local user, guild = (string.gsub(discordId, "discord:", "")), tostring(GetGuildId())
    if roleCache:get(user, guild) ~= nil or roleCache:lastKnown(user, guild) then return end
    enqueue(user, guild)
end)

---@param channelId string
---@param limit? number
---@param after? string # Message ID to fetch messages after
---@return table[]|nil
tgiLib.GetDiscordChannelMessages = function(channelId, limit, after)
    if not connected then return nil end
    limit = limit or 50
    local endpoint = ("channels/%s/messages?limit=%s"):format(channelId, limit)

    if after then
        endpoint = endpoint .. ("&after=%s"):format(after)
    end

    local messages = DiscordRequest("GET", endpoint, {})

    if messages.code ~= 200 then
        return nil
    end

    local data = json.decode(messages.data)
    return data
end

CreateThread(function()
    if configCore.discordConfig.disabledWarningMessage then return end

    local scripts = { "tgiann-multichar", "tgiann-radio-v2", "tgiann-esc" }
    local discordScripts = false
    for i = 1, #scripts do
        if GetResourceState(scripts[i]) ~= "missing" then
            discordScripts = true
            break
        end
    end

    local botToken = configCore.discordConfig.botToken
    local guildId = configCore.discordConfig.guildId

    if not botToken or botToken == "" or not guildId or guildId == "" then
        if not discordScripts then return end
        lib.print.warn("========== DISCORD CONNECTION FAILED ==========")
        lib.print.warn("")
        lib.print.warn("REASON: Bot Token or Guild ID is empty!")
        lib.print.warn("")
        lib.print.warn("HOW TO FIX:")
        lib.print.warn("  1. Open the file: tgiann-lib/configs/discordConfig.lua")
        lib.print.warn("  2. Set 'guildId' to your Discord server ID")
        lib.print.warn("     -> Right click your server name in Discord > 'Copy Server ID'")
        lib.print.warn("  3. Set 'botToken' to your Discord bot token")
        lib.print.warn("     -> Go to https://discord.com/developers/applications")
        lib.print.warn("     -> Select your bot > Bot tab > 'Reset Token' > Copy it")
        lib.print.warn("  4. Make sure the bot is ADDED to your Discord server")
        lib.print.warn("     -> OAuth2 tab > URL Generator > Select 'bot' scope > Copy URL > Open in browser")
        lib.print.warn("  5. Restart the server after making changes")
        lib.print.warn("")
        lib.print.warn("WHY IS THIS NEEDED?")
        lib.print.warn("  These scripts use Discord roles: tgiann-multichar, tgiann-radio-v2, tgiann-esc")
        lib.print.warn("  Without a Discord connection, role-based features will NOT work.")
        lib.print.warn("")
        lib.print.warn("If you don't use Discord role features, you can ignore this warning and disable from the config file.")
        lib.print.warn("=================================================")
        return
    end

    local mguild = DiscordRequest("GET", "guilds/" .. guildId, {})
    if mguild.code == 200 then
        local data = json.decode(mguild.data)
        lib.print.info("Successful connection to Guild: " .. data.name .. " (" .. data.id .. ")")
        connected = true
    else
        if not discordScripts then return end

        local errorData = mguild.data and json.decode(mguild.data)

        lib.print.warn("========== DISCORD CONNECTION FAILED ==========")
        lib.print.warn("")

        if mguild.code == 401 then
            lib.print.warn("REASON: Bot Token is INVALID! (Error 401 - Unauthorized)")
            lib.print.warn("")
            lib.print.warn("HOW TO FIX:")
            lib.print.warn("  1. Open the file: tgiann-lib/configs/discordConfig.lua")
            lib.print.warn("  2. Go to https://discord.com/developers/applications")
            lib.print.warn("  3. Select your bot application > Go to 'Bot' tab")
            lib.print.warn("  4. Click 'Reset Token' and copy the NEW token")
            lib.print.warn("  5. Paste it into the 'botToken' field in discordConfig.lua")
            lib.print.warn("  6. IMPORTANT: Do NOT include 'Bot ' at the start - just paste the token as-is")
            lib.print.warn("  7. Restart the server after making changes")
        elseif mguild.code == 403 then
            lib.print.warn("REASON: Bot does NOT have permission to access this server! (Error 403 - Forbidden)")
            lib.print.warn("")
            lib.print.warn("HOW TO FIX:")
            lib.print.warn("  1. Make sure the bot is ADDED to your Discord server")
            lib.print.warn("     -> Go to https://discord.com/developers/applications")
            lib.print.warn("     -> Select your bot > OAuth2 tab > URL Generator")
            lib.print.warn("     -> Check 'bot' scope > Copy the generated URL > Open in browser > Add to your server")
            lib.print.warn("  2. Make sure 'guildId' in discordConfig.lua matches your Discord server ID")
            lib.print.warn("     -> Right click your server name in Discord > 'Copy Server ID'")
            lib.print.warn("  3. Make sure 'Server Members Intent' is ENABLED in your bot settings")
            lib.print.warn("     -> Discord Developer Portal > Your Bot > Bot tab > Enable 'Server Members Intent'")
            lib.print.warn("  4. Restart the server after making changes")
        elseif mguild.code == 404 then
            lib.print.warn("REASON: Discord server (Guild) NOT FOUND! (Error 404 - Not Found)")
            lib.print.warn("")
            lib.print.warn("HOW TO FIX:")
            lib.print.warn("  1. Open the file: tgiann-lib/configs/discordConfig.lua")
            lib.print.warn("  2. Check if 'guildId' is correct")
            lib.print.warn("     -> Right click your server name in Discord > 'Copy Server ID'")
            lib.print.warn("  3. Make sure the bot is a MEMBER of that Discord server")
            lib.print.warn("  4. Restart the server after making changes")
        elseif mguild.code == 0 then
            lib.print.warn("REASON: Could not connect to Discord API! (Error 0 - No Response)")
            lib.print.warn("")
            lib.print.warn("HOW TO FIX:")
            lib.print.warn("  1. Check your server's internet connection")
            lib.print.warn("  2. Make sure discord.com is not blocked by your firewall/host")
            lib.print.warn("  3. Try restarting the server - this may be a temporary issue")
        else
            lib.print.warn(("REASON: Unexpected error! (Error code: %s)"):format(tostring(mguild.code)))
            if errorData and errorData.message then
                lib.print.warn("  Discord says: " .. errorData.message)
            end
            lib.print.warn("")
            lib.print.warn("HOW TO FIX:")
            lib.print.warn("  1. Open the file: tgiann-lib/configs/discordConfig.lua")
            lib.print.warn("  2. Double check both 'botToken' and 'guildId' are correct")
            lib.print.warn("  3. Make sure the bot is added to your Discord server")
            lib.print.warn("  4. Restart the server after making changes")
        end

        lib.print.warn("")
        lib.print.warn("CONFIG FILE: tgiann-lib/configs/discordConfig.lua")
        lib.print.warn("AFFECTED SCRIPTS: tgiann-multichar, tgiann-radio-v2, tgiann-esc")
        lib.print.warn("Without a Discord connection, role-based features will NOT work.")
        lib.print.warn("")
        lib.print.warn("If you don't use Discord role features, you can ignore this warning and disable from the config file.")
        lib.print.warn("=================================================")
    end
end)
