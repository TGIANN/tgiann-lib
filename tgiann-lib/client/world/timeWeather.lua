---Pauses (false) or resumes the server's weather / time sync script
---@param enabled boolean
local function toggleExternalSync(enabled)
    if config.framework == "aicore" then
        -- ai-core pauses whichever weather sync runs while any reason holds
        if enabled then AiLib.world.resumeSync("tgiann-lib") else AiLib.world.pauseSync("tgiann-lib") end
    elseif IsResourceStarted("qb-weathersync") then
        TriggerEvent(enabled and "qb-weathersync:client:EnableSync" or "qb-weathersync:client:DisableSync")
    elseif IsResourceStarted("cd_easytime") then
        TriggerEvent("cd_easytime:PauseSync", not enabled, 0)
    elseif IsResourceStarted("vSync") then
        TriggerEvent("vSync:toggle", enabled)
    elseif IsResourceStarted("weathersync") then
        TriggerEvent("weathersync:setSyncEnabled", enabled)
        -- it missed hour and weather while it was off: ask for both now instead of waiting for its next round
        if enabled then TriggerServerEvent("weathersync:init") end
    end
end

---@param hour? number
---@param minute? number
local function setClock(hour, minute)
    if config.framework ~= "aicore" and IsResourceStarted("weathersync") then
        -- weathersync writes its own hour over the clock every few ms, also while its sync is off
        TriggerEvent("weathersync:setMyTime", hour or 0, minute or 0, 0, 0)
    else
        NetworkOverrideClockTime(hour or 0, minute or 0, 0)
    end
end

---Stop the time of day from advancing and take local control of the clock/weather
---away from any global weather-sync resource.
---@param hour? number Optional clock hour to lock to (0-23).
---@param minute? number Optional clock minute to lock to (0-59).
function tgiLib.FreezeTime(hour, minute)
    toggleExternalSync(false)
    setClock(hour, minute)
end
Export("FreezeTime", tgiLib.FreezeTime)

---Resume normal time flow and hand weather/time back to the global sync.
function tgiLib.StartTime()
    NetworkClearClockTimeOverride()
    ClearWeatherTypePersist()
    ClearOverrideWeather()
    toggleExternalSync(true)
end
Export("StartTime", tgiLib.StartTime)

---Set (and keep frozen) the local clock.
---@param hour number 0-23
---@param minute number 0-59
function tgiLib.SetTime(hour, minute)
    setClock(hour, minute)
end
Export("SetTime", tgiLib.SetTime)

---Force a persistent local weather type (e.g. "EXTRASUNNY", "RAIN", "THUNDER").
---@param weather string
function tgiLib.SetWeather(weather)
    weather = weather or "EXTRASUNNY"
    ClearOverrideWeather()
    ClearWeatherTypePersist()
    SetWeatherTypePersist(weather)
    SetWeatherTypeNowPersist(weather)
    SetWeatherTypeNow(weather)
end
Export("SetWeather", tgiLib.SetWeather)
