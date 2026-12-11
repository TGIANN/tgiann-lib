-- client

-- Support for police alert / dispatch scripts, called from the crime scene's own client (most
-- dispatch scripts expect that anyway):
-- tgiann-policealert (native format — every other backend below maps its own fields from this shape)
-- ps-dispatch, cd_dispatch / cdn-dispatch, codem-dispatch, core_dispatch, dusa_dispatch
-- Only backends with a verified CLIENT-side event/export are supported here (taken from
-- rcore_housing's own dispatch bridge modules, not guessed).

---@class PoliceAlertVehicleInfo
---@field label? boolean
---@field plate? boolean
---@field color? boolean

---@class PoliceAlertCustomInfo
---@field labelLeft string
---@field labelRight string
---@field icon? string

---Every dispatch backend in PoliceAlert maps its own call FROM this same table.
---@class PoliceAlertData
---@field jobs string[]                        jobs that receive the alert (e.g. { "police" })
---@field label string                          alert title/message
---@field coords? vector3|{x: number, y: number, z: number}|false
---@field duration? number                      seconds the alert stays visible/on the map
---@field code? string                          dispatch code (e.g. "10-31")
---@field icon? string
---@field iconColor? string
---@field bgAnimate? boolean
---@field vehicle? PoliceAlertVehicleInfo
---@field custom? PoliceAlertCustomInfo[]
---@field gender? boolean
---@field sound? boolean
---@field soundName? string
---@field blip? number
---@field codeSound? string
---@field policeCount? number

---Sends a police dispatch alert from the local client. Auto-detects whichever dispatch script is
---installed and running (tgiann-policealert first, then a handful of common community scripts)
---and maps the (tgiann-policealert-shaped) data into that script's own expected format.
---@param data PoliceAlertData
---@return boolean sent false if no supported dispatch script is currently running
tgiLib.PoliceAlert = function(data)
    assert(type(data) == "table", "PoliceAlert: data must be a table")

    if config.framework == "aicore" then
        -- ai-core's dispatch layer (server) sends it to whichever alert system runs, tgiann-policealert included
        TriggerServerEvent("tgiann-lib:server:policeAlert", data)
        return true
    end

    if IsResourceStarted("tgiann-policealert") then
        -- PoliceAlertData is tgiann-policealert's own shape (its type names it SendAlertType; vector3 coords read the same)
        exports["tgiann-policealert"]:Alert(data --[[@as SendAlertType]])
        return true
    end

    if IsResourceStarted("ps-dispatch") then
        local payload = {
            message = data.label,
            codeName = "NONE",
            code = data.code or "10-64",
            icon = data.icon or "fas fa-question",
            priority = 1,
            coords = data.coords,
            alertTime = data.duration or 5,
            alert = {
                radius = 0,
                sprite = data.blip or 161,
                color = 1,
                scale = 1.0,
                length = (data.duration or 5) * 1000,
                sound = data.soundName or "Lose_1st",
                sound2 = "GTAO_FM_Events_Soundset",
                offset = false,
                flash = data.bgAnimate or false,
            },
            jobs = data.jobs,
        }
        TriggerServerEvent("ps-dispatch:server:notify", payload)
        TriggerServerEvent("dispatch:server:notify", payload)
        return true
    end

    if IsResourceStarted("cd_dispatch") or IsResourceStarted("cdn-dispatch") then
        TriggerServerEvent("cd_dispatch:AddNotification", {
            job_table = data.jobs,
            coords = data.coords,
            title = data.code or data.label,
            message = data.label,
            flash = 0,
            unique_id = tostring(math.random(1000000, 9999999)),
            sound = data.sound and 1 or 0,
            blip = {
                sprite = data.blip or 431,
                scale = 1.2,
                colour = 3,
                flashes = data.bgAnimate or false,
                text = data.label,
                time = data.duration or 5,
                radius = 0,
            },
        })
        return true
    end

    if IsResourceStarted("codem-dispatch") then
        exports["codem-dispatch"]:CustomDispatch({
            type = "info",
            header = data.label,
            text = data.label,
            code = data.code or "10-64",
        })
        return true
    end

    if IsResourceStarted("core_dispatch") then
        exports["core_dispatch"]:addMessage(
            data.label,
            data.coords,
            (data.jobs and data.jobs[1]) or "police",
            (data.duration or 5) * 1000,
            data.blip or 488,
            1,
            1
        )
        return true
    end

    if IsResourceStarted("dusa_dispatch") then
        TriggerServerEvent("dusa_dispatch:sendDispatch", {
            id = ("dispatch_%d"):format(math.random(10000, 99999)),
            event = "alert",
            title = data.label,
            description = data.label,
            code = data.code or "10-64",
            codeName = data.code or "ALERT",
            coords = data.coords,
            priority = 1,
            img = nil,
            alert = {
                radius = 200.0,
                sprite = data.blip or 488,
                color = 1,
                scale = 1.0,
                length = (data.duration or 60) * 1000,
                sound = data.soundName or "Lose_1st",
                sound2 = "GTAO_FM_Events_Soundset",
                offset = false,
                flash = data.bgAnimate or false,
            },
            recipientJobs = data.jobs or {},
        })
        return true
    end

    return false
end
