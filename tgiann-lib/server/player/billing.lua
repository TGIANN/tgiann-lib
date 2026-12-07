-- server: a bill from one player to another on every framework. ai-core: its billing layer (the active billing
-- script, else its own bills); ESX: esx_billing's table (paid to the job's society); QBCore: qb-phone's invoices.

---Sends a bill. The biller and the billed player must be loaded, apart and within 10 m (the hand-over of a bill).
---@param fromSrc integer
---@param toSrc integer
---@param amount number
---@param label string
---@param job? string the job the money goes to (default: the biller's job)
---@return boolean ok
---@return "SELF"|"OFFLINE"|"FAR"|"AMOUNT"|"NO_BILLING"|nil error
function tgiLib.SendBill(fromSrc, toSrc, amount, label, job)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return false, "AMOUNT" end
    if fromSrc == toSrc then return false, "SELF" end
    local biller, billed = tgiLib.getFrameworkPlayer(fromSrc), tgiLib.getFrameworkPlayer(toSrc)
    if not biller or not billed then return false, "OFFLINE" end
    if #(GetEntityCoords(GetPlayerPed(fromSrc)) - GetEntityCoords(GetPlayerPed(toSrc))) > 10.0 then return false, "FAR" end
    job = job or tgiLib.GetJobData(biller).name

    if config.framework == "aicore" then
        AiLib.billing.send({ to = toSrc, amount = amount, label = label, from = fromSrc, job = job })
        return true
    end
    if config.framework == "esx" then
        if not IsResourceStarted("esx_billing") then return false, "NO_BILLING" end
        MySQL.insert.await("INSERT INTO `billing` (`identifier`, `sender`, `target_type`, `target`, `label`, `amount`) VALUES (?, ?, ?, ?, ?, ?)", {
            tgiLib.getCid(billed), tgiLib.getCid(biller), "society", "society_" .. job, label, amount,
        })
        return true
    end
    if config.framework == "qb" then
        if GetResourceState("qb-phone") == "missing" then return false, "NO_BILLING" end
        MySQL.insert.await("INSERT INTO `phone_invoices` (`citizenid`, `amount`, `society`, `sender`, `sendercitizenid`) VALUES (?, ?, ?, ?, ?)", {
            tgiLib.getCid(billed), amount, job, tgiLib.getCharacterFristname(biller), tgiLib.getCid(biller),
        })
        TriggerClientEvent("qb-phone:RefreshPhone", toSrc)
        return true
    end
    return false, "NO_BILLING"
end
