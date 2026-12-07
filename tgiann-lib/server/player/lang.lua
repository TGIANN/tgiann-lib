---@param src integer
---@return string?
local function getPlayerLang(src)
    return Player(src).state.tgiann_lang
end

---The identifier the language choice is saved under (steam, else license)
---@param source integer|string
---@return string?
local function getPlayerIdentifier(source)
    local srcString = tostring(source)
    return GetPlayerIdentifierByType(srcString, 'steam') or GetPlayerIdentifierByType(srcString, 'license') or GetPlayerIdentifierByType(srcString, 'license2') or nil
end

RegisterNetEvent("tgiann-lib:player:changeLanguage")
AddEventHandler("tgiann-lib:player:changeLanguage", function(lang)
    local src = source
    local identifier = getPlayerIdentifier(src)
    if not identifier then return end

    MySQL.insert.await("INSERT INTO `tgiann_lib_lang` (`identifier`, `lang`) VALUES (?, ?) ON DUPLICATE KEY UPDATE lang = VALUES(lang)", { identifier, lang })

    Player(src).state:set("tgiann_lang", lang, false)
end)

Export("GetPlayerLang", getPlayerLang)

---Language the player saved with the language command, the server language when none is saved.
---Works from playerConnecting on, before the character is loaded.
---@param source number|string
---@return string
function tgiLib.GetSavedLang(source)
    local identifier = getPlayerIdentifier(source)
    if not identifier then return config.lang end
    return MySQL.scalar.await('SELECT `lang` FROM `tgiann_lib_lang` WHERE `identifier` = ? LIMIT 1', { identifier }) or config.lang
end

lib.callback.register("tgiann-lib:getLang", function(source)
    return tgiLib.GetSavedLang(source)
end)
