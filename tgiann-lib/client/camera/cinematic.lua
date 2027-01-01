---One point the camera flies through
---@class TgiCinematicPoint
---@field pos vector3 where the camera is
---@field look vector3 what it looks at
---@field time integer ms from the point before to this one (the first point: ms the camera stands there); short = fast
---@field fov? number (default: as at the point before, 50 at the start)
---@field spin? number degrees the camera turns round itself on the way here, 360 or -360 = one full turn that ends on the same picture
---@field tilt? number degrees the camera looks up on the way here and down again, 85 = into the sky
---@field cue? fun() runs at the start of the way here and is not waited for. With a spin or tilt it runs once the camera has turned away: swap what the picture shows here
---@field hour? number hour of the day, 18.5 = 18:30: the clock runs there on the way to this point, with a spin or tilt it jumps there behind the camera's back
---@field cut? boolean a new shot starts here: the picture jumps to this point and moves on at once, `time` = ms the camera stands there (1 = not at all)
---@field title? string shown at the bottom left for some seconds from the start of the way to this point
---@field text? string smaller line under the title

---@class TgiCinematicData
---@field points TgiCinematicPoint[] the camera flies through them in one smooth line, up to a point with `cut`
---@field weather? string e.g. "EXTRASUNNY"
---@field countdown? integer seconds counted down before the film, 3 by default, 0 = none
---@field bars? boolean black bars above and below, true by default
---@field captions? boolean titles and texts of the points, true by default

local CANCEL_KEYS <const> = { 177, 194, 200, 202 } -- Backspace, right mouse button, Esc
local KEEP_CONTROLS <const> = { 249 }              -- push to talk
local TURNED_AWAY <const> = 0.33                   -- share of a spin or tilt after which the picture from before is out of sight
local BANK <const> = 0.09                          -- degrees the camera leans per degree a second it turns
local MAX_BANK <const> = 5.0
local SHAKE <const> = 0.12                         -- a hand that holds the camera

---@class TgiCinematicRun
---@field cam integer
---@field bank number degrees the camera leans now
---@field resource string
---@field cancelled boolean
---@field clock? integer minute of the day that is set now
---@field frozeWorld boolean the time and weather of the server are paused
---@field stopped boolean

---@type TgiCinematicRun?
local running = nil

---Speed at a point between two ways: the mean of both, but never so fast that the camera swings past the point
---@param before vector3 metres per ms
---@param after vector3
---@param timeBefore number
---@param timeAfter number
---@return vector3
local function speedAt(before, after, timeBefore, timeAfter)
    local speed = (before * timeAfter + after * timeBefore) / (timeBefore + timeAfter)
    local length, most = #speed, 2.0 * math.min(#before, #after)
    return length > most and speed * (most / length) or speed
end

---Speeds of one line (positions or looks) at every point; the film starts and ends standing still, a shot after a cut is already moving
---@param points TgiCinematicPoint[]
---@param key "pos"|"look"
---@return vector3[]
local function speeds(points, key)
    local list = {} --[[@as vector3[] ]]
    for i, point in ipairs(points) do
        local last, next = points[i - 1], points[i + 1]
        if last and next then
            local before = not point.cut and (point[key] - last[key]) / point.time or nil
            local after = not next.cut and (next[key] - point[key]) / next.time or nil
            if before and after then
                list[i] = speedAt(before, after, point.time, next.time)
            else
                list[i] = before or after or vector3(0.0, 0.0, 0.0)
            end
        else
            list[i] = vector3(0.0, 0.0, 0.0)
        end
    end
    return list
end

---@param a vector3
---@param b vector3
---@param speedA vector3
---@param speedB vector3
---@param time number
---@param t number 0 to 1
---@return vector3
local function curve(a, b, speedA, speedB, time, t)
    local t2, t3 = t * t, t * t * t
    return a * (2 * t3 - 3 * t2 + 1) + speedA * ((t3 - 2 * t2 + t) * time) + b * (3 * t2 - 2 * t3) + speedB * ((t3 - t2) * time)
end

---@param t number
---@return number
local function soft(t) return t * t * (3.0 - 2.0 * t) end

---@class TgiCinematicFlight
---@field points TgiCinematicPoint[]
---@field starts number[] ms at which the way to a point starts
---@field length number ms
---@field posSpeeds vector3[]
---@field lookSpeeds vector3[]
---@field fovs number[]

