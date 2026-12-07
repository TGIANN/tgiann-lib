---Whether the player may see and use the prompt now (job, gang, grade, duty, vehicle, business filters)
---@param notifData DrawTextUiData
---@param forTarget? boolean asked by the target, which has the NUI focus
---@return boolean?
local function canAccess(notifData, forTarget)
    if not forTarget and IsNuiFocused() then return false end
    if IsPauseMenuActive() then return false end

    if notifData.canShow then
        local success, result = pcall(notifData.canShow)
        if not success then return end
        if success and not result then return false end
    end

    local jobData = tgiLib.GetJobData()
    local playerGrade = jobData.grade

    if notifData.jobs then
        if not tgiLib.HasJobOrGangGrade(notifData.jobs, jobData.name, playerGrade) then return false end
    end

    if (config.framework == "qb" or config.framework == "aicore") and notifData.gangs then
        local gangData = tgiLib.GetGangData()
        if not tgiLib.HasJobOrGangGrade(notifData.gangs, gangData.name, gangData.grade) then return false end
    end

    if notifData.grade and notifData.grade < playerGrade then return false end
    if notifData.duty and not tgiLib.IsOnDuty() then return false end
    if notifData.car ~= nil then
        if notifData.car and not cache.vehicle then return false end
        if not notifData.car and cache.vehicle then return false end
    end
    if notifData.boss and not tgiLib.isBoss() then return false end
    if notifData.playerOwnable and not PlayerHasOwnable(notifData.playerOwnable, true) then return false end

    return true
end

---The prompt as a target option (configCore.textUiAsTarget)
---@param data DrawTextUiData
---@return table[]
local function buildTargetOptions(data)
    local label = type(data.text) == "table" and data.text[config.lang] or data.text
    local distance = data.pressDistance or data.maxDistance or 2.5
    return {
        {
            label = label,
            icon = data.icon,
            iconColor = data.iconColor,
            distance = distance,
            canInteract = function()
                return cache(data.name, function()
                    return canAccess(data, true)
                end, 2000)
            end,
            onSelect = function()
                if data.event then TriggerEvent(data.event, data.data) end
                if data.onPressed then
                    Citizen.CreateThreadNow(function()
                        data.onPressed(data)
                    end)
                end
            end
        }
    }
end

---The key prompts of AddDrawTextUi (client/interface/rightMenu.lua) by name: an ox_lib point each, or a target zone
---when configCore.textUiAsTarget is on. A prompt added through the export belongs to the resource that added it.
---@class KeyPromptRegistry : OxClass
---@field prompts table<string, table> name -> ox_lib point, or { isTarget = true, data = DrawTextUiData }
---@field owners table<string, string> name -> resource that added it through the export
KeyPromptRegistry = Class("KeyPromptRegistry")

KeyPromptRegistry.canAccess = canAccess

---Fills in what the table form of AddDrawTextUi leaves out: coords from the old `coord`, a name from the coords,
---job / gang filters from a single `job` / `gang` name
---@param data DrawTextUiData
---@return DrawTextUiData
function KeyPromptRegistry.normalize(data)
    data.coords = data.coord or data.coords
    data.name = data.name or (data.coords.x .. "_" .. data.coords.y .. "_" .. data.coords.z)
    if type(data.job) == "string" then data.jobs = { [data.job] = true } end
    if type(data.gang) == "string" then data.gangs = { [data.gang] = true } end
    return data
end

function KeyPromptRegistry:constructor()
    self.prompts = {}
    self.owners = {}
end

---Adds a prompt; the same name replaces the earlier one
---@param owner string? resource that called the export
---@param data DrawTextUiData normalized (coords, name, jobs / gangs filled in)
function KeyPromptRegistry:add(owner, data)
    self.owners[data.name] = owner or self.owners[data.name]
    if configCore.textUiAsTarget then return self:_addTarget(data) end
    self:_addPoint(data)
end

---@param name string
function KeyPromptRegistry:remove(name)
    local prompt = self.prompts[name]
    if not prompt then return end

    if prompt.isTarget then
        exports[cache.resource]:RemoveTargetZone(name)
    else
        prompt:remove()
        DrawTexts:close(name)
    end
    self.prompts[name] = nil
    self.owners[name] = nil
end

---Changes fields of a prompt
---@param name string
---@param data DrawTextUiData|table
function KeyPromptRegistry:update(name, data)
    local prompt = self.prompts[name]
    if not prompt then return end

    if prompt.isTarget then
        for key, value in pairs(data) do prompt.data[key] = value end
        local merged = KeyPromptRegistry.normalize(prompt.data)
        local owner = self.owners[name]
        self:remove(name)
        self:add(owner, merged --[[@as DrawTextUiData]])
        return
    end

    if data.button then
        local keyNumber = Keys[data.button:upper()]
        assert(keyNumber, "Invalid key: " .. data.button)
    end

    for key, value in pairs(data) do prompt[key] = value end
