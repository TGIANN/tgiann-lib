---Hooks other scripts register on business actions (exports RegisterOwnableHook / RemoveOwnableHooks), by event
---@class OwnableHookRegistry : OxClass
---@field byEvent table<string, table[]> callable hook objects: resource, hookId and the register options
---@field lastId integer
OwnableHookRegistry = Class("OwnableHookRegistry")

function OwnableHookRegistry:constructor()
    self.byEvent = {}
    self.lastId = 0
end

---@param event string
---@param payload table
---@return boolean continue false when a hook cancelled the action
---@return table result merged table responses of the hooks (query hooks)
function OwnableHookRegistry:trigger(event, payload)
    local result = {}
    local hooks = self.byEvent[event]
    if not hooks then return true, result end

    for i = 1, #hooks do
        local hook = hooks[i]
        if not hook.keyFilter or hook.keyFilter[payload.keyName] then
            if hook.print then
                print(("Triggering ownable hook %s:%s"):format(hook.resource, event))
            end
            local ok, response = pcall(hook, payload)
            if not ok then
                print(("Ownable hook error (%s:%s): %s"):format(hook.resource, event, response))
            elseif response == false then
                return false, result
            elseif type(response) == "table" then
                for k, v in pairs(response) do
                    if k == "multiplier" and type(v) == "number" then
                        result.multiplier = (result.multiplier or 1) * v
                    elseif k == "label" and type(v) == "string" then
                        result.label = result.label and (result.label .. " " .. v) or v
                    else
                        result[k] = v
                    end
                end
            end
        end
    end
    return true, result
end

---@param resource string
---@param event string
---@param cb fun(payload: table): boolean? return false to cancel the action
---@param options? { keyFilter?: table<string, boolean>, print?: boolean }
---@return number hookId
function OwnableHookRegistry:register(resource, event, cb, options)
    self.byEvent[event] = self.byEvent[event] or {}

    local wrapped = setmetatable({}, { __call = function(_, ...) return cb(...) end })
    wrapped.resource = resource
    self.lastId += 1
    wrapped.hookId = self.lastId

    if options then
        for k, v in pairs(options) do wrapped[k] = v end
    end

    self.byEvent[event][#self.byEvent[event] + 1] = wrapped
    return self.lastId
end

---@param resource string
---@param id? number one hook of the resource, or all of them
function OwnableHookRegistry:remove(resource, id)
    for _, hooks in pairs(self.byEvent) do
        for i = #hooks, 1, -1 do
            if hooks[i].resource == resource and (not id or hooks[i].hookId == id) then
                table.remove(hooks, i)
            end
        end
    end
end

OwnableHooks = OwnableHookRegistry:new()
