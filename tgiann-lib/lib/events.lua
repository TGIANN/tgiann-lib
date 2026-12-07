-- Player lifecycle on the client, the same on ESX, QBCore / Qbox and ai-core. Add it to client_scripts (or
-- shared_scripts) after @ox_lib/init.lua, instead of listening to esx:playerLoaded, QBCore:Client:OnPlayerLoaded...:
--     "@tgiann-lib/lib/events.lua",
--
--     OnPlayerLoaded(fn)   fn(playerData) when the character is loaded; 2.5 s after the call when it already is
--     OnPlayerLogout(fn)   fn() when the player leaves the character (logout, character switch)
--     OnJobUpdate(fn)      fn(job) when the job, its grade or the duty changes
--     OnPlayerDeath(fn)    fn(dead) true when the player dies, false when revived / respawned
--     OnMoneyChange(fn)    fn(account, amount) the new balance of an account ("cash", "bank", ...)
--
-- The handlers live in the calling script, so nothing stays behind in tgiann-lib when that script stops. A load is
-- reported once: tgiann-lib sending the load event again (it does when a tgiann script starts) does not run them twice.

if IsDuplicityVersion() then return end

-- tgiann-lib loads this file itself and calls its own functions; every other script goes through the exports
local inLib = cache.resource == "tgiann-lib"

---@return boolean
local function isPlayerLoaded()
    if inLib then return IsPlayerLoaded() end
    return exports["tgiann-lib"]:IsPlayerLoaded()
end

---@return table?
local function getPlayerData()
    if inLib then return GetPlayerData() end
    return exports["tgiann-lib"]:getPlayerData()
end

---@type boolean? nil until the first handler asks
local loaded
local loadedHandlers = {}
local logoutHandlers = {}
local jobHandlers = {}
local deathHandlers = {}
local moneyHandlers = {}

---Each handler in its own thread, as separate event handlers would run: one that waits does not hold up the others
---@param handlers function[]
---@param ... any
local function run(handlers, ...)
    for i = 1, #handlers do
        local handler, args = handlers[i], table.pack(...)
        CreateThread(function()
            local ok, err = pcall(handler, table.unpack(args, 1, args.n))
            if not ok then lib.print.error(err) end
        end)
    end
end

-- the death scripts send "alive" again on every spawn and revive: only a change reaches the handlers
local lastDead = false

-- changes on every load and logout: a delayed first run is dropped when either happened in between
local session = 0

AddEventHandler("tgiLib:Client:OnPlayerLoaded", function(playerData)
    if loaded then return end
    loaded = true
    session = session + 1
    run(loadedHandlers, playerData)
end)

AddEventHandler("tgiLib:Client:OnPlayerLogout", function()
    loaded = false
    session = session + 1
    run(logoutHandlers)
end)

AddEventHandler("tgiLib:Client:OnJobUpdate", function(job)
    run(jobHandlers, job)
end)

AddEventHandler("tgiLib:playerdead", function(value)
    local dead = value ~= nil and value ~= false
    if dead == lastDead then return end
    lastDead = dead
    run(deathHandlers, dead)
end)

AddEventHandler("tgiLib:Client:OnMoneyChange", function(account, amount)
    run(moneyHandlers, account, amount)
end)

-- a script that starts while the character is loaded (restart) gets its first run after the same delay as the
-- load event tgiann-lib sends again, so its NUI page has loaded before the handler sends to it
local ALREADY_LOADED_DELAY = 2500

---Runs fn when the character is loaded; 2.5 s after the call when it already is (script restarted)
---@param fn fun(playerData: table)
function OnPlayerLoaded(fn)
    loadedHandlers[#loadedHandlers + 1] = fn
    if loaded == nil then loaded = isPlayerLoaded() end
    if not loaded then return end
    local at = session
    SetTimeout(ALREADY_LOADED_DELAY, function()
        if loaded and session == at then run({ fn }, getPlayerData()) end
    end)
end

---Runs fn when the player leaves the character (logout, character switch)
---@param fn fun()
function OnPlayerLogout(fn)
    logoutHandlers[#logoutHandlers + 1] = fn
end

---Runs fn when the player's job, its grade or the duty changes
---@param fn fun(job: table)
function OnJobUpdate(fn)
    jobHandlers[#jobHandlers + 1] = fn
end

---Runs fn when the player dies (true) or is revived / respawns (false)
---@param fn fun(dead: boolean)
function OnPlayerDeath(fn)
    deathHandlers[#deathHandlers + 1] = fn
end

---Runs fn with the new balance whenever an account's money changes
---@param fn fun(account: string, amount: number)
function OnMoneyChange(fn)
    moneyHandlers[#moneyHandlers + 1] = fn
end
