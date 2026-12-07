if config.framework then return end

RegisterNetEvent("tgiann-lib:nonframework:client:notif")
AddEventHandler("tgiann-lib:nonframework:client:notif", function(text)
	tgiLib.notif(text, "primary", 5000)
end)
