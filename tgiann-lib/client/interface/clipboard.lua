-- The NUI frame has no Clipboard API and `execCommand("copy")` only runs while the page has focus during a real
-- click or key press, so a copy started from Lua first tries silently with keyboard focus and, when the browser
-- refuses it, shows a small "Copy" window whose button / Enter / Ctrl+C is that key press.
-- NUI focus is a per-resource vote (SET_NUI_FOCUS), so this only adds and removes tgiann-lib's own vote; a caller
-- whose own screen holds the focus keeps it. A core panel holding the focus loses it: do not call from one.

local SILENT_TIMEOUT = 2000 -- ms Lua waits for the silent attempt before giving the focus back
local FOCUS_CHECK = 500     -- ms between checks that the open window can still be reached
local MAX_LENGTH = 65536

local lastId = 0

---@class CopyRequest
---@field id integer
---@field promise promise
---@field windowOpen boolean

---@type CopyRequest?
local current = nil

---@param copied boolean
---@param closePage boolean true when Lua ends the request on its own, so the page drops it too
local function finish(copied, closePage)
    local request = current
    if not request then return end
    current = nil
    if closePage then SendUiMessage("copyText:cancel", { id = request.id }) end
    SetNuiFocus(false, false)
    request.promise:resolve(copied)
end

---@param data unknown
---@return boolean
local function isCurrent(data)
    return current ~= nil and type(data) == "table" and data.id == current.id
end

---Copies text to the player's clipboard. Yields until it is copied or the player closes the window.
---Returns false at once while another copy is still running.
---@param text string
---@return boolean copied
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.CopyText = function(text)
    if type(text) ~= "string" or text == "" or #text > MAX_LENGTH then return false end
    if current then return false end

    lastId = lastId + 1
    ---@type CopyRequest
    local request = { id = lastId, promise = promise.new(), windowOpen = false }
    current = request
    SetNuiFocus(true, false)
    SendUiMessage("copyText", { id = request.id, text = text })
    SetTimeout(SILENT_TIMEOUT, function()
        if current == request and not request.windowOpen then finish(false, true) end
    end)
    return Citizen.Await(request.promise)
end

-- the page answers the silent attempt; the window opens only when Lua says the request is still current
RegisterNuiCallback("copyText:silent", function(data, cb)
    if not isCurrent(data) then return cb({ open = false }) end
    if data.copied == true then
        cb({ open = false })
        return finish(true, false)
    end

    local request = current --[[@as CopyRequest]]
    request.windowOpen = true
    SetNuiFocus(true, true)
    cb({ open = true })
    -- another script released the focus (a core panel closing): the window can no longer be used
    CreateThread(function()
        while current == request do
            Wait(FOCUS_CHECK)
            if current == request and not IsNuiFocused() then finish(false, true) end
        end
    end)
end)

RegisterNuiCallback("copyText:close", function(data, cb)
    cb({ ok = true })
    if not isCurrent(data) then return end
    finish(data.copied == true, false)
end)
