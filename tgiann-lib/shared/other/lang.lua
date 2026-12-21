---The language table of tgiann-lib; a missing key gives "[KEY] Missing translation"
---@param lang string
---@return table<string, string>
local function createLangMetatable(lang)
    if not configCore.langs[lang] then lang = next(configCore.langs) end
    config.lang = lang
    assert(configCore.langs[lang], "Language not found: " .. lang)

    return setmetatable(configCore.langs[config.lang], {
        __index = function(object, k)
            local value = rawget(object, k)
            if value == nil then
                local text = string.format("[%s] %s", k, "Missing translation")
                pcall(function() assert(false, text) end)
                rawset(object, k, text)
                return text
            end
            return value
        end
    })
end

local LANG = createLangMetatable(config.lang)
local notifEvent = ("%s:notify"):format(cache.resource)

---@param msg string
---@param ... any values for the `%s` slots of the text
---@return string
function t(msg, ...)
    local langText = LANG[msg]
    if ... then langText = tgiLib.FormatText(langText, ...) end
    return langText
end

---@return table<string, string>
function GetLang()
    return LANG
end

if not IsDuplicityVersion() then
    ---@param msg string language key
    ---@param msgType? string
    ---@param time? integer
    ---@param ... any values for the text
    function Notify(msg, msgType, time, ...)
        tgiLib.notif(t(msg, ...), msgType, time)
    end

    RegisterNetEvent(notifEvent)
    AddEventHandler(notifEvent, Notify)

    RegisterNetEvent("tgiann:changeLanguage")
    ---@param lang string
    AddEventHandler("tgiann:changeLanguage", function(lang)
        LANG = createLangMetatable(lang)
        SendUiMessage("setLang", {
            lang = LANG,
            currentLang = lang,
        })
    end)

    ---@param newLang string
    function ChangeLanguage(newLang)
        assert(configCore.langs[newLang], "Language not found: " .. newLang)
        TriggerEvent("tgiann:changeLanguage", newLang)
        TriggerServerEvent("tgiann-lib:player:changeLanguage", newLang)
    end

    Export("ChangeLanguage", ChangeLanguage)

    RegisterNetEvent("tgiann-lib:command:changeLanguage")
    AddEventHandler("tgiann-lib:command:changeLanguage", function(lang)
        if not configCore.langs[lang] then
            return Notify("CHANGE_LANGUAGE_COMMAND_LANG_NOT_FOUND", "error")
        end
        ChangeLanguage(lang)
        Notify("CHANGE_LANGUAGE_COMMAND_CHANGED", "success", nil, lang:upper())
    end)
else
    ---Shows a language key's text on a player's screen: Notify(src, msg, msgType?, time?, ...)
    ---@param ... any
    function Notify(...)
        TriggerClientEvent(notifEvent, ...)
    end

    lib.addCommand(configCore.commands.changeLang.name, {
        help = t(configCore.commands.changeLang.help),
        params = {
            {
                name = 'lang',
                type = 'string',
                help = t("CHANGE_LANGUAGE_COMMAND_PARAM_DESC"),
            },
        },
    }, function(source, args)
        TriggerClientEvent("tgiann-lib:command:changeLanguage", source, args.lang)
    end)
end

---The text of the current language from a { en = ..., tr = ... } table; a string comes back as it is
---@param table string|table<string, string>
---@return string
function GetTableText(table)
    if type(table) ~= "table" then return table end

    return table[config.lang] or table.en or table.tr or "GetTableText Function Missing translation"
end
