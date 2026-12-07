

CreateThread(function()

	local MenuType    = 'list'
	local OpenedMenus = {}

	local openMenu = function(namespace, name, data)

		OpenedMenus[namespace .. '_' .. name] = true

		SendNUIMessage({
			type    = 'openListMenu',
			namespace = namespace,
			name      = name,
			data      = data
		})

		SetTimeout(200, function()
			SetNuiFocus(true, true)
		end)

	end

	local closeMenu = function(namespace, name)

		OpenedMenus[namespace .. '_' .. name] = nil
		local OpenedMenuCount = 0

		SendNUIMessage({
			type    = 'closeListMenu',
			namespace = namespace,
			name      = name,
		})

		for _,v in pairs(OpenedMenus) do
			if v == true then
				OpenedMenuCount = OpenedMenuCount + 1
			end
		end

		if OpenedMenuCount == 0 and not tgiLib.UI.Menu.IsOpenAnyMenu("default") then
			SetNuiFocus(false)
		end

	end

	tgiLib.UI.Menu.RegisterType(MenuType, openMenu, closeMenu)

	RegisterNUICallback('menulist_submit', function(data, cb)
		local menu = tgiLib.UI.Menu.IsOpen(MenuType, data._namespace, data._name)

		if menu and menu.submit ~= nil then
			menu.submit(data, menu)
		end

		cb('OK')
	end)

	RegisterNUICallback('menulist_cancel', function(data, cb)
		local menu = tgiLib.UI.Menu.IsOpen(MenuType, data._namespace, data._name)

		if menu and menu.cancel ~= nil then
			menu.cancel(data, menu)
		end

		cb('OK')
	end)

end)