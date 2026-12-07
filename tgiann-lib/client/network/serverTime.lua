local syncedTime = GlobalState.tgiLibOsTime or 0
local syncedAt = GetGameTimer()

---@param time integer the server's os.time()
local function sync(time)
    syncedTime = time
    syncedAt = GetGameTimer()
end

AddStateBagChangeHandler("tgiLibOsTime", "global", function(_, _, value)
    if value then sync(value) end
end)

CreateThread(function()
    local time = lib.callback.await("tgiann-lib:getServerTime", false)
    if time then sync(time) end
end)

---@return integer
function tgiLib.GetServerTime()
    return syncedTime + (GetGameTimer() - syncedAt) // 1000
end
