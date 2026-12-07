---Money types (accounts) of the framework, in tgiLib names: ESX "money" is "cash" like tgiLib.getMoney.
---ESX reads GetConfig().Accounts, QBCore / Qbox Config.Money.MoneyTypes (Qbox: Config.money.moneyTypes).
---Read once when tgiann-lib starts; the framework config does not change while the server runs.

---@type { name: string, label: string }[]|false|nil  false = the framework does not expose them
local cached = nil

---@return { name: string, label: string }[]|false
local function read()
    local core = tgiLib.core
    if not core then return false end
    local list
    if config.framework == "aicore" then
        list = core:GetAccountTypes()
    elseif config.framework == "esx" then
        local esxConfig = core.GetConfig and core.GetConfig()
        list = esxConfig and esxConfig.Accounts
    elseif config.framework == "qb" then
        local qbConfig = core.Config
        if qbConfig then
            list = (qbConfig.Money and qbConfig.Money.MoneyTypes) or (qbConfig.money and qbConfig.money.moneyTypes)
        end
    end
    if type(list) ~= "table" then return false end
    local out = {}
    for name, data in pairs(list) do
        local id = (config.framework == "esx" and name == "money") and "cash" or name
        out[#out + 1] = { name = id, label = type(data) == "table" and data.label or id }
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- the framework files load after this one: read once everything is loaded
CreateThread(function()
    if cached == nil then cached = read() end
end)

---@return { name: string, label: string }[]|nil list nil when the framework does not expose them
function tgiLib.GetMoneyTypes()
    if cached == nil then cached = read() end
    return cached or nil
end
