---@param id string
---@param data { title: string, elements: table[] }
local openMenu                 = function(id, data)
	SendUiMessage("openMenu", {
		id       = id,
		header   = data.title,
		elements = data.elements,
	})
end

---@param id string
local closeMenu                = function(id)
	SendUiMessage("closeMenu", id)
end

tgiLib.UI                     = {
	Menu = {
		RegisteredTypes = {},
		Opened = {}
	}
}

---An open menu (ESX menu_default style)
---@class TgiMenuHandle
---@field id string
---@field type string
---@field owner string the script that opened it
---@field data { title: string, elements?: table[], inputType?: string, enabkeKeyboard?: boolean }
---@field submit? fun(data: table, menu: TgiMenuHandle)
---@field cancel? fun(data: table?, menu: TgiMenuHandle)
---@field change? fun(data: table, menu: TgiMenuHandle)
---@field closeFunc? fun()
---@field close fun()
---@field update fun(query: table, newData: table)
---@field refresh fun()
---@field setElements fun(newElements: table[])
---@field removeElement fun(query: table)

---Opens a menu of a registered type ("default") and gives the NUI focus
---@param type string
---@param namespace string usually the resource name
---@param name string
---@param data { title: string, elements?: table[], inputType?: string, enabkeKeyboard?: boolean } enabkeKeyboard keeps the game input
---@param submit? fun(data: table, menu: TgiMenuHandle)
---@param cancel? fun(data: table?, menu: TgiMenuHandle)
---@param change? fun(data: table, menu: TgiMenuHandle)
---@param close? fun()
---@return TgiMenuHandle
tgiLib.UI.Menu.Open           = function(type, namespace, name, data, submit, cancel, change, close)
	---@type TgiMenuHandle
	---@diagnostic disable-next-line: missing-fields
	local self                      = {}

	self.type                       = type

	self.id                         = type .. namespace .. name
	self.owner                      = GetInvokingResource() or cache.resource
	self.data                       = data
	self.submit                     = submit
	self.cancel                     = cancel
	self.closeFunc                  = close
	self.change                     = change

	self.close                      = function()
		tgiLib.UI.Menu.RegisteredTypes[type].close(self.id)
		tgiLib.UI.Menu.Opened[self.id] = nil
		if not next(tgiLib.UI.Menu.Opened) then
			SetNuiFocus(false, false)
			SetNuiFocusKeepInput(false)
		end
		if self.closeFunc then self.closeFunc() end
	end

	---Copies newData into every element whose fields match query
	self.update                     = function(query, newData)
		for i = 1, #self.data.elements, 1 do
			local match = true

			for k, v in pairs(query) do
				if self.data.elements[i][k] ~= v then
					match = false
				end
			end

			if match then
				for k, v in pairs(newData) do
					self.data.elements[i][k] = v
				end
			end
		end
	end

	self.refresh                    = function()
		tgiLib.UI.Menu.RegisteredTypes[type].open(self.id, self.data)
	end

	self.setElements                = function(newElements)
		self.data.elements = newElements

		SendUiMessage("updateMenu", {
			id       = self.id,
			elements = self.data.elements,
		})
	end

	---Removes the first element matching each field of query
	self.removeElement              = function(query)
		for i = 1, #self.data.elements, 1 do
			for k, v in pairs(query) do
				if self.data.elements[i] then
					if self.data.elements[i][k] == v then
						table.remove(self.data.elements, i)
						break
					end
				end
			end
		end
	end

	tgiLib.UI.Menu.Opened[self.id] = self
	tgiLib.UI.Menu.RegisteredTypes[type].open(self.id, data)

	SetNuiFocus(true, true)
	if data.enabkeKeyboard then SetNuiFocusKeepInput(true) end
	return self
end

---@param type string
---@param namespace string
---@param name string
tgiLib.UI.Menu.Close          = function(type, namespace, name)
	local id = type .. namespace .. name
	tgiLib.UI.Menu.Opened[id].close()
	tgiLib.UI.Menu.Opened[id] = nil
end

---Closes every menu (waits 250 ms for the UI, so never from onResourceStop: the answer would reach a stopped script;
---the menus of a stopped script are closed below)
tgiLib.UI.Menu.CloseAll       = function()
	SendUiMessage("closeAllMenu")
	Wait(250)
end

---@param id string type .. namespace .. name
---@return TgiMenuHandle?
tgiLib.UI.Menu.GetOpened      = function(id)
	return tgiLib.UI.Menu.Opened[id]
end

---@return table<string, TgiMenuHandle>
tgiLib.UI.Menu.GetOpenedMenus = function()
	return tgiLib.UI.Menu.Opened
end

---@param type string
---@param namespace string
---@param name string
---@return TgiMenuHandle? menu the open menu, nil when it is closed
tgiLib.UI.Menu.IsOpen         = function(type, namespace, name)
	return tgiLib.UI.Menu.GetOpened(type .. namespace .. name)
end

---Whether a menu of this type is open
---@param type string
---@return boolean
tgiLib.UI.Menu.IsOpenAnyMenu  = function(type)
	for _, data in pairs(tgiLib.UI.Menu.Opened) do
		if data.type == type then
			return true
		end
	end
	return false
end

---@param type string
---@param open fun(id: string, data: table)
---@param close fun(id: string)
tgiLib.UI.Menu.RegisterType   = function(type, open, close)
	tgiLib.UI.Menu.RegisteredTypes[type] = {
		open  = open,
		close = close
	}
end

tgiLib.UI.Menu.RegisterType('default', openMenu, closeMenu)

AddEventHandler("onResourceStop", function(resource)
	for _, menu in pairs(tgiLib.UI.Menu.Opened) do
		if menu.owner == resource then
			menu.closeFunc = nil
			menu.close()
		end
	end
end)

RegisterNUICallback('menu_submit', function(data, cb)
	local menu = tgiLib.UI.Menu.GetOpened(data.id)
	if menu and menu.submit then
		menu.submit({ current = data.element }, menu)
	end
	cb('')
end)

RegisterNUICallback('menu_cancel', function(data, cb)
	local menu = tgiLib.UI.Menu.GetOpened(data.id)
	if menu and menu.cancel then
		menu.cancel(data, menu)
	end
	cb('')
end)

RegisterNUICallback('menu_change', function(data, cb)
	local menu = tgiLib.UI.Menu.GetOpened(data.id)
	if menu and menu.change then
		menu.change({ current = data.element }, menu)
	end
	cb('')
end)

RegisterNUICallback('menu_close_all', function(_, cb)
	for key, data in pairs(tgiLib.UI.Menu.Opened) do
		if data.cancel then
			data.cancel(key, data)
		end
	end
	cb('')
end)

Export("Menu", function()
	return tgiLib.UI.Menu
end)