---@param points TgiCinematicPoint[]
---@return TgiCinematicFlight
local function plan(points)
    local starts, fovs, at, fov = {}, {}, 0.0, 50.0
    for i, point in ipairs(points) do
        fov = point.fov or fov
        starts[i], fovs[i] = at, fov
        at = at + point.time
    end
    return { points = points, starts = starts, length = at, fovs = fovs, posSpeeds = speeds(points, "pos"), lookSpeeds = speeds(points, "look") }
end

---@param pos vector3
---@param look vector3
---@return number pitch
---@return number yaw
local function angles(pos, look)
    local d = look - pos
    return math.deg(math.atan(d.z, math.sqrt(d.x * d.x + d.y * d.y))), math.deg(math.atan(-d.x, d.y))
end

---@param flight TgiCinematicFlight
---@param leg integer the point the camera is on the way to
---@param ms number since the start of the film
---@return vector3 pos
---@return vector3 look
---@return number share of the way
local function placeAt(flight, leg, ms)
    local point, last = flight.points[leg], flight.points[leg - 1]
    if not last or point.cut then return point.pos, point.look, 1.0 end
    local t = math.min(math.max((ms - flight.starts[leg]) / point.time, 0.0), 1.0)
    return curve(last.pos, point.pos, flight.posSpeeds[leg - 1], flight.posSpeeds[leg], point.time, t),
        curve(last.look, point.look, flight.lookSpeeds[leg - 1], flight.lookSpeeds[leg], point.time, t), t
end

---@param run TgiCinematicRun
---@param flight TgiCinematicFlight
---@param leg integer
---@param ms number
---@return number share of the way
local function place(run, flight, leg, ms)
    local pos, look, t = placeAt(flight, leg, ms)
    local pitch, yaw = angles(pos, look)
    -- it leans into its turns like a drone does
    local posBefore, lookBefore = placeAt(flight, leg, ms - 60.0)
    local posAfter, lookAfter = placeAt(flight, leg, ms + 60.0)
    local _, yawBefore = angles(posBefore, lookBefore)
    local _, yawAfter = angles(posAfter, lookAfter)
    local turn = ((yawAfter - yawBefore + 180.0) % 360.0 - 180.0) / 0.12
    if flight.points[leg].cut then run.bank, turn = 0.0, 0.0 end
    run.bank = run.bank + (math.max(-MAX_BANK, math.min(MAX_BANK, -turn * BANK)) - run.bank) * math.min(GetFrameTime() * 3.0, 1.0)

    local spin, tilt = flight.points[leg].spin, flight.points[leg].tilt
    local away = 1.0 - math.abs(2.0 * t - 1.0)
    if spin then yaw = yaw + spin * soft(t) end
    if tilt then pitch = math.min(pitch + tilt * soft(away), 88.0) end
    local fovBefore = not flight.points[leg].cut and flight.fovs[leg - 1] or flight.fovs[leg]
    SetCamCoord(run.cam, pos.x, pos.y, pos.z)
    SetCamRot(run.cam, pitch, run.bank, yaw, 2)
    SetCamFov(run.cam, fovBefore + (flight.fovs[leg] - fovBefore) * soft(t))
    SetCamMotionBlurStrength(run.cam, (spin or tilt) and away or 0.0)
    SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
    return t
end

---What every frame of the show needs: no HUD, no controls, no player in the picture. Sees the cancel keys
---@param run TgiCinematicRun
local function frame(run)
    Wait(0)
    DisableAllControlActions(0)
    for _, control in ipairs(KEEP_CONTROLS) do EnableControlAction(0, control, true) end
    HideHudAndRadarThisFrame()
    SetEntityLocallyInvisible(cache.ped)
    for _, control in ipairs(CANCEL_KEYS) do
        if IsDisabledControlJustPressed(0, control) then run.cancelled = true end
    end
    if IsEntityDead(cache.ped) then run.cancelled = true end
end

---@param run TgiCinematicRun
---@param ms integer
local function pause(run, ms)
    local deadline = GetGameTimer() + ms
    while GetGameTimer() < deadline and not run.cancelled do frame(run) end
end

