-- On / off duty of the owners and employees of every ownable business. Any script asks or changes it through the
-- exports below and puts its own clock in point on top; core keeps the state, sets it to the default
-- (configCore.playerOwnable.defaultOnDuty) when someone joins a business and when they come online, and for
-- businesses that hand out a framework job (changeJob) it follows the job's own duty both ways.
--
--   exports["tgiann-lib"]:GetOwnableDuty(keyName, source)           -> boolean
--   exports["tgiann-lib"]:SetOwnableDuty(source, keyName, onDuty)   -> boolean (false: not a member)
--   exports["tgiann-lib"]:GetOwnableOnDutyPlayers(keyName)          -> source[]
--   AddEventHandler("tgiann-lib:server:ownableDutyChanged", function(keyName, source, citizenId, onDuty) end)
--   client: exports["tgiann-lib"]:IsOwnableOnDuty(keyName), event "tgiann-lib:client:ownableDutyChanged" (keyName, onDuty)

-- Coming online: the default duty. A framework duty change on a business job: the business duty follows it
---@diagnostic disable-next-line: unused-local
AddEventHandler("tgiLib:server:jobStateChanged", function(src, data)
    if not data.online then return OwnableDuty:forget(data.citizenid) end
    if data.oldJobName == nil then return OwnableDuty:prepare(data.citizenid) end
    if data.oldJobName ~= data.jobName then return end
    for keyName in pairs(GetPlayerControlPanelKeyNames(data.citizenid, true)) do
        local panel = OwnableDuty.getPanel(keyName)
        if panel and panel.changeJob and panel.changeJob.name == data.jobName then
            OwnableDuty:set(keyName, data.citizenid, data.onDuty == true, true)
        end
    end
end)

---@param keyName string
---@param src integer
---@return boolean
Export("GetOwnableDuty", function(keyName, src)
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    return xPlayer ~= nil and OwnableDuty:isOnDuty(keyName, tgiLib.getCid(xPlayer))
end)

---@param src integer
---@param keyName string
---@param onDuty boolean
---@return boolean ok false when the player is not the owner or an employee of the business
Export("SetOwnableDuty", function(src, keyName, onDuty)
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return false end
    local cid = tgiLib.getCid(xPlayer)
    if not GetPlayerControlPanelKeyNames(cid, true)[keyName] then return false end
    OwnableDuty:set(keyName, cid, onDuty == true)
    return true
end)

---@param keyName string
---@return integer[]
Export("GetOwnableOnDutyPlayers", function(keyName)
    return OwnableDuty:onDutySources(keyName)
end)
