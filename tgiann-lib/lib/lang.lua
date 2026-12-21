-- Language helpers every tgiann script used to copy into its shared/main.lua. Add it to shared_scripts after
-- @ox_lib/init.lua and after the config and language files (it reads config.lang and config.langs); it also needs
-- the script's tgiLib (@tgiann-lib/init.lua):
--     "@tgiann-lib/lib/lang.lua",
--
--     t("KEY", ...)                   -> the text of the current language, formatted with ...; "a.b" reads nested keys.
--                                        "$%s" or "%s$" with a number is money, written by config.locale (FormatText)
--     GetLang()                       -> the current language table
--     CreateObjectFromLangKey("KEY")  -> { en = "...", tr = "..." }, one text per language
--     Notify(msg, msgType?, time?, ...)           client: shows t(msg, ...)
--     Notify(src, msg, msgType?, time?, ...)      server: shows it on that player's screen
--
--     OnLanguageChange(fn)            client: fn(lang, langTable) runs after every "tgiann:changeLanguage", e.g.
--         OnLanguageChange(function(lang, texts) UiUtility.changeUiLang({ lang = texts, currentLang = lang }) end)
--
-- A script that defines its own Notify after this file keeps it.

---@param lang string
---@return table<string, any>
local function createLangMetatable(lang)
    if not config.langs[lang] then lang = config.langs.en and "en" or next(config.langs) end
    config.lang = lang
    return setmetatable(config.langs[config.lang], {
        __index = function(object, k)
            local value = rawget(object, k)
            if value == nil then
                local text = ("[%s] %s"):format(k, "Missing translation")
                rawset(object, k, text)
                return text
            end
            return value
        end
    })
end

assert(config and next(config.langs or {}), "lib/lang.lua: load it after the config and language files")

local LANG = createLangMetatable(config.lang)

---@param key string a language key, "a.b" for a nested one
---@param ... any values for the text's %s / %d
---@return string
function t(key, ...)
    local text = rawget(LANG, key)
    if text == nil and key:find(".", 1, true) then
        text = LANG
        for part in key:gmatch("[^%.]+") do
            text = type(text) == "table" and rawget(text, part) or nil
            if text == nil then break end
        end
    end
    if text == nil then text = LANG[key] end
    if ... then text = tgiLib.FormatText(tostring(text), ...) end
    return text
end

---@return table<string, any>
function GetLang()
    return LANG
end

---@param key string
---@param ... any
---@return table<string, string> text by language
function CreateObjectFromLangKey(key, ...)
    local object = {}
    for lang in pairs(config.langs) do
        local text = config.langs[lang][key]
        if text then
            if ... then text = tgiLib.FormatText(tostring(text), ...) end
            object[lang] = text
        else
            object[lang] = ("[%s] %s"):format(key, "Missing translation")
        end
    end
    return object
end

local notifyEvent = cache.resource .. ":notify"

if not IsDuplicityVersion() then
    ---@param msg string language key
    ---@param msgType? string
    ---@param time? integer
    function Notify(msg, msgType, time, ...)
        tgiLib.notif(t(msg, ...), msgType or "primary", time)
    end

    RegisterNetEvent(notifyEvent, function(...) Notify(...) end)

    ---@type fun(lang: string, langTable: table<string, any>)[]
    local languageHandlers = {}

    ---@param fn fun(lang: string, langTable: table<string, any>)
    function OnLanguageChange(fn)
        languageHandlers[#languageHandlers + 1] = fn
    end

    RegisterNetEvent("tgiann:changeLanguage", function(lang)
        LANG = createLangMetatable(lang)
        -- the language actually used (an unknown one falls back), one failing handler does not stop the others
        for i = 1, #languageHandlers do
            local ok, err = pcall(languageHandlers[i], config.lang, LANG)
            if not ok then lib.print.error(("OnLanguageChange: %s"):format(err)) end
        end
    end)
else
    ---@param src integer
    ---@param msg string language key
    ---@param msgType? string
    ---@param time? integer
    function Notify(src, msg, msgType, time, ...)
        TriggerClientEvent(notifyEvent, src, msg, msgType or "primary", time, ...)
    end
end