---@param run TgiCinematicRun
---@param hour number
local function setClock(run, hour)
    local minute = math.floor(hour * 60) % 1440
    if run.clock == minute then return end
    run.clock = minute
    if run.frozeWorld then
        tgiLib.SetTime(minute // 60, minute % 60)
    else
        run.frozeWorld = true
        tgiLib.FreezeTime(minute // 60, minute % 60)
    end
end

---@param run TgiCinematicRun
---@param fn fun()
local function callback(run, fn)
    CreateThread(function()
        local ok, err = pcall(fn)
        if not ok then lib.print.error(("cinematic cue (%s): %s"):format(run.resource, err)) end
    end)
end

---@param run TgiCinematicRun
---@param flight TgiCinematicFlight
---@param captions boolean
local function play(run, flight, captions)
    local ms, hour = 0.0, flight.points[1].hour
    for leg, point in ipairs(flight.points) do
        if captions and point.title then SendUiMessage("cinematic:caption", { title = point.title, text = point.text }) end
        local turns = point.spin or point.tilt
        local cueAt = turns and TURNED_AWAY or 0.0
        local hourBefore = hour or point.hour
        hour = point.hour or hour
        local cued = false
        local stop = flight.starts[leg] + point.time
        -- at least one frame each: a cut lasts 1 ms and its cue must not be lost
        repeat
            frame(run)
            -- a resource stop during the wait has already given everything back
            if run.cancelled then return end
            ms = ms + GetFrameTime() * 1000.0
            local t = place(run, flight, leg, math.min(ms, stop))
            if not cued and t >= cueAt then
                cued = true
                if point.cue then callback(run, point.cue) end
            end
            if hour and hourBefore then
                if turns or point.cut then
                    setClock(run, cued and hour or hourBefore)
                else
                    setClock(run, hourBefore + (hour - hourBefore) * t)
                end
            end
        until ms >= stop or run.cancelled
        if run.cancelled then return end
    end
end

---Gives the player everything back
---@param run TgiCinematicRun
local function finish(run)
    if run.stopped then return end
    run.stopped = true
    running = nil
    SendUiMessage("cinematic:close")
    RenderScriptCams(false, false, 0, true, false)
    DestroyCam(run.cam, false)
    ClearFocus()
    if run.frozeWorld then tgiLib.StartTime() end
    FreezeEntityPosition(cache.ped, false)
    TriggerEvent("tgiann-lumihud:ui", true)
    if not IsScreenFadedIn() then DoScreenFadeIn(500) end
end

---Flies a camera through a list of points, in one line or in shots with cuts, for this player only: counts down, hides the HUD,
---runs the clock and gives everything back at the end. Backspace, Esc or the right mouse button ends it early.
---Returns when it is over
---@param data TgiCinematicData
---@return boolean finished false when it was ended early or another one is running
function PlayCinematic(data)
    if running or not data.points or not data.points[2] then return false end
    local run = { cam = CreateCam("DEFAULT_SCRIPTED_CAMERA", true), bank = 0.0, resource = GetInvokingResource() or cache.resource, cancelled = false, frozeWorld = false, stopped = false } --[[@as TgiCinematicRun]]
    running = run
    FreezeEntityPosition(cache.ped, true)
    TriggerEvent("tgiann-lumihud:ui", false)

    local ok, err = pcall(function()
        SendUiMessage("cinematic:open", { bars = data.bars ~= false })
        local flight = plan(data.points)
        -- the first picture stands behind the countdown, so the place has loaded when the film starts
        place(run, flight, 1, 0.0)
        ShakeCam(run.cam, "HAND_SHAKE", SHAKE)
        RenderScriptCams(true, false, 0, true, false)
        if data.points[1].hour then setClock(run, data.points[1].hour) end
        if data.weather then
            if not run.frozeWorld then setClock(run, GetClockHours() + GetClockMinutes() / 60) end
            tgiLib.SetWeather(data.weather)
        end
        for left = data.countdown or 3, 1, -1 do
            SendUiMessage("cinematic:count", left)
            PlaySoundFrontend(-1, "3_2_1", "HUD_MINI_GAME_SOUNDSET", true)
            pause(run, 1000)
        end
        SendUiMessage("cinematic:count", 0)
        if not run.cancelled then play(run, flight, data.captions ~= false) end
    end)
    if not ok then lib.print.error(("cinematic (%s): %s"):format(run.resource, err)) end

    local finished = ok and not run.cancelled and not run.stopped
    if not run.stopped then
        SendUiMessage("cinematic:caption")
        DoScreenFadeOut(finished and 1200 or 250)
        -- the HUD and the controls stay away until the picture is dark
        local dark = GetGameTimer() + (finished and 1300 or 300)
        while GetGameTimer() < dark and not run.stopped do frame(run) end
    end
    finish(run)
    return finished
end

-- the player would stay frozen without a HUD
AddEventHandler("onResourceStop", function(resource)
    if running and (resource == cache.resource or resource == running.resource) then
        running.cancelled = true
        finish(running)
    end
end)

Export("PlayCinematic", PlayCinematic)
Export("StopCinematic", function()
    if running then running.cancelled = true end
end)
