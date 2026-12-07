local IDLE_MS = 500 -- check interval while no panel is near; every frame while one is

---@class OwnablePanel
---@field keyName string
---@field coords vector3
---@field disableDrawMarker? boolean
---@field ownerPanelText string|table<string, string>
---@field drawMarkerDist number

---The control panels of businesses (client/playerOwnable/main.lua) and the loop that draws the markers and prompts of
---the near ones; the loop runs only while panels are registered.
---@class OwnablePanelBoard : OxClass
---@field panels table<string, OwnablePanel> keyName -> panel
---@field owners table<string, string> keyName -> resource that registered the panel
---@field isVisible fun(keyName: string): boolean whether this player sees the panel
---@field onOpen fun(keyName: string) the player pressed the key at a panel
---@field interval? number the draw loop
---@field wait integer the loop's current interval
OwnablePanelBoard = Class("OwnablePanelBoard")

---@param isVisible fun(keyName: string): boolean
---@param onOpen fun(keyName: string)
function OwnablePanelBoard:constructor(isVisible, onOpen)
    self.panels = {}
    self.owners = {}
    self.isVisible = isVisible
    self.onOpen = onOpen
    self.interval = nil
    self.wait = IDLE_MS
end

---Adds or replaces a panel and starts the loop
---@param panel OwnablePanel
---@param owner? string resource that registered it: the panel goes when it stops
---@return OwnablePanel
function OwnablePanelBoard:add(panel, owner)
    self.panels[panel.keyName] = panel
    self.owners[panel.keyName] = owner
    if not self.interval then
        self.wait = IDLE_MS
        self.interval = SetInterval(function() self:_draw() end, IDLE_MS)
    end
    return panel
end

---@param keyName string
function OwnablePanelBoard:remove(keyName)
    self.panels[keyName] = nil
    self.owners[keyName] = nil
end

---Removes the panels a stopped resource registered
---@param resource string
function OwnablePanelBoard:dropResource(resource)
    for keyName, owner in pairs(self.owners) do
        if owner == resource then self:remove(keyName) end
    end
end

---Changes fields of a panel
---@param keyName string
---@param data table
function OwnablePanelBoard:update(keyName, data)
    local panel = self.panels[keyName]
    if not panel then return end
    for k, v in pairs(data) do panel[k] = v end
end

---@private
function OwnablePanelBoard:_draw()
    if not next(self.panels) then
        ClearInterval(self.interval --[[@as number]])
        self.interval = nil
        return
    end

    local wait = IDLE_MS
    if not cache.vehicle then
        local playerCoord = GetEntityCoords(cache.ped)

        for _, data in pairs(self.panels) do
            local coords = data.coords
            local dist = #(playerCoord - coords)
            if self.isVisible(data.keyName) and dist < data.drawMarkerDist then
                wait = 0
                local key = ""
                if not data.disableDrawMarker then
                    ---@diagnostic disable-next-line: param-type-mismatch
                    DrawMarker(20, coords.x, coords.y, coords.z - 0.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.5, 0.5, 0.5, 54, 255, 159, 100, false, true, 2, false, false, false, false)
                end

                if dist < 1.5 then
                    key = "E"
                    -- read only while the player stands at a panel
                    ---@diagnostic disable-next-line: ox/keybind
                    if IsControlJustPressed(0, 38) then
                        self.onOpen(data.keyName)
                        Wait(1000)
                    end
                end

                local panelText = GetTableText(data.ownerPanelText)
                UiDrawText3D(coords, { { key, panelText } }, data.keyName)
            end
        end
    end

    if wait ~= self.wait then
        self.wait = wait
        SetInterval(self.interval --[[@as number]], wait)
    end
end
