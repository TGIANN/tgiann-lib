-- server: a player's phone number on every framework and phone script

---The phone number of a loaded player: tgiann-phone, ai-core's phone layer (whichever phone runs), lb-phone,
---codem-phone, else the framework's own (QBCore charinfo.phone, ESX users.phone_number); nil when there is none
---@param src integer
---@return string|nil
function tgiLib.GetPhoneNumber(src)
    if IsResourceStarted("tgiann-phone") then
        local number = exports["tgiann-phone"]:GetPhoneNumber(src)
        if number then return number end
    end
    if config.framework == "aicore" then return AiLib.phone.number(src) end
    if IsResourceStarted("lb-phone") then return exports["lb-phone"]:GetEquippedPhoneNumber(src) end
    if IsResourceStarted("codem-phone") then return exports["codem-phone"]:GetPhoneNumberBySource(src) end
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return nil end
    if config.framework == "qb" then return xPlayer.PlayerData.charinfo.phone end
    if config.framework == "esx" then
        return MySQL.scalar.await("SELECT `phone_number` FROM `users` WHERE `identifier` = ? LIMIT 1", { tgiLib.getCid(xPlayer) })
    end
    return nil
end
