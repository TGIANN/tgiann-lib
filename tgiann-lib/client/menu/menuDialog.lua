-- internal variables
local MenuType  = 'dialog'

local openMenu  = function(id, data)
	data.id = id
	SendUiMessage("openInputMenu", data)
end

---@diagnostic disable-next-line: unused-local
local closeMenu = function(id)
	SendUiMessage("closeInputMenu")
end

tgiLib.UI.Menu.RegisterType(MenuType, openMenu, closeMenu)

RegisterNUICallback('menu_dialog_submit', function(data, cb)
	local menu = tgiLib.UI.Menu.GetOpened(data.id)

	if menu and menu.submit then
		if not data.value or data.value == "" then
			return TriggerEvent("tgiLib:Notify", "Hatalı Değer", "error")
		end
		menu.submit(data, menu)
	end

	cb('')
end)

RegisterNUICallback('menu_dialog_cancel', function(id, cb)
	local menu = tgiLib.UI.Menu.GetOpened(id)

	if menu and menu.cancel then
		menu.cancel(nil, menu)
	end

	cb('')
end)

RegisterNUICallback('menu_dialog_change', function(data, cb)
	local menu = tgiLib.UI.Menu.GetOpened(data.id)
	if menu and menu.change then
		menu.change(data, menu)
	end

	cb('')
end)
