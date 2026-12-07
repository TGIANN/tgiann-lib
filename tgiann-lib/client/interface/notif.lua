---@param msg string
---@param msgType? "primary" | "success" | "error"
---@param time? number
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.notif = function(msg, msgType, time)
    if not msgType then msgType = "primary" end
    if not time then time = 5000 end
    if configCore.custom.notif.active then
        configCore.custom.notif.func(msg, msgType, time)
    elseif config.framework == "aicore" then
        -- ai-lib's card; ai-core's panel (General, Notifications) can send it to tgiann-lumihud or another UI
        AiLib.notify(msg, msgType == "primary" and "info" or msgType, time)
    elseif IsResourceStarted("tgiann-lumihud") then
        exports["tgiann-lumihud"]:Notif(msg, msgType, time)
    elseif config.framework == "esx" then
        ---@diagnostic disable-next-line: cast-local-type
        if msgType == "primary" then msgType = "info" end
        myFramework.ShowNotification(msg, msgType, time)
    elseif config.framework == "qb" then
        myFramework.Functions.Notify(msg, msgType, time)
    else
        lib.notify({ description = msg, type = msgType == "primary" and "inform" or msgType, duration = time })
    end
    TriggerEvent("tgiann-lib:notifData", msg, msgType, time)
end

RegisterNetEvent('tgiann-lib:client:notif')
AddEventHandler('tgiann-lib:client:notif', tgiLib.notif)
