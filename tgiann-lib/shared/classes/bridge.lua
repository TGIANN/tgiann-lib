---Base of the framework and inventory bridges (server and client). Each bridge file that applies to the server's setup creates its
---bridge once and expose() publishes it as the tgiLib functions every script calls; a bridge loaded later replaces
---only the functions it has (tgiann-inventory over the framework's own inventory functions).
---@class Bridge : OxClass
---@field object? table the framework's shared object or the inventory's exports (nil when the bridge needs none)
---@field aliases table<string, unknown> functions and tables published unchanged (tgiLib.core, tgiLib.getFrameworkPlayer...)
Bridge = Class("Bridge")

---@param object? table
function Bridge:constructor(object)
    self.object = object
    self.aliases = {}
end

local notPublished = { constructor = true, new = true, isClass = true, instanceOf = true, expose = true }

---@param amount any
---@return boolean
local function isItemAmount(amount)
    return amount == nil or (type(amount) == "number" and amount >= 1 and amount % 1 == 0)
end

---A money amount the frameworks may store: a finite number from 0 up (also the offline money functions' check)
---@param amount any
---@return boolean
function IsMoneyAmount(amount)
    return type(amount) == "number" and amount >= 0 and amount < math.huge
end

-- Position and check of the amount argument. Scripts pass amounts that came from a client: a negative or fractional
-- item amount never reaches an inventory, whose own checks differ (ESX rounds it and raises an error below 1, so 1.4
-- takes 1), and a money amount is a finite number from 0 up (NaN passes every `amount <= 0` check, and a framework
-- that stores it keeps a balance no later check refuses)
local amountChecks = {
    removeItem = { 3, isItemAmount },
    removeItemFromStash = { 3, isItemAmount },
    addMoney = { 3, IsMoneyAmount },
    removeMoney = { 3, IsMoneyAmount },
    setMoney = { 3, IsMoneyAmount },
}

-- Server methods whose first argument is the player. A script's player (lib/player.lua) crosses the export as the
-- plain table { source, cid, tgiPlayer = true } (the metatable stays in the script) and becomes the framework's
-- player again here; a framework player or a server id passes unchanged. A player who left resolves to nil and the
-- method is not run (nil back).
local playerFirst = IsDuplicityVersion() and {
    getMoney = true, addMoney = true, removeMoney = true, setMoney = true, getPlayerData = true, notif = true,
    getSource = true, getCid = true, getJob = true, setJob = true, setJobDuty = true, getGang = true,
    getCharacterName = true, getCharacterCensoredName = true, getCharacterFristname = true,
    getCharacterLastname = true, getPlayerAllItems = true, GetJobData = true, GetGangData = true,
    HasJobAndGrade = true, HasGangAndGrade = true, getPlayerItems = true, addItem = true, removeItem = true,
    getItemByName = true, getItemBySlot = true, search = true, SetMetadata = true, SetPlayerInventoryItems = true,
    canCarryItems = true,
} or {}

---@param player any
---@return any
local function resolvePlayer(player)
    if type(player) == "table" and player.tgiPlayer == true then
        local get = tgiLib.getFrameworkPlayer
        local framework = get and get(player.source)
        -- a TgiPlayer kept across a wait: another character may be loaded on that server id now
        if framework and player.cid ~= nil and tgiLib.getCid(framework) ~= player.cid then return nil end
        return framework
    end
    return player
end

---Whether the inventory knows the item. Reads the whole item list; a bridge with a lookup for one name overrides it
---@param item string item name
---@return boolean
function Bridge:itemExists(item)
    if type(item) ~= "string" or not tgiLib.Items then return false end
    local items = tgiLib.Items()
    if type(items) ~= "table" then return false end
    if items[item] ~= nil then return true end
    -- a list of items instead of a map by name (a custom inventory bridge may return one)
    for _, data in ipairs(items) do
        if type(data) == "table" and data.name == item then return true end
    end
    return false
end

---Every method of the bridge's class chain becomes tgiLib.<name> as a plain function, and every alias is copied
---as it is. tgiLib reaches other resources through the getCore export, so the instance itself never goes in it.
function Bridge:expose()
    local published = {}
    local class = getmetatable(self)
    while class do
        for name, method in pairs(class) do
            if type(method) == "function" and not published[name] and not notPublished[name] and name:sub(1, 1) ~= "_" then
                published[name] = true
                local check = amountChecks[name]
                local fn
                if check then
                    local at, valid = check[1], check[2]
                    fn = function(...)
                        if not valid((select(at, ...))) then return false end
                        return method(self, ...)
                    end
                else
                    fn = function(...) return method(self, ...) end
                end
                if playerFirst[name] then
                    local call = fn
                    fn = function(player, ...)
                        player = resolvePlayer(player)
                        if player == nil then return nil end
                        return call(player, ...)
                    end
                end
                tgiLib[name] = fn
            end
        end
        class = getmetatable(class)
    end
    -- a bridge without its own constructor runs none once another bridge called super() (ox_lib then moves
    -- Bridge's constructor out of the class table), so it may have no aliases table; give a bridge its own
    -- constructor calling self:super(...) when it needs object / aliases
    for name, value in pairs(self.aliases or {}) do
        tgiLib[name] = value
    end
end
