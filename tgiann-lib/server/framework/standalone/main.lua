if config.framework then return end

---No framework: only notifications
---@class StandaloneFramework : Bridge
StandaloneFramework = Class("StandaloneFramework", Bridge)

---Shows a notification on the player's screen (source 0 prints it to the console)
---@param src table|integer player object or server id
---@param msg string
---@param msgtype? string "primary" when nil
---@param time? integer ms, 5000 when nil
function StandaloneFramework:notif(src, msg, msgtype, time)
	if src == 0 then return print(msg) end
	if not msgtype then msgtype = "primary" end
	if not time then time = 5000 end
	TriggerClientEvent("tgiann-lib:client:notif", src, msg, msgtype, time)
end

---No framework, no jobs: nothing ever changes
function StandaloneFramework:RegisterJobChangeHandler() end

StandaloneFramework:new():expose()
