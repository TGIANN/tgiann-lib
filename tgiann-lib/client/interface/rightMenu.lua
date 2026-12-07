---A key prompt at a position (AddDrawTextUi): the text with its key shows near it, the key runs onPressed / event
---@class DrawTextUiData
---@field name? string unique id (default: the coords)
---@field coords vector3|vector4
---@field coord? vector3|vector4 old name of coords
---@field button string key name from Keys ("E", "G"...)
---@field text string|table<string, string> text, or one per language
---@field maxDistance number the prompt shows inside this distance
---@field pressDistance? number the key works inside this distance
---@field event? string client event fired with data when the key is pressed
---@field data? any
---@field onPressed? fun(data: DrawTextUiData)
---@field canShow? fun(): boolean
---@field job? string
---@field jobs? string|string[]|table<string, boolean|integer|integer[]> job filter (tgiLib.HasJobOrGangGrade)
---@field gang? string
---@field gangs? string|string[]|table<string, boolean|integer|integer[]> gang filter (QBCore / ai-core)
---@field grade? integer
---@field duty? boolean only on duty
---@field boss? boolean only bosses
---@field car? boolean true: only in a vehicle, false: only on foot
---@field playerOwnable? string only owners / employees of this business type
---@field drawMarker? boolean
---@field icon? string target icon (configCore.textUiAsTarget)
---@field iconColor? string

-- The prompts live in KeyPrompts (client/classes/keyPromptRegistry.lua), the texts on the screen in DrawTexts
-- (client/classes/drawTextContext.lua).

---Adds a key prompt; the old form passes (button, text, maxDistance, pressDistance, coords, car, job, duty, boss, grade)
---@param input DrawTextUiData|string
---@param ... any old form arguments after the button
local function addDrawTextUi(input, ...)
    local owner = GetInvokingResource()
    ---@type DrawTextUiData
    local data
    if type(input) == "table" then
        data = KeyPromptRegistry.normalize(input)
    else
        -- beckward compatibility
        local args = { ... }
        local coords = args[4]
        local name = coords.x .. "_" .. coords.y .. "_" .. coords.z
        data = { name = name, button = input, text = args[1], maxDistance = args[2], pressDistance = args[3], car = args[5], coords = coords, job = args[6], duty = args[7], boss = args[8], grade = args[9] }
    end
    KeyPrompts:add(owner, data)
end

AddEventHandler("onResourceStop", function(resource)
    KeyPrompts:dropResource(resource)
end)

Export("AddDrawTextUi", addDrawTextUi)
Export("RemoveDrawTextUi", function(name) KeyPrompts:remove(name) end)
Export("UpdateDrawTextUi", function(name, data) KeyPrompts:update(name, data) end)
Export("addNotif", addDrawTextUi)

---Shows the key prompt UI; false when it already shows the same text and key
---@param name string
---@param button string
---@param text string|table<string, string>
---@return boolean
local function contextOpen(name, button, text)
    return DrawTexts:open(name, button, text)
end

Export("contextOpen", contextOpen)
Export("DrawTextOpen", contextOpen)

---Hides the key prompt UI
---@param name string
local function contextClose(name)
    DrawTexts:close(name)
end

Export("contextClose", contextClose)
Export("DrawTextClose", contextClose)

local showClosestMenu = false
lib.addKeybind({
    name = 'showClosestMenu',
    description = t("SHOW_MENU"),
    defaultKey = configCore.showClosestMenuKey or 'LMENU',
    onPressed = function()
        if showClosestMenu then return end
        showClosestMenu = true
        local allPoints = lib.points.getAllPoints()
        CreateThread(function()
            while showClosestMenu do
                local playerCoords = GetEntityCoords(cache.ped)
                for i = 1, #allPoints do
                    local point = allPoints[i]
                    if point and #(point.coords - playerCoords) < configCore.showClosestMenuDistance and cache(point.name, function() return KeyPromptRegistry.canAccess(point) end, 2000) then
                        local textLabel = type(point.text) == "table" and point.text[config.lang] or point.text
                        UiDrawText3D(point.coords, { { "", textLabel } }, point.name)
                    end
                end
                Wait(0)
            end
        end)
    end,
    onReleased = function()
        showClosestMenu = false
    end
})