end

---A stopped resource takes its prompts along: its onPressed functions are gone, and a restart would add a second
---prompt under a new name
---@param resource string
function KeyPromptRegistry:dropResource(resource)
    for name, owner in pairs(self.owners) do
        if owner == resource then self:remove(name) end
    end
end

---@private
---@param data DrawTextUiData
function KeyPromptRegistry:_addTarget(data)
    local old = self.prompts[data.name]
    if old then
        if old.isTarget then
            exports[cache.resource]:RemoveTargetZone(data.name)
        else
            old:remove()
            DrawTexts:close(data.name)
        end
    end

    exports[cache.resource]:AddTargetSphereZone({
        coords = data.coords.xyz,
        name = data.name,
        radius = 0.5,
        options = buildTargetOptions(data)
    })

    self.prompts[data.name] = {
        isTarget = true,
        name = data.name,
        coords = data.coords,
        text = data.text,
        data = data,
    }
end

---@private
---@param data DrawTextUiData
function KeyPromptRegistry:_addPoint(data)
    local keyNumber = Keys[data.button:upper()]
    assert(keyNumber, "Invalid key: " .. data.button)

    if self.prompts[data.name] then
        self.prompts[data.name]:remove()
        DrawTexts:close(data.name)
    end

    local pointDistance = data.maxDistance
    if data.drawMarker and data.drawMarker.dist and data.drawMarker.dist > pointDistance then
        pointDistance = data.drawMarker.dist
    end

    local registry = self
    local point = lib.points.new({
        coords = data.coords.xyz,
        distance = pointDistance,
        name = data.name,
        text = data.text,
        pressDistance = data.pressDistance,
        car = data.car,
        jobs = data.jobs,
        gangs = data.gangs,
        duty = data.duty,
        boss = data.boss,
        grade = data.grade,
        event = data.event,
        data = data.data,
        playerOwnable = data.playerOwnable,
        keyNumber = keyNumber,
        button = data.button,
        canAccess = false,
        buttonOpen = false,
        maxDistance = data.maxDistance,
        onPressed = data.onPressed,
        canShow = data.canShow,
        drawMarker = data.drawMarker,
    })

    function point:closeButton()
        if not self.buttonOpen then return end
        DrawTexts:close(self.name)
        self.buttonOpen = false
    end

    function point:onEnter()
        -- nearby() handles opening the button based on the exact distance band.
        self.canAccess = canAccess(self)
    end

    function point:onExit()
        -- Leaving the outer boundary: make sure the button UI is gone.
        self:closeButton()
    end

    function point:nearby()
        if not registry.prompts[self.name] then return end

        local canAccessLocation = cache(self.name, function()
            return canAccess(self)
        end, 2000)

        if self.canAccess and not canAccessLocation then
            self:closeButton()
        end

        self.canAccess = canAccessLocation
        if not self.canAccess then
            if self.buttonOpen then self:closeButton() end
            return
        end

        -- Draw the marker whenever inside its configured radius
        if self.drawMarker and self.currentDistance < (self.drawMarker.dist or self.maxDistance) then
            local mCoords = self.drawMarker.coords or self.coords
            DrawMarker(
                self.drawMarker.type,
                mCoords.x,
                mCoords.y,
                mCoords.z,
                0.0, 0.0, 0.0,
                0.0, 0.0, 0.0,
                self.drawMarker.size.x,
                self.drawMarker.size.y,
                self.drawMarker.size.z,
                self.drawMarker.color.r,
                self.drawMarker.color.g,
                self.drawMarker.color.b,
                self.drawMarker.color.a,
                self.drawMarker.bobUpAndDown or false,
                self.drawMarker.safeCamera or false,
                2, false,
                ---@diagnostic disable-next-line: param-type-mismatch
                nil, nil,
                false
            )
        end

        -- Button UI is tied strictly to maxDistance regardless of marker radius
        if self.currentDistance > self.maxDistance then
            if self.buttonOpen then self:closeButton() end
            return
        end

        local uiText = self.currentDistance < self.pressDistance
            and self.button
            or math.ceil(self.currentDistance) .. "m"

        DrawTexts:open(self.name, uiText, self.text)
        self.buttonOpen = true

        if IsDisabledControlJustReleased(0, self.keyNumber) and self.currentDistance <= self.pressDistance then
            if self.event then TriggerEvent(self.event, self.data) end
            if self.onPressed then
                Citizen.CreateThreadNow(function()
                    self.onPressed(self)
                end)
            end
        end
    end

    self.prompts[data.name] = point
end

KeyPrompts = KeyPromptRegistry:new()
