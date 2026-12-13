local controlPanels = {}
local waitSqlData = true
-- resolves true once the tables exist (renamed from v4 or created from sql.sql), false when the rename failed
local tablesReady = promise.new()

-- citizenIds whose job is currently being set by the ownable system itself.
-- Used to ignore the framework job-change event we trigger, so the sync handler
-- doesn't react to our own job changes (recursion guard).
local internalJobChange = {}

-- citizenIds being synced from an external framework job change. The framework
-- already applied their job, so SetPlayerJob must not re-apply it (avoids
-- overwriting the framework grade and re-triggering the job event).
local skipJobApply = {}

-- changeJob name -> panel keyName, kept in sync as panels register/update their job.
local ownableByJob = {}

-- Sentinel owner id for a bought business that has employees but no boss.
local NO_OWNER = "0"

---Citizen ids come back from SQL as strings while some frameworks hand out numbers: compare them as text.
---@param a any
---@param b any
---@return boolean
local function sameCid(a, b)
    return a ~= nil and b ~= nil and tostring(a) == tostring(b)
end

local override = configCore.playerOwnable.override

---@param panel table
---@return string
local function businessName(panel)
    return panel.tgiannShopData and panel.tgiannShopData.name or panel.keyName
end

---@param src? number the player, nil when a script or the server did it
---@param webhook string
---@param msg string
local function log(src, webhook, msg)
    TriggerEvent("tgiann-lib:discordLog", webhook, msg, src)
end

---@param keyName string
---@return CPlayerOwnable?
local function GetControlPanel(keyName)
    return controlPanels[keyName]
end
OwnableDuty.getPanel = GetControlPanel

---Post hooks for other resources after something on a business changed (see hooks.lua).
---The return value of post hooks is ignored, nothing can be cancelled here.
---@param panel CPlayerOwnable
---@param event string
---@param citizenIds string[]
---@param extra? table merged into the payload
local function NotifyOwnableChanged(panel, event, citizenIds, extra)
    local payload = { keyName = panel.keyName, businessName = businessName(panel), citizenIds = citizenIds }
    if extra then for k, v in pairs(extra) do payload[k] = v end end
    OwnableDuty:onOwnableChanged(event, payload)
    TriggerOwnableHooks(event, payload)
end

local CLOSE_REASONS = {
    LOG_COMPANY_EXPIRED = "expired",
    LOG_COMPANY_SELL_BACK = "sellBack",
    LOG_COMPANY_REMOVED = "removed",
    LOG_COMPANY_CLOSED = "closed",
}

---Pushes the buy-permission of a panel to every client, they hide the panel of an
---unbought business that players are not allowed to buy.
---@param panel CPlayerOwnable
function BroadcastOwnableBuyState(panel)
    TriggerClientEvent("tgiann-lib:company:updateBuyState", -1, panel.keyName, panel.canBuy ~= false)
end

---(Re)indexes a panel by its changeJob name, clearing a previous name if it changed.
---@param panel CPlayerOwnable
---@param oldJobName? string
local function IndexOwnableJob(panel, oldJobName)
    if oldJobName and ownableByJob[oldJobName] == panel.keyName then
        ownableByJob[oldJobName] = nil
    end
    if panel.changeJob and panel.changeJob.name then
        ownableByJob[panel.changeJob.name] = panel.keyName
    end
end

---@class PlayerOwnableParam
---@field keyName string
---@field rentMoneyPercent number
---@field rentPeriodDay number
---@field rentPayBeforeDay number
---@field price number
---@field priceType? "bank" | "cash" | string
---@field priceSymbol? string
---@field canHireEmployee? boolean
---@field canBuy? boolean Players may buy it themselves (default true). When false only an admin/job grants access
---@field maxEmployee? number
---@field changeJob? { name: string, bossGrade?: number, employeeGrade?: number, onDuty?: boolean }
---@field noMoneyMsg? string
---@field tgiannShopData? { subCategory: string, name: { tr: string, en: string } | string, description: { tr: string, en: string } | string, image: string, coords: vector3 }
---@field npcWorkspot? { coords: vector4, label: string } | false where an NPC hired for the business stands (w = heading) and
---the place name players see (tgiann-npc-life jobs); nil / false = no NPC works there right now

---@class CPlayerOwnable : PlayerOwnableParam
---@field isBought boolean
---@field employeeList {id: number, citizenId: string}[]
---@field owner string
---@field money number
---@field canRentTime number
---@field lastRentTime number
---@field rentTime number
---@field rentMultiplier? number scales rentPeriodDay for the current rent cycle (businessRentPeriod hook)
---@field new fun(self: CPlayerOwnable, data: PlayerOwnableParam, isBought: boolean): CPlayerOwnable
local PlayerOwnable = Class("CPlayerOwnable")

---@private
---@param data PlayerOwnableParam
---@param isBought boolean
function PlayerOwnable:constructor(data, isBought)
    for key, val in pairs(data) do self[key] = val end

    if self.canHireEmployee then self:LoadEmployeeList() end
    if isBought then self.isBought = true end

    controlPanels[self.keyName] = self
    IndexOwnableJob(self)
    BroadcastOwnableBuyState(self)
    return self
end

---Loads the business's employees from the database and sends each online one the business
function PlayerOwnable:LoadEmployeeList()
    self.canHireEmployee = true
    self.employeeList = MySQL.query.await('SELECT `id`, `citizenId`, `name` FROM `tgiann_lib_player_ownable_employee` WHERE keyName = ?', { self.keyName })

    -- after a script restart the clients get the business again
    lib.array.map(self.employeeList, function(employee)
        self:UpdateEmployeeClient(employee.citizenId, "add")
        return employee
    end)
end

---Copies the changed fields onto the business
---@param newData table
function PlayerOwnable:UpdateData(newData)
    local oldJobName = self.changeJob and self.changeJob.name
    for k, v in pairs(newData) do self[k] = v end
    if newData.changeJob ~= nil then IndexOwnableJob(self, oldJobName) end
end

---@param logKey? string t() key for the discord log; defaults to the rent-expired message
function PlayerOwnable:Delete(logKey)
    -- one close at a time: a second one (double sell back, sell back + rent expiry) waits behind the job resets and
    -- would otherwise read the owner of a business bought in the meantime; Buy refuses while this is set
    if self.closing then return end
    self.closing = true
    local ok, err = pcall(self.Close, self, logKey)
    self.closing = nil
    if not ok then error(err, 0) end
end

---@private
---@param logKey? string
function PlayerOwnable:Close(logKey)
    local wasBought = self.isBought
    local members = { self.owner }
    for i = 1, #(self.employeeList or {}) do members[#members + 1] = self.employeeList[i].citizenId end

    log(nil, configCore.webhooks.playerOwnable.expired, t(logKey or "LOG_COMPANY_EXPIRED", self.keyName, self.owner))
    self:ResetEmploymentToUnemployed()
    self:UpdateOwnerClient("remove")
    if self.employeeList and #self.employeeList > 0 then
        MySQL.query('DELETE FROM `tgiann_lib_player_ownable_employee` WHERE keyName = ?', { self.keyName })
        for i = 1, #self.employeeList do
            self:UpdateEmployeeClient(self.employeeList[i].citizenId, "remove")
        end
        self.employeeList = {}
    end
    -- the row goes by id while the business still counts as bought: no buyer's row can be inserted before it, and a
    -- restart after this never boots the business again with its money
    if self.id then
        MySQL.update.await('DELETE FROM `tgiann_lib_player_ownable` WHERE id = ?', { self.id })
    else
        MySQL.update.await('DELETE FROM `tgiann_lib_player_ownable` WHERE keyName = ?', { self.keyName })
    end
    -- the safe is read and the business closed with no wait in between: a withdraw before this is already out of it,
    -- an add during the delete above is in it, an add after this finds the business unbought
    local leftover = wasBought and math.floor(self.money or 0) or 0
    local owner = self.owner
    self.isBought = false
    self.money = 0
    self.owner = nil
    self.rentMultiplier = nil
    TriggerClientEvent("tgiann-lib:company:updateBoughtState", -1, self.keyName, false)
    local paidOut = self:PayClosedSafe(leftover, owner)
    if wasBought then
        NotifyOwnableChanged(self, "businessClosed", members, {
            reason = CLOSE_REASONS[logKey or "LOG_COMPANY_EXPIRED"] or "closed",
            owner = owner,
            paidOut = paidOut,
        })
    end
end

---The safe of a closing business (rent expired, sold back, closed, removed) goes to the owner's bank account, online
---or not (owner decision). Nothing passes to the next owner: a business without an owner, or a payment that failed,
---loses the money and the amount is printed.
---@param leftover number
---@param owner? string
---@return number paid money that reached the owner's bank account
function PlayerOwnable:PayClosedSafe(leftover, owner)
    if leftover <= 0 then return 0 end
    if not owner or owner == NO_OWNER then
        lib.print.warn(("Player Ownable %s closed without an owner, %s in its safe was dropped"):format(self.keyName, leftover))
        return 0
    end
    local ok, paid = pcall(tgiLib.AddMoneyByCid, owner, "bank", leftover, "tgiann-lib")
    if ok and paid then return leftover end
    lib.print.warn(("Player Ownable %s: %s in its safe could not be paid to %s (%s)"):format(self.keyName, leftover, owner, ok and "refused" or tostring(paid)))
    return 0
end

local RENT_CHECK_MS = 60000

---@type number? closes the businesses whose rent ran out, runs only while one is rented
local rentInterval

---Closes the businesses whose rent ran out; stops its interval when nothing is rented
local function checkRents()
    local time = os.time()
    local rented = false
    for _, data in pairs(controlPanels) do
        if data.isBought and data.lastRentTime then
            if time > data.lastRentTime then data:Delete() else rented = true end
        end
    end
    if rented then return end
    ClearInterval(rentInterval --[[@as number]])
    rentInterval = nil
end

---Sets when the rent runs out and when it can be paid again
function PlayerOwnable:CalcRentTime()
    if self.rentUnlimited then
        self.lastRentTime = nil
        self.canRentTime = nil
        return
    end
    local periodDay = self.rentPeriodDay * (self.rentMultiplier or 1)
    self.lastRentTime = self.rentTime + math.floor(periodDay * 86400)
    self.canRentTime = self.lastRentTime - (self.rentPayBeforeDay * 86400)
    if not rentInterval then rentInterval = SetInterval(checkRents, RENT_CHECK_MS) end
end

---Rent period this player would get on buy / pay rent, resolved through the businessRentPeriod query hook.
---@param src number
---@param citizenId string
---@return { multiplier: number, days: number, label?: string }
function PlayerOwnable:GetRentPeriodForPlayer(src, citizenId)
    local _, result = TriggerOwnableHooks("businessRentPeriod", {
        keyName = self.keyName,
        businessName = businessName(self),
        source = src,
        citizenId = citizenId,
        rentPeriodDay = self.rentPeriodDay,
        priceType = self.priceType or "bank",
    })
    local multiplier = result.multiplier or 1
    return {
        multiplier = multiplier,
        days = self.rentPeriodDay * multiplier,
        label = result.label,
    }
end

---What every client gets of the business
---@return table
function PlayerOwnable:GetData()
    return {
        keyName = self.keyName,
        priceSymbol = self.priceSymbol,
        priceType = self.priceType,
        isBought = self.isBought,
        price = self.price,
        rentPeriodDay = self.rentPeriodDay,
        rentPayBeforeDay = self.rentPayBeforeDay,
        rentMoney = self.rentMoney,
        canRentTime = self.canRentTime,
        lastRentTime = self.lastRentTime,
        money = self.money,
        canHireEmployee = self.canHireEmployee,
        canBuy = self.canBuy ~= false,
        canTransfer = self.canTransfer ~= false,
        canSellBack = self.canSellBack ~= false,
        rentUnlimited = self.rentUnlimited == true,
        rentMultiplier = self.rentMultiplier or 1,
        maxEmployee = self.maxEmployee,
        employeeList = self.employeeList,
        owner = self.owner,
        tgiannShopData = self.tgiannShopData,
        ownerResource = self.ownerResource,
        npcWorkspot = self.npcWorkspot,
    }
end

---Panel data plus the rent period this player gets on the next payment (boss menu).
---@param src number
function PlayerOwnable:GetDataForPlayer(src)
    local data = self:GetData()
    if self.rentUnlimited then return data end
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return data end
    local rentPeriod = self:GetRentPeriodForPlayer(src, tgiLib.getCid(xPlayer))
    data.nextRentPeriodDay = rentPeriod.days
    data.rentPeriodLabel = rentPeriod.label
    return data
end

---Sends the business, as this player may see it, to the player
---@param src integer
function PlayerOwnable:UpdateClient(src)
    TriggerClientEvent("tgiann-lib:company:UpdateData", src, self:GetDataForPlayer(src))
end

---Pays the next rent period from the player's money
---@param src integer
---@return table|false data the business's new data, false when the rent was not paid
function PlayerOwnable:PayRent(src)
    if self.rentUnlimited then return false end
    local time = os.time()
    if self.canRentTime > time then
        tgiLib.notif(src, t("COMPANY_U_CANT_RENT_PAY"), "error")
        return false
    end
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return false end
    local moneyType = self.priceType or 'bank'
    if tgiLib.removeMoney(xPlayer, moneyType, self.rentMoney) then
        -- paid early: the new period starts at the end of the current one, the days left are kept
        self.rentTime = math.max(time, self.lastRentTime)
        self.rentMultiplier = self:GetRentPeriodForPlayer(src, tgiLib.getCid(xPlayer)).multiplier
        self:CalcRentTime()
        self:UpdateClient(src)
        MySQL.update.await('UPDATE tgiann_lib_player_ownable SET rentTime = ?, rentMultiplier = ? WHERE id = ?', {
            self.rentTime, self.rentMultiplier, self.id
        })
        tgiLib.notif(src, t("COMPANY_PAYED_RENT"), "success")
        log(src, configCore.webhooks.playerOwnable.payRent, t("LOG_COMPANY_PAY_RENT", self.keyName, self.rentMoney))
        NotifyOwnableChanged(self, "businessRentPaid", { self.owner }, {
            citizenId = self.owner, rentMoney = self.rentMoney, priceType = moneyType,
            rentTime = self.rentTime, canRentTime = self.canRentTime, lastRentTime = self.lastRentTime,
        })
        return self:GetData()
    else
        local noMoneyMsg = self.noMoneyMsg or t("COMPANY_NO_MONEY")
        tgiLib.notif(src, noMoneyMsg, "error")
        return false
    end
end

---@param amount number
---@param resource? string resource that moved the money, sent with the balance event
function PlayerOwnable:AddMoney(amount, resource)
    if not self.isBought then return end
    self.money = self.money + amount
    -- taken before the wait: the business may close (and be bought again) while the write runs
    local owner, money = self.owner, self.money
    -- relative: two adds whose writes land out of order still sum up in the database
    MySQL.update.await('UPDATE tgiann_lib_player_ownable SET money = COALESCE(money, 0) + ? WHERE id = ?', {
        amount, self.id
    })
    NotifyOwnableChanged(self, "businessBalanceChanged", { owner }, { owner = owner, delta = amount, money = money, resource = resource or "tgiann-lib" })
end

---@param src integer
---@return boolean
function PlayerOwnable:IsOwner(src)
    if not self.isBought then return false end
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return false end
    if tgiLib.getCid(xPlayer) ~= self.owner then return false end
    return true
end

---Pays the business's money to its owner
---@param src integer
---@return table|false data the business's new data, false when there was nothing to withdraw
function PlayerOwnable:Withdraw(src)
    if self.money <= 0 then
        tgiLib.notif(src, t("COMPANY_NO_MONEY_COMPANY"), "error")
        return false
    end
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return self:GetData() end
    -- zeroed before paying: a second withdraw while the payment runs finds the safe empty
    local withdrawn, owner = self.money, self.owner
    self.money = 0
    tgiLib.addMoney(xPlayer, 'cash', withdrawn)
    log(src, configCore.webhooks.playerOwnable.withdraw, t("LOG_COMPANY_WITHDRAW", self.keyName, withdrawn))
    self:UpdateClient(src)
    MySQL.update.await('UPDATE tgiann_lib_player_ownable SET money = COALESCE(money, 0) - ? WHERE id = ?', {
        withdrawn, self.id
    })
    NotifyOwnableChanged(self, "businessMoneyWithdrawn", { owner }, { citizenId = owner, source = src, amount = withdrawn })
    -- self.money, not 0: an add that finished during the write above is already in it
    NotifyOwnableChanged(self, "businessBalanceChanged", { owner }, { owner = owner, delta = -withdrawn, money = self.money, resource = "tgiann-lib", withdrawnBy = owner })
    return self:GetData()
end

---Tells the online owner that the business was added to or removed from their list
---@param updateType "add"|"remove"
function PlayerOwnable:UpdateOwnerClient(updateType)
    if not self.isBought then return end
    local xPlayer = tgiLib.getPlayerById(self.owner)
    if not xPlayer then return end
    TriggerClientEvent("tgiann-lib:company:updatePlayerList", tgiLib.getSource(xPlayer), updateType, self.keyName)
end

---Tells an online employee that the business was added to or removed from their list
---@param citizenId string
---@param updateType "add"|"remove"
function PlayerOwnable:UpdateEmployeeClient(citizenId, updateType)
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if not xPlayer then return end
    TriggerClientEvent("tgiann-lib:company:updateEmployeeList", tgiLib.getSource(xPlayer), updateType, self.keyName)
end

---@param citizenId string
---@param jobName string
---@param grade number
---@param onDuty boolean
function PlayerOwnable:SetPlayerJob(citizenId, jobName, grade, onDuty)
    if not self.changeJob then return end
    if skipJobApply[citizenId] then return end
    internalJobChange[citizenId] = true
    local ok, err = pcall(function()
        local xPlayer = tgiLib.getPlayerById(citizenId)
        if xPlayer then
            tgiLib.setJob(xPlayer, jobName, grade or 0)
            if tgiLib.setJobDuty then tgiLib.setJobDuty(xPlayer, onDuty or false) end
            return
        end

        tgiLib.setJobOffline(citizenId, jobName, grade or 0)
    end)
    internalJobChange[citizenId] = nil
    if not ok then error(err) end
end

---@param citizenId string
function PlayerOwnable:SetPlayerJobToOwner(citizenId)
    if not self.changeJob then return end
    self:SetPlayerJob(citizenId, self.changeJob.name, self.changeJob.bossGrade or 0, self.changeJob.onDuty ~= false)
end

---@param citizenId string
function PlayerOwnable:SetPlayerJobToEmployee(citizenId)
    if not self.changeJob then return end
    self:SetPlayerJob(citizenId, self.changeJob.name, self.changeJob.employeeGrade or 0, self.changeJob.onDuty ~= false)
end

---@param citizenId string
function PlayerOwnable:SetPlayerJobToUnemployed(citizenId)
    self:SetPlayerJob(citizenId, tgiLib.GetUnemployedJob().name, tgiLib.GetUnemployedJob().grade, false)
end

---Sets the owner and every employee to unemployed when the business gave them its job
function PlayerOwnable:ResetEmploymentToUnemployed()
    if not self.changeJob then return end
    if self.owner and self.owner ~= NO_OWNER then self:SetPlayerJobToUnemployed(self.owner) end
    if self.employeeList then
        for i = 1, #self.employeeList do
            self:SetPlayerJobToUnemployed(self.employeeList[i].citizenId)
        end
    end
end

---@param owner string
---@param rentMultiplier? number
function PlayerOwnable:Buy(owner, rentMultiplier)
    if self.isBought or self.closing then return end
    self.isBought = true
    self.money = 0
    self.owner = owner
    self.rentTime = os.time()
    self.rentMultiplier = rentMultiplier or 1
    self.id = MySQL.insert.await('INSERT INTO `tgiann_lib_player_ownable` (keyName, owner, money, rentTime, rentMultiplier) VALUES (?, ?, ?, ?, ?)', {
        self.keyName, self.owner, 0, self.rentTime, self.rentMultiplier
    })
    self:CalcRentTime()
    self.rentMoney = math.floor(self.price * self.rentMoneyPercent)
    if owner ~= NO_OWNER then
        self:UpdateOwnerClient("add")
        self:SetPlayerJobToOwner(owner)
    end
    TriggerClientEvent("tgiann-lib:company:updateBoughtState", -1, self.keyName, true)
    NotifyOwnableChanged(self, "businessBought", { owner }, { owner = owner })
    return self:GetData()
end

---Transfers ownership of an already-bought business (claim from / release to NO_OWNER).
---@param citizenId string
function PlayerOwnable:SetOwner(citizenId)
    if not self.isBought then return end
    local previous = self.owner
    self:UpdateOwnerClient("remove")
    self.owner = citizenId
    MySQL.update.await('UPDATE tgiann_lib_player_ownable SET owner = ? WHERE id = ?', {
        self.owner, self.id
    })
    self:UpdateOwnerClient("add")
    NotifyOwnableChanged(self, "businessOwnerChanged", { previous, citizenId }, { previousOwner = previous, owner = citizenId })
end

---Hands the business over to another player (accepted transfer offer): swaps the boss
---job between the two players if this ownable manages one, then reassigns the owner.
---@param newOwnerCid string
function PlayerOwnable:TransferOwner(newOwnerCid)
    local oldOwner = self.owner
    if self.changeJob then
        if self:HasEmployee(newOwnerCid) then self:RemoveEmployee(newOwnerCid) end
        self:SetOwner(newOwnerCid)
        self:SetPlayerJobToOwner(newOwnerCid)
        if oldOwner and oldOwner ~= NO_OWNER then self:SetPlayerJobToUnemployed(oldOwner) end
    else
        self:SetOwner(newOwnerCid)
    end
end

---@param citizenId string
---@return integer|false index position in employeeList
function PlayerOwnable:HasEmployee(citizenId)
    if not self.canHireEmployee then return false end
    local index = lib.array.findIndex(self.employeeList, function(employee) return sameCid(employee.citizenId, citizenId) end)
    return index
end

---@param citizenId string
---@return boolean success, "maxEmployee"? failReason
function PlayerOwnable:AddEmployee(citizenId)
    if not self.canHireEmployee then return false end
    if self.isBought and sameCid(self.owner, citizenId) then return false end
    if self:HasEmployee(citizenId) then return false end
    if self.maxEmployee and #self.employeeList >= self.maxEmployee then return false, "maxEmployee" end
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if not xPlayer then return false end

    local name = tgiLib.getCharacterName(xPlayer)
    local id = MySQL.insert.await('INSERT INTO `tgiann_lib_player_ownable_employee` (keyName, citizenId, name) VALUES (?, ?, ?)', {
        self.keyName, citizenId, name
    })
    lib.array.push(self.employeeList, { id = id, citizenId = citizenId, name = name })
    self:UpdateEmployeeClient(citizenId, "add")
    self:SetPlayerJobToEmployee(citizenId)
    NotifyOwnableChanged(self, "businessEmployeeAdded", { citizenId }, { citizenId = citizenId, owner = self.owner })
    return true
end

---Fires an employee (closes the business when it has no owner and nobody is left)
---@param citizenId string
---@return boolean
function PlayerOwnable:RemoveEmployee(citizenId)
    local index = self:HasEmployee(citizenId)
    if not index then return false end

    local id = self.employeeList[index].id
    MySQL.query('DELETE FROM `tgiann_lib_player_ownable_employee` WHERE id = ?', { id })

    self.employeeList = lib.array.filter(self.employeeList, function(employee) return not sameCid(employee.citizenId, citizenId) end)
    self:UpdateEmployeeClient(citizenId, "remove")
    self:SetPlayerJobToUnemployed(citizenId)
    NotifyOwnableChanged(self, "businessEmployeeRemoved", { citizenId }, { citizenId = citizenId, owner = self.owner })
    if self.isBought and self.owner == NO_OWNER and #self.employeeList == 0 then
        self:Delete("LOG_COMPANY_CLOSED")
    end
    return true
end

---@param data PlayerOwnableParam
---@return CPlayerOwnable?
local function CreateControlPanel(data, isBought, fromSql)
    local Panel = GetControlPanel(data.keyName)
    if Panel then
        if fromSql then return lib.print.warn(("Player Ownable Added multiple times in SQL: %s"):format(data.keyName)) end -- the same business must not be created twice while core loads the rows from sql
        Panel.maxEmployee = data.maxEmployee
        -- set, not merged: a script that stops giving a spot takes it away
        Panel.npcWorkspot = data.npcWorkspot
        Panel:UpdateData({
            rentMoneyPercent = data.rentMoneyPercent,
            rentPeriodDay = data.rentPeriodDay,
            rentPayBeforeDay = data.rentPayBeforeDay,
            price = data.price,
            rentMoney = math.floor(data.price * data.rentMoneyPercent),
            priceType = data.priceType,
            priceSymbol = data.priceSymbol,
            tgiannShopData = data.tgiannShopData,
            changeJob = data.changeJob,
            canBuy = data.canBuy,
            canTransfer = data.canTransfer,
            canSellBack = data.canSellBack,
            rentUnlimited = data.rentUnlimited,
            ownerResource = data.ownerResource,
        })
        BroadcastOwnableBuyState(Panel)

        if Panel.isBought then
            Panel:CalcRentTime()
            -- after a script restart the clients get the business again
            Panel:UpdateOwnerClient("add")
        end
        if data.canHireEmployee then
            Panel:LoadEmployeeList()
        end
        -- its script started again or changed the business (name, spots): readers of its data take it again
        NotifyOwnableChanged(Panel, "businessUpdated", Panel.isBought and { Panel.owner } or {}, { owner = Panel.isBought and Panel.owner or nil })

        return Panel
    end

    return PlayerOwnable:new(data, isBought)
end

Export('CreateControlPanel', function(data)
    if override.active then return override.server.createControlPanel(data) end
    if waitSqlData then while waitSqlData do Wait(100) end end
    data.ownerResource = GetInvokingResource()
    return CreateControlPanel(data, false, false)
end)

CreateThread(function()
    if override.active then return end
    -- the v4 tables are renamed and missing ones created first; a failed rename was printed, the businesses stay unloaded
    -- until it is fixed (scripts waiting on them go on)
    if not Citizen.Await(tablesReady) then waitSqlData = false return end
    local response = MySQL.query.await('SELECT * FROM `tgiann_lib_player_ownable`')
    for i = 1, #response do
        CreateControlPanel(response[i], true, true)
    end
    waitSqlData = false
    -- rents that ran out while the server was off close now, not a minute later
    if rentInterval then checkRents() end
end)

---@param src number
---@param keyName string
local function GetControlPanelDataForPlayer(src, keyName)
    if override.active then return override.server.getControlPanelDataForPlayer(src, keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    local PanelData = Panel:GetData()
    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return end
    if not PanelData.isBought then
        if not PanelData.canBuy then
            tgiLib.notif(src, t("COMPANY_NOT_FOR_SALE"), "error")
            return { buyed = false, canBuy = false }
        end
        local rentPeriod = Panel:GetRentPeriodForPlayer(src, tgiLib.getCid(xPlayer))
        return {
            buyed = false,
            canBuy = true,
            price = PanelData.price,
            rentPeriodDay = rentPeriod.days,
            rentPeriodLabel = rentPeriod.label,
            rentUnlimited = PanelData.rentUnlimited,
            priceSymbol = PanelData.priceSymbol,
        }
    elseif sameCid(PanelData.owner, tgiLib.getCid(xPlayer)) then
        return {
            buyed = true,
            owner = true,
            data = Panel:GetDataForPlayer(src),
        }
    else
        tgiLib.notif(src, t("COMPANY_ALREADY_BUYED"), "error")
        return { buyed = true, owner = false }
    end
end

lib.callback.register("tgiann-lib:GetControlPanelDataForPlayer", function(source, keyName)
    return GetControlPanelDataForPlayer(source, keyName)
end)

---Per-script owned limit, matched on the resource that registered the panel
---(stamped in the CreateControlPanel export). Scripts without a limit only count
---toward the total limit
---@param citizenId string
---@param keyName string
---@return boolean allowed, string? resource, number? max
local function CheckOwnableTypeLimit(citizenId, keyName)
    local limits = configCore.playerOwnableLimits.maxOwnedPerScript
    if not limits then return true end

    local Panel = GetControlPanel(keyName)
    local ownerResource = Panel and Panel.ownerResource
    local max = ownerResource and limits[ownerResource]
    if not max then return true end

    local count = 0
    for ownedKey in pairs(GetPlayerControlPanelKeyNames(citizenId, false)) do
        local owned = GetControlPanel(ownedKey)
        if owned and owned.ownerResource == ownerResource then
            count += 1
        end
    end
    if count >= max then return false, ownerResource, max end
    return true
end

---Workplace limits: total and per-script counts of the businesses a player is
---employed at, owned ones included when ownerCountsAsWorkplace is set
---@param citizenId string
---@param keyName string
---@return boolean allowed, number? max, string? resource
local function CheckEmploymentLimit(citizenId, keyName)
    local limits = configCore.playerOwnableLimits
    local countOwner = limits.ownerCountsAsWorkplace ~= false

    local Panel = GetControlPanel(keyName)
    local ownerResource = Panel and Panel.ownerResource
    local scriptMax = ownerResource and limits.maxEmployedPerScript and limits.maxEmployedPerScript[ownerResource]

    local total, scriptCount = 0, 0
    for workKey, info in pairs(GetPlayerControlPanelKeyNames(citizenId, true)) do
        if not info.owner or countOwner then
            total += 1
            local workPanel = GetControlPanel(workKey)
            if ownerResource and workPanel and workPanel.ownerResource == ownerResource then
                scriptCount += 1
            end
        end
    end

    if limits.maxEmployed and total >= limits.maxEmployed then
        return false, limits.maxEmployed
    end
    if scriptMax and scriptCount >= scriptMax then
        return false, scriptMax, ownerResource
    end
    return true
end

---Logs a business purchase to tgiann-lib's own purchase history table.
---@param citizenId string
---@param keyName string
---@param price number
---@param priceType string
local function LogBusinessPurchase(citizenId, keyName, price, priceType)
    MySQL.insert("INSERT INTO tgiann_lib_player_ownable_purchases (citizenId, keyName, price, priceType, purchasedAt) VALUES (?, ?, ?, ?, ?)", {
        citizenId, keyName, price or 0, priceType or "bank", os.time()
    })
end

---Buys or rents a business for the player
---@param src integer
---@param keyName string
---@return any
local function ControlPanelBuy(src, keyName)
    if override.active then return override.server.controlPanelBuy(src, keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    if Panel.isBought or Panel.closing then
        tgiLib.notif(src, t("COMPANY_ALREADY_BUYED"), "error")
        return false
    end

    -- Not for sale: only an admin command or a framework job grants access
    if Panel.canBuy == false then
        tgiLib.notif(src, t("COMPANY_NOT_FOR_SALE"), "error")
        return false
    end

    local xPlayer = tgiLib.getFrameworkPlayer(src)
    if not xPlayer then return false end

    local citizenId = tgiLib.getCid(xPlayer)

    local playerControlPanels = GetPlayerControlPanelKeyNames(citizenId, false)
    local amount = 0
    for _, _ in pairs(playerControlPanels) do amount += 1 end

    if amount >= configCore.playerOwnableLimits.maxOwned then
        return tgiLib.notif(src, t("COMPANY_MAX_OWNABLE_LOCATIONS"), "error")
    end

    local typeOk, typeLabel, typeMax = CheckOwnableTypeLimit(citizenId, keyName)
    if not typeOk then
        return tgiLib.notif(src, t("COMPANY_MAX_OWNABLE_TYPE", typeMax, typeLabel), "error")
    end

    if Panel.changeJob then
        local jobData = tgiLib.GetJobData(xPlayer)
        if jobData.name ~= tgiLib.GetUnemployedJob().name then
            tgiLib.notif(src, t("COMPANY_MUST_BE_UNEMPLOYED"), "error")
            return false
        end
    end

    local moneyType = Panel.priceType or 'bank'
    if not TriggerOwnableHooks("businessBuy", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = src,
            citizenId = citizenId,
            price = Panel.price,
            priceType = moneyType,
        }) then
        return false
    end

    if tgiLib.removeMoney(xPlayer, moneyType, Panel.price) then
        local success = Panel:Buy(citizenId, Panel:GetRentPeriodForPlayer(src, citizenId).multiplier)
        if not success then
            tgiLib.addMoney(xPlayer, moneyType, Panel.price)
            tgiLib.notif(src, t("COMPANY_ALREADY_BUYED"), "error")
            return false
        end
        tgiLib.notif(src, t("COMPANY_BUYED_COMPANY"), "success")
        log(src, configCore.webhooks.playerOwnable.buy, t("LOG_COMPANY_BUY", Panel.keyName))
        LogBusinessPurchase(citizenId, Panel.keyName, Panel.price, moneyType)
        return success
    else
        local noMoneyMsg = Panel.noMoneyMsg or t("COMPANY_NO_MONEY")
        tgiLib.notif(src, noMoneyMsg, "error")
        return false
    end
end

RegisterNetEvent('tgiann-lib:company:buyCompany')
AddEventHandler('tgiann-lib:company:buyCompany', function(keyName)
    ControlPanelBuy(source, keyName)
end)

---@param src number
---@param keyName string
local function ControlPanelPayRent(src, keyName)
    if override.active then return override.server.controlPanelPayRent(src, keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    if not Panel:IsOwner(src) then return false end
    if not TriggerOwnableHooks("businessPayRent", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = src,
            citizenId = Panel.owner,
            rentMoney = Panel.rentMoney,
            priceType = Panel.priceType or "bank",
        }) then
        return false
    end
    return Panel:PayRent(src)
end


RegisterNetEvent("tgiann-lib:company:payRent")
AddEventHandler("tgiann-lib:company:payRent", function(keyName)
    ControlPanelPayRent(source, keyName)
end)

---@param src number
---@param keyName string
function ControlPanelGetMoney(src, keyName)
    if override.active then return override.server.controlPanelGetMoney(src, keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    if not Panel:IsOwner(src) then return false end
    if not TriggerOwnableHooks("businessWithdraw", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = src,
            citizenId = Panel.owner,
            amount = Panel.money or 0,
        }) then
        return false
    end
    return Panel:Withdraw(src)
end

RegisterNetEvent("tgiann-lib:company:getMoney")
AddEventHandler("tgiann-lib:company:getMoney", function(keyName)
    ControlPanelGetMoney(source, keyName)
end)

---@param keyName string
---@param money number
function ControlPanelAddMoney(keyName, money)
    if override.active then return override.server.controlPanelAddMoney(keyName, money) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    -- an unbought business drops the money: say so, the caller may give it back
    if not Panel.isBought then return false end
    -- a NaN / inf amount would turn the balance into NaN, after which every balance check passes
    local amount = tonumber(money)
    if not amount or amount ~= amount or amount == math.huge or amount == -math.huge then return false end
    -- whole amounts only: the database adds each amount to an int column, fractions would drift from memory
    money = math.floor(amount)
    if money == 0 then return true end
    if not TriggerOwnableHooks("businessAddMoney", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = nil,
            citizenId = Panel.owner,
            amount = money,
            resource = GetInvokingResource(),
        }) then
        return false
    end
    Panel:AddMoney(money, GetInvokingResource())
    return true
end

---@param keyName string
---@return number? money Nil when the panel does not exist or is not bought
function ControlPanelBalance(keyName)
    if override.active then return override.server.controlPanelBalance and override.server.controlPanelBalance(keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel or not Panel.isBought then return end
    return Panel.money or 0
end

---@param keyName string
---@param money number
---@return boolean success False when the panel is missing, not bought or holds less
function ControlPanelRemoveMoney(keyName, money)
    if override.active then return override.server.controlPanelRemoveMoney and override.server.controlPanelRemoveMoney(keyName, money) or false end
    local Panel = GetControlPanel(keyName)
    if not Panel or not Panel.isBought then return false end
    money = math.floor(tonumber(money) or 0)
    -- money ~= money: NaN fails every comparison and would pass the two below
    if money ~= money or money <= 0 or money == math.huge or (Panel.money or 0) < money then return false end
    if not TriggerOwnableHooks("businessRemoveMoney", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = nil,
            citizenId = Panel.owner,
            amount = money,
            resource = GetInvokingResource(),
        }) then
        return false
    end
    Panel:AddMoney(-money, GetInvokingResource())
    return true
end

---Businesses of a character: owned ones, and with includeEmployee the ones it works at
---@param citizenId string
---@param includeEmployee? boolean
---@return table<string, { owner: boolean }>
function GetPlayerControlPanelKeyNames(citizenId, includeEmployee)
    if override.active then return override.server.getPlayerControlPanelKeyNames(citizenId, includeEmployee) end
    local list = {}
    for key, data in pairs(controlPanels) do
        if data.isBought and sameCid(data.owner, citizenId) then
            list[key] = { owner = true }
        elseif includeEmployee and data:HasEmployee(citizenId) then
            list[key] = { owner = false }
        end
    end
    return list
end

---@param jobName string
---@return CPlayerOwnable?
local function GetOwnableByJob(jobName)
    local keyName = ownableByJob[jobName]
    return keyName and controlPanels[keyName] or nil
end

---Checks whether a player belongs to an ownable location that assigns the given job.
---@param citizenId string
---@param jobName string
---@return boolean isMember, string? keyName, "owner"|"employee"|nil role
local function IsPlayerInOwnableForJob(citizenId, jobName)
    if override.active then return override.server.isPlayerInOwnableForJob(citizenId, jobName) end
    for keyName, Panel in pairs(controlPanels) do
        if Panel.changeJob and Panel.changeJob.name == jobName then
            if Panel.isBought and sameCid(Panel.owner, citizenId) then
                return true, keyName, "owner"
            elseif Panel:HasEmployee(citizenId) then
                return true, keyName, "employee"
            end
        end
    end
    return false
end

---Runs fn while skipJobApply is set for the player, so ownable operations that call
---SetPlayerJob won't re-apply the framework job that triggered the sync.
---@param citizenId string
---@param fn function
local function withSkipJobApply(citizenId, fn)
    skipJobApply[citizenId] = true
    local ok, err = pcall(fn)
    skipJobApply[citizenId] = nil
    if not ok then error(err) end
end

---Sets an online player's framework job to unemployed without triggering the sync handler.
---@param citizenId string
local function RevertJobToUnemployed(citizenId)
    local xPlayer = tgiLib.getPlayerById(citizenId)
    if not xPlayer or not tgiLib.setJob then return end
    internalJobChange[citizenId] = true
    pcall(function() tgiLib.setJob(xPlayer, tgiLib.GetUnemployedJob().name, tgiLib.GetUnemployedJob().grade) end)
    internalJobChange[citizenId] = nil
end

---Removes the player from every job-managed ownable whose job differs from keepJobName.
---A leaving boss doesn't close the business while it still has employees; it just goes
---ownerless (NO_OWNER) until a new boss claims it or the rent expires.
---@param citizenId string
---@param keepJobName? string
local function LeaveJobManagedOwnables(citizenId, keepJobName)
    for _, Panel in pairs(controlPanels) do
        if Panel.changeJob and Panel.changeJob.name ~= keepJobName then
            if Panel.isBought and sameCid(Panel.owner, citizenId) then
                withSkipJobApply(citizenId, function()
                    if Panel.employeeList and #Panel.employeeList > 0 then
                        Panel:SetOwner(NO_OWNER)
                    else
                        Panel:Delete("LOG_COMPANY_CLOSED")
                    end
                end)
            elseif Panel:HasEmployee(citizenId) then
                withSkipJobApply(citizenId, function() Panel:RemoveEmployee(citizenId) end)
            end
        end
    end
end

---Reconciles a player's ownable membership after their framework job changed.
---The framework already applied the job, so memberships are synced without re-applying it.
---Ignores changes the ownable system itself made (guarded by internalJobChange).
---@param citizenId string
---@param jobName string
---@param grade number
local function OnFrameworkJobChange(citizenId, jobName, grade)
    if internalJobChange[citizenId] then return end
    if not next(ownableByJob) then return end -- no job-managed ownables exist

    LeaveJobManagedOwnables(citizenId, jobName)

    local Panel = GetOwnableByJob(jobName)
    if not Panel then return end

    if grade == (Panel.changeJob.bossGrade or 0) then
        -- Boss grade -> business owner.
        if sameCid(Panel.owner, citizenId) then return end
        if Panel.isBought then
            if Panel.owner ~= NO_OWNER then
                -- Owned by someone else; the player can't hold its boss job.
                RevertJobToUnemployed(citizenId)
                return
            end
            -- Claim the ownerless business (leaving the employee list if they were in it).
            withSkipJobApply(citizenId, function()
                Panel:SetOwner(citizenId)
                if Panel:HasEmployee(citizenId) then Panel:RemoveEmployee(citizenId) end
            end)
        else
            withSkipJobApply(citizenId, function() Panel:Buy(citizenId) end)
        end
    else
        -- Any other grade -> employee; the business doesn't need a boss.
        if Panel:HasEmployee(citizenId) then return end
        local wasOwner = Panel.isBought and sameCid(Panel.owner, citizenId)
        local hired = false
        withSkipJobApply(citizenId, function()
            if wasOwner then Panel:SetOwner(NO_OWNER) end -- demoted boss loses the panel
            if Panel.canHireEmployee then
                hired = Panel:AddEmployee(citizenId)
                if hired and not Panel.isBought then Panel:Buy(NO_OWNER) end
            end
            if wasOwner and not hired and (not Panel.employeeList or #Panel.employeeList == 0) then
                Panel:Delete("LOG_COMPANY_CLOSED") -- nobody left in the business
            end
        end)
        if not hired then
            -- No hiring / employee limit reached: revert to unemployed.
            RevertJobToUnemployed(citizenId)
        end
    end
end

---Returns the player's memberships and the bought-state of every panel.
lib.callback.register("tgiann-lib:GetPlayerOwnableState", function(source)
    local xPlayer = tgiLib.getFrameworkPlayer(source)
    if not xPlayer then return end
    local bought = {}
    -- Only the exceptions travel, everything else is buyable by default
    local noBuy = {}
    for keyName, Panel in pairs(controlPanels) do
        if Panel.isBought then bought[keyName] = true end
        if Panel.canBuy == false then noBuy[keyName] = true end
    end
    local cid = tgiLib.getCid(xPlayer)
    OwnableDuty:prepare(cid)
    return GetPlayerControlPanelKeyNames(cid, true), bought, noBuy, OwnableDuty:mine(cid)
end)

lib.callback.register("tgiann-lib:company:companyGetClosestPlayer", function(_, players)
    local arry = lib.array.map(players, function(player)
        local xPlayer = tgiLib.getFrameworkPlayer(player.source)
        if not xPlayer then return nil end
        player.name = tgiLib.getCharacterName(xPlayer)
        player.citizenId = tgiLib.getCid(xPlayer)
        return player
    end)
    return arry
end)

---Owner at src hires ("add") or fires ("remove") a player; the player is told the result
---@param src number
---@param action "add"|"remove"
---@param citizenid string
---@param keyName string
---@return boolean success
local function EmployeeAction(src, action, citizenid, keyName)
    local Panel = GetControlPanel(keyName)
    if not Panel then return false end
    if not Panel:IsOwner(src) then return false end
    local success, failReason
    if action == "add" then
        if Panel.changeJob then
            local xTarget = tgiLib.getPlayerById(citizenid)
            if not xTarget then return false end
            if tgiLib.GetJobData(xTarget).name ~= tgiLib.GetUnemployedJob().name then
                tgiLib.notif(src, t("COMPANY_EMPLOYEE_MUST_BE_UNEMPLOYED"), "error")
                return false
            end
            LeaveJobManagedOwnables(citizenid, Panel.changeJob.name) -- clear stale memberships
        end
        local workOk, workMax, workResource = CheckEmploymentLimit(citizenid, keyName)
        if not workOk then
            if workResource then
                tgiLib.notif(src, t("COMPANY_MAX_EMPLOYED_TYPE", workMax, workResource), "error")
            else
                tgiLib.notif(src, t("COMPANY_MAX_EMPLOYED", workMax), "error")
            end
            return false
        end

        if not TriggerOwnableHooks("businessHireEmployee", {
                keyName = keyName,
                businessName = businessName(Panel),
                source = src,
                ownerCitizenId = Panel.owner,
                citizenId = citizenid,
            }) then
            return false
        end
        success, failReason = Panel:AddEmployee(citizenid)
    elseif action == "remove" then
        if not TriggerOwnableHooks("businessFireEmployee", {
                keyName = keyName,
                businessName = businessName(Panel),
                source = src,
                ownerCitizenId = Panel.owner,
                citizenId = citizenid,
            }) then
            return false
        end
        success = Panel:RemoveEmployee(citizenid)
    end

    if not success then
        if failReason == "maxEmployee" then
            tgiLib.notif(src, t("COMPANY_MAX_EMPLOYEE"), "error")
        end
        return false
    end
    if action == "add" then
        log(src, configCore.webhooks.playerOwnable.hireEmployee, t("LOG_COMPANY_HIRE_EMPLOYEE", keyName, citizenid))
    else
        log(src, configCore.webhooks.playerOwnable.fireEmployee, t("LOG_COMPANY_FIRE_EMPLOYEE", keyName, citizenid))
    end
    tgiLib.notif(src, action == "add" and t("COMPANY_HIRE_EMPLOYEE_SUCCESS") or t("COMPANY_FIRE_EMPLOYEE_SUCCESS"), "success")
    Panel:UpdateClient(src)
    return true
end

RegisterNetEvent('tgiann-lib:company:employeeAction')
AddEventHandler('tgiann-lib:company:employeeAction', function(action, citizenid, keyName)
    EmployeeAction(source, action, citizenid, keyName)
end)

---@type table<string, { fromCid: string, toCid: string, price: number, priceType: string }>
local pendingTransfers = {}

---@param src number
---@param keyName string
---@param targetCid string
---@param price number
local function RequestTransfer(src, keyName, targetCid, price)
    if override.active then return override.server.requestTransfer(src, keyName, targetCid, price) end
    local Panel = GetControlPanel(keyName)
    if not Panel or not Panel:IsOwner(src) then return end
    if Panel.canTransfer == false then return end

    local xOwner = tgiLib.getFrameworkPlayer(src)
    if not xOwner then return end
    local ownerCid = tgiLib.getCid(xOwner)
    if targetCid == ownerCid then return end

    local xTarget = tgiLib.getPlayerById(targetCid)
    if not xTarget then
        return tgiLib.notif(src, t("COMPANY_TRANSFER_TARGET_NOT_FOUND"), "error")
    end

    if Panel.changeJob then
        local jobData = tgiLib.GetJobData(xTarget)
        if jobData.name ~= tgiLib.GetUnemployedJob().name then
            return tgiLib.notif(src, t("COMPANY_EMPLOYEE_MUST_BE_UNEMPLOYED"), "error")
        end
    end

    local targetAmount = 0
    for _, _ in pairs(GetPlayerControlPanelKeyNames(targetCid, false)) do targetAmount += 1 end
    if targetAmount >= configCore.playerOwnableLimits.maxOwned then
        return tgiLib.notif(src, t("COMPANY_MAX_OWNABLE_LOCATIONS"), "error")
    end

    local typeOk, typeLabel, typeMax = CheckOwnableTypeLimit(targetCid, keyName)
    if not typeOk then
        return tgiLib.notif(src, t("COMPANY_MAX_OWNABLE_TYPE", typeMax, typeLabel), "error")
    end

    price = tonumber(price) or 0
    if price < 0 then price = 0 end

    if not TriggerOwnableHooks("businessTransferRequest", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = src,
            fromCitizenId = ownerCid,
            toCitizenId = targetCid,
            price = price,
            priceType = Panel.priceType or 'bank',
            rentMultiplier = Panel.rentMultiplier or 1,
        }) then
        return
    end

    pendingTransfers[keyName] = { fromCid = ownerCid, toCid = targetCid, price = price, priceType = Panel.priceType or 'bank' }

    TriggerClientEvent("tgiann-lib:company:transferRequest", tgiLib.getSource(xTarget), {
        keyName = keyName,
        businessName = Panel.tgiannShopData and Panel.tgiannShopData.name or keyName,
        fromName = tgiLib.getCharacterName(xOwner),
        price = price,
        priceSymbol = Panel.priceSymbol,
    })
    tgiLib.notif(src, t("COMPANY_TRANSFER_REQUEST_SENT"), "success")
end

---@param src number
---@param keyName string
local function SellBack(src, keyName)
    if override.active then return override.server.sellBack and override.server.sellBack(src, keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel or not Panel:IsOwner(src) then return end
    if Panel.canSellBack == false then return end

    if not TriggerOwnableHooks("businessSellBack", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = src,
            citizenId = Panel.owner,
            money = Panel.money or 0,
        }) then
        return
    end

    Panel:Delete("LOG_COMPANY_SELL_BACK")
    tgiLib.notif(src, t("COMPANY_SELL_BACK_DONE"), "success")
end

RegisterNetEvent('tgiann-lib:company:sellBack')
AddEventHandler('tgiann-lib:company:sellBack', function(keyName)
    SellBack(source, keyName)
end)

RegisterNetEvent('tgiann-lib:company:requestTransfer')
AddEventHandler('tgiann-lib:company:requestTransfer', function(keyName, targetCid, price)
    RequestTransfer(source, keyName, targetCid, price)
end)

---@param src number
---@param keyName string
---@param accepted boolean
local function RespondTransfer(src, keyName, accepted)
    if override.active then return override.server.respondTransfer(src, keyName, accepted) end
    local pending = pendingTransfers[keyName]
    if not pending then return end

    local xTarget = tgiLib.getFrameworkPlayer(src)
    if not xTarget or tgiLib.getCid(xTarget) ~= pending.toCid then return end

    pendingTransfers[keyName] = nil

    local xOwner = tgiLib.getPlayerById(pending.fromCid)

    if not accepted then
        if xOwner then tgiLib.notif(tgiLib.getSource(xOwner), t("COMPANY_TRANSFER_DECLINED"), "error") end
        local declinedPanel = GetControlPanel(keyName)
        if declinedPanel then
            NotifyOwnableChanged(declinedPanel, "businessTransferDeclined", { pending.fromCid, pending.toCid }, { fromCitizenId = pending.fromCid, toCitizenId = pending.toCid, price = pending.price, priceType = pending.priceType })
        end
        return
    end

    local Panel = GetControlPanel(keyName)
    if not Panel or not Panel.isBought or not sameCid(Panel.owner, pending.fromCid) then
        return tgiLib.notif(src, t("COMPANY_TRANSFER_NO_LONGER_VALID"), "error")
    end

    if not xOwner then
        return tgiLib.notif(src, t("COMPANY_TRANSFER_NO_LONGER_VALID"), "error")
    end

    if Panel.changeJob then
        local jobData = tgiLib.GetJobData(xTarget)
        if jobData.name ~= tgiLib.GetUnemployedJob().name then
            return tgiLib.notif(src, t("COMPANY_EMPLOYEE_MUST_BE_UNEMPLOYED"), "error")
        end
    end

    local targetAmount = 0
    for _, _ in pairs(GetPlayerControlPanelKeyNames(pending.toCid, false)) do targetAmount += 1 end
    if targetAmount >= configCore.playerOwnableLimits.maxOwned then
        return tgiLib.notif(src, t("COMPANY_MAX_OWNABLE_LOCATIONS"), "error")
    end

    local typeOk, typeLabel, typeMax = CheckOwnableTypeLimit(pending.toCid, keyName)
    if not typeOk then
        return tgiLib.notif(src, t("COMPANY_MAX_OWNABLE_TYPE", typeMax, typeLabel), "error")
    end

    if not TriggerOwnableHooks("businessTransfer", {
            keyName = keyName,
            businessName = businessName(Panel),
            source = src,
            fromCitizenId = pending.fromCid,
            toCitizenId = pending.toCid,
            price = pending.price,
            priceType = pending.priceType,
            rentMultiplier = Panel.rentMultiplier or 1,
        }) then
        return
    end

    if pending.price > 0 then
        if not tgiLib.removeMoney(xTarget, pending.priceType, pending.price) then
            tgiLib.notif(src, t("COMPANY_NO_MONEY"), "error")
            return tgiLib.notif(tgiLib.getSource(xOwner), t("COMPANY_TRANSFER_FAILED_NO_MONEY"), "error")
        end
        tgiLib.addMoney(xOwner, pending.priceType, pending.price)
    end

    Panel:TransferOwner(pending.toCid)

    tgiLib.notif(src, t("COMPANY_TRANSFER_ACCEPTED_TARGET"), "success")
    tgiLib.notif(tgiLib.getSource(xOwner), t("COMPANY_TRANSFER_ACCEPTED_OWNER"), "success")
    log(src, configCore.webhooks.playerOwnable.transfer, t("LOG_COMPANY_TRANSFER", keyName, pending.fromCid, pending.toCid, tostring(pending.price)))
end

RegisterNetEvent('tgiann-lib:company:respondTransfer')
AddEventHandler('tgiann-lib:company:respondTransfer', function(keyName, accepted)
    RespondTransfer(source, keyName, accepted)
end)

---Pre hook before a business is removed by an admin command or the DeleteControlPanel export.
---@param Panel CPlayerOwnable
---@param src? number admin source, nil from an export
---@return boolean continue
local function CanRemoveBusiness(Panel, src)
    local members = { Panel.owner }
    for i = 1, #(Panel.employeeList or {}) do members[#members + 1] = Panel.employeeList[i].citizenId end
    return TriggerOwnableHooks("businessRemove", {
        keyName = Panel.keyName,
        businessName = businessName(Panel),
        source = src,
        citizenIds = members,
        isBought = Panel.isBought == true,
        resource = not src and GetInvokingResource() or nil,
        admin = src ~= nil,
    })
end

local ADD_MEMBER_FAIL_LANG = {
    notFound = "COMPANY_COMMAND_REMOVE_COMMAND_NOT_FOUND",
    invalidRole = "COMPANY_COMMAND_ADD_INVALID_ROLE",
    alreadyOwner = "COMPANY_COMMAND_ADD_ALREADY_OWNER",
    blocked = "COMPANY_COMMAND_BLOCKED_BY_HOOK",
    noEmployee = "COMPANY_COMMAND_ADD_NO_EMPLOYEE",
    maxEmployee = "COMPANY_COMMAND_ADD_MAX_EMPLOYEE",
    playerOffline = "COMPANY_COMMAND_ADD_PLAYER_NOT_FOUND",
}

---Gives a business to a player as its boss or as an employee without a purchase (admin / script grant).
---Runs the same pre hooks as the player paths with price = 0, priceType = "admin" and admin = true.
---@param keyName string
---@param citizenId string
---@param role? "owner"|"employee" default "owner"
---@param src? number admin running the command, nil when a script calls the export
---@return boolean success
---@return "notFound"|"invalidRole"|"alreadyOwner"|"blocked"|"noEmployee"|"maxEmployee"|"playerOffline"|"failed"? failReason
local function AddOwnableMember(keyName, citizenId, role, src)
    local Panel = GetControlPanel(keyName)
    if not Panel then return false, "notFound" end
    role = role or "owner"
    if role ~= "owner" and role ~= "employee" then return false, "invalidRole" end
    local resource = not src and GetInvokingResource() or nil

    if role == "owner" then
        if Panel.isBought then
            if sameCid(Panel.owner, citizenId) then return false, "alreadyOwner" end
            if not TriggerOwnableHooks("businessTransfer", {
                    keyName = Panel.keyName,
                    businessName = businessName(Panel),
                    source = src,
                    fromCitizenId = Panel.owner,
                    toCitizenId = citizenId,
                    price = 0,
                    priceType = "admin",
                    rentMultiplier = Panel.rentMultiplier or 1,
                    resource = resource,
                    admin = true,
                }) then
                return false, "blocked"
            end
            -- Reuses the transfer path so the old boss loses the job as well
            Panel:TransferOwner(citizenId)
        else
            if not TriggerOwnableHooks("businessBuy", {
                    keyName = Panel.keyName,
                    businessName = businessName(Panel),
                    source = src,
                    citizenId = citizenId,
                    price = 0,
                    priceType = "admin",
                    resource = resource,
                    admin = true,
                }) then
                return false, "blocked"
            end
            Panel:Buy(citizenId)
        end
    else
        if not Panel.canHireEmployee then return false, "noEmployee" end
        -- The employee row stores the character name, which only an online player gives
        if not tgiLib.getPlayerById(citizenId) then return false, "playerOffline" end
        if not TriggerOwnableHooks("businessHireEmployee", {
                keyName = Panel.keyName,
                businessName = businessName(Panel),
                source = src,
                ownerCitizenId = Panel.owner or NO_OWNER,
                citizenId = citizenId,
                resource = resource,
                admin = true,
            }) then
            return false, "blocked"
        end
        -- An employee needs an existing business, an unowned one is opened first
        if not Panel.isBought then Panel:Buy(NO_OWNER) end
        local added, failReason = Panel:AddEmployee(citizenId)
        if not added then return false, failReason or "failed" end
    end

    log(src, configCore.webhooks.playerOwnable.buy, t("LOG_COMPANY_ADMIN_ADD", Panel.keyName, citizenId, role))
    return true
end

---Takes a player out of a business without the owner's say (admin / script). A removed boss leaves
---the business ownerless while it still has employees; with nobody left it is closed.
---@param keyName string
---@param citizenId string
---@param src? number
---@return boolean success
---@return "notFound"|"notMember"|"blocked"? failReason
local function RemoveOwnableMember(keyName, citizenId, src)
    local Panel = GetControlPanel(keyName)
    if not Panel then return false, "notFound" end
    local resource = not src and GetInvokingResource() or nil

    if Panel.isBought and sameCid(Panel.owner, citizenId) then
        if not Panel.employeeList or #Panel.employeeList == 0 then
            if not CanRemoveBusiness(Panel, src) then return false, "blocked" end
            Panel:Delete("LOG_COMPANY_REMOVED")
            return true
        end
        if not TriggerOwnableHooks("businessTransfer", {
                keyName = Panel.keyName,
                businessName = businessName(Panel),
                source = src,
                fromCitizenId = Panel.owner,
                toCitizenId = NO_OWNER,
                price = 0,
                priceType = "admin",
                rentMultiplier = Panel.rentMultiplier or 1,
                resource = resource,
                admin = true,
            }) then
            return false, "blocked"
        end
        Panel:SetOwner(NO_OWNER)
        Panel:SetPlayerJobToUnemployed(citizenId)
        log(src, configCore.webhooks.playerOwnable.fireEmployee, t("LOG_COMPANY_ADMIN_REMOVE_OWNER", Panel.keyName, citizenId))
        return true
    end

    if not Panel:HasEmployee(citizenId) then return false, "notMember" end
    if not TriggerOwnableHooks("businessFireEmployee", {
            keyName = Panel.keyName,
            businessName = businessName(Panel),
            source = src,
            ownerCitizenId = Panel.owner,
            citizenId = citizenId,
            resource = resource,
            admin = true,
        }) then
        return false, "blocked"
    end
    Panel:RemoveEmployee(citizenId)
    log(src, configCore.webhooks.playerOwnable.fireEmployee, t("LOG_COMPANY_FIRE_EMPLOYEE", Panel.keyName, citizenId))
    return true
end

--- Exports
Export('RequestBusinessTransfer', function(src, keyName, targetCid, price)
    return RequestTransfer(src, keyName, targetCid, price)
end)

Export('GetControlPanelData', function(keyName)
    if override.active then return override.server.getControlPanelData(keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    return Panel:GetData()
end)

---Owner and employees of one business: { [citizenId] = true (owner) | false (employee) }. Reads that panel only,
---not every panel x every player. With the override active the override answers per player, so only online
---players are listed there.
---@param keyName string
---@return table<string, boolean>
Export('GetControlPanelMembers', function(keyName)
    local members = {}
    if override.active then
        local players = GetPlayers()
        for i = 1, #players do
            local xPlayer = tgiLib.getFrameworkPlayer(tonumber(players[i]) --[[@as integer]]) -- GetPlayers gives numeric ids
            local cid = xPlayer and tgiLib.getCid(xPlayer)
            local entry = cid and override.server.getPlayerControlPanelKeyNames(cid, true)[keyName]
            if entry then members[tostring(cid)] = entry.owner == true end
        end
        return members
    end
    local Panel = GetControlPanel(keyName)
    if not Panel then return members end
    -- the same rules as GetPlayerControlPanelKeyNames
    if Panel.isBought and Panel.owner and Panel.owner ~= NO_OWNER then members[tostring(Panel.owner)] = true end
    if Panel.canHireEmployee then
        local employees = Panel.employeeList or {}
        for i = 1, #employees do
            local cid = tostring(employees[i].citizenId)
            if members[cid] == nil then members[cid] = false end
        end
    end
    return members
end)

Export('GetAllControlPanels', function()
    if override.active then return override.server.getAllControlPanels() end
    local list = {}
    for keyName, panel in pairs(controlPanels) do
        list[keyName] = panel:GetData()
    end
    return list
end)

Export('DeleteControlPanel', function(keyName)
    if override.active then return override.server.deleteControlPanel(keyName) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    if not CanRemoveBusiness(Panel, nil) then return false end
    Panel:Delete("LOG_COMPANY_REMOVED")
    return true
end)

-- A script renamed the record its business is named after (an admin panel key): the business keeps its owner, money,
-- employees and rent time, only its keyName moves. Rows of a business whose panel is not registered right now (its
-- script is stopped) move too, so it finds them again when it starts.
---@param oldKeyName string
---@param newKeyName string
---@return boolean ok false = nothing moved (bad names, or a business already uses the new one)
Export('RenameControlPanel', function(oldKeyName, newKeyName)
    if override.active then return false end
    if type(oldKeyName) ~= "string" or type(newKeyName) ~= "string" then return false end
    if oldKeyName == "" or newKeyName == "" or oldKeyName == newKeyName then return false end
    if GetControlPanel(newKeyName) then return false end

    MySQL.query('UPDATE `tgiann_lib_player_ownable` SET `keyName` = ? WHERE `keyName` = ?', { newKeyName, oldKeyName })
    MySQL.query('UPDATE `tgiann_lib_player_ownable_employee` SET `keyName` = ? WHERE `keyName` = ?', { newKeyName, oldKeyName })
    MySQL.query('UPDATE `tgiann_lib_player_ownable_purchases` SET `keyName` = ? WHERE `keyName` = ?', { newKeyName, oldKeyName })

    local Panel = GetControlPanel(oldKeyName)
    if not Panel then return true end

    -- the owner and the employees drop the old name first, then get the business back under the new one
    local staff = {}
    for i = 1, #(Panel.employeeList or {}) do staff[i] = Panel.employeeList[i].citizenId end
    if Panel.isBought then
        Panel:UpdateOwnerClient("remove")
        for i = 1, #staff do Panel:UpdateEmployeeClient(staff[i], "remove") end
    end
    TriggerClientEvent("tgiann-lib:company:updateBoughtState", -1, oldKeyName, false)

    -- the job index points at the old keyName, and IndexOwnableJob compares against the panel's current one: clear it here
    local jobName = Panel.changeJob and Panel.changeJob.name
    if jobName and ownableByJob[jobName] == oldKeyName then ownableByJob[jobName] = nil end
    controlPanels[oldKeyName] = nil
    Panel.keyName = newKeyName
    controlPanels[newKeyName] = Panel
    IndexOwnableJob(Panel)
    BroadcastOwnableBuyState(Panel)

    if Panel.isBought then
        TriggerClientEvent("tgiann-lib:company:updateBoughtState", -1, newKeyName, true)
        Panel:UpdateOwnerClient("add")
        for i = 1, #staff do Panel:UpdateEmployeeClient(staff[i], "add") end
    end
    return true
end)

Export('UpdateControlPanelData', function(keyName, dataKey, dataValue)
    if override.active then return override.server.updateControlPanelData(keyName, dataKey, dataValue) end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    local data = {}
    if type(dataKey) == "table" then data = dataKey else data[dataKey] = dataValue end
    Panel:UpdateData(data)
    NotifyOwnableChanged(Panel, "businessUpdated", Panel.isBought and { Panel.owner } or {}, { owner = Panel.isBought and Panel.owner or nil })
end)

-- the script of a business stopped: no NPC works there until it gives the business again (CreateControlPanel)
AddEventHandler("onResourceStop", function(resource)
    for _, panel in pairs(controlPanels) do
        if panel.ownerResource == resource and panel.npcWorkspot then
            panel.npcWorkspot = false
            NotifyOwnableChanged(panel, "businessUpdated", panel.isBought and { panel.owner } or {}, { owner = panel.isBought and panel.owner or nil })
        end
    end
end)

Export('ControlPanelAddMoney', ControlPanelAddMoney)
Export('GetControlPanelDataForPlayer', GetControlPanelDataForPlayer)
Export('GetPlayerControlPanelKeyNames', GetPlayerControlPanelKeyNames)
Export('ControlPanelGetMoney', ControlPanelGetMoney)
Export('ControlPanelBalance', ControlPanelBalance)
Export('ControlPanelRemoveMoney', ControlPanelRemoveMoney)
Export('ControlPanelPayRent', ControlPanelPayRent)
Export('ControlPanelBuy', ControlPanelBuy)

---Rent period a player gets on buy / pay rent (businessRentPeriod hook). src is optional.
---@param keyName string
---@param citizenId string
---@param src? number
---@return { multiplier: number, days: number, label?: string }?
Export('GetOwnableRentPeriod', function(keyName, citizenId, src)
    if override.active then return end
    local Panel = GetControlPanel(keyName)
    if not Panel then return end
    if not src then
        local xPlayer = tgiLib.getPlayerById(citizenId)
        src = xPlayer and tgiLib.getSource(xPlayer) or nil
    end
    return Panel:GetRentPeriodForPlayer(src, citizenId)
end)
Export('ControlPanelSellBack', SellBack)
-- Owner at src hires ("add") or fires ("remove") the player with that citizen id, for scripts with their own panel
Export('ControlPanelEmployeeAction', function(src, keyName, action, citizenId)
    if override.active then return false end
    if action ~= "add" and action ~= "remove" then return false end
    return EmployeeAction(src, action, citizenId, keyName)
end)
Export('IsPlayerInOwnableForJob', IsPlayerInOwnableForJob)
-- Admin / script grant and removal of an owner or employee, no owner check (see AddOwnableMember)
Export('AddOwnableMember', function(keyName, citizenId, role)
    if override.active then return false end
    return AddOwnableMember(keyName, citizenId, role)
end)
Export('RemoveOwnableMember', function(keyName, citizenId)
    if override.active then return false end
    return RemoveOwnableMember(keyName, citizenId)
end)
Export('GetBusinessPurchases', function(citizenId)
    if override.active then return override.server.getBusinessPurchases(citizenId) end
    return MySQL.query.await(
        "SELECT id, citizenId, keyName, price, priceType, purchasedAt FROM tgiann_lib_player_ownable_purchases WHERE citizenId = ? ORDER BY purchasedAt DESC LIMIT 100",
        { citizenId }
    ) or {}
end)

if not override.active then
    lib.addCommand(configCore.commands.removeOwnableLocation.name, {
        help = t(configCore.commands.removeOwnableLocation.help),
        params = {
            {
                name = 'keyName',
                type = 'string',
                help = t("COMPANY_COMMAND_REMOVE_COMMAND_PARAM_DESC"),
            },
        },
        restricted = configCore.commands.removeOwnableLocation.perm
    }, function(source, args)
        local Panel = GetControlPanel(args.keyName)
        if not Panel then
            return Notify(source, "COMPANY_COMMAND_REMOVE_COMMAND_NOT_FOUND", "error")
        end
        if not CanRemoveBusiness(Panel, source) then
            return Notify(source, "COMPANY_COMMAND_BLOCKED_BY_HOOK", "error")
        end
        Panel:Delete("LOG_COMPANY_REMOVED")
        Notify(source, "COMPANY_COMMAND_REMOVE_COMMAND_SUCCESS", "success", nil, args.keyName)
    end)

    -- Grants a business to a player without a purchase: the counterpart of removeOwnableLocation.
    -- The only way in when the panel has canBuy = false
    lib.addCommand(configCore.commands.addOwnableLocation.name, {
        help = t(configCore.commands.addOwnableLocation.help),
        params = {
            {
                name = 'keyName',
                type = 'string',
                help = t("COMPANY_COMMAND_REMOVE_COMMAND_PARAM_DESC"),
            },
            {
                name = 'playerId',
                type = 'playerId',
                help = t("COMPANY_COMMAND_ADD_PLAYER_PARAM_DESC"),
            },
            {
                name = 'role',
                type = 'string',
                help = t("COMPANY_COMMAND_ADD_ROLE_PARAM_DESC"),
                optional = true,
            },
        },
        restricted = configCore.commands.addOwnableLocation.perm
    }, function(source, args)
        local target = tgiLib.getFrameworkPlayer(args.playerId)
        if not target then
            return Notify(source, "COMPANY_COMMAND_ADD_PLAYER_NOT_FOUND", "error")
        end

        local added, failReason = AddOwnableMember(args.keyName, tgiLib.getCid(target), (args.role or "owner"):lower(), source)
        if not added then
            return Notify(source, ADD_MEMBER_FAIL_LANG[failReason] or "COMPANY_COMMAND_ADD_FAILED", "error")
        end
        Notify(source, "COMPANY_COMMAND_ADD_COMMAND_SUCCESS", "success", nil, args.keyName)
    end)

    MySQL.ready(function()
        -- after the rename, or it would make empty tgiann_lib_* tables next to the v4 ones
        if not WaitLibTablesRenamed() then return tablesReady:resolve(false) end
        local ok, err = pcall(CreateDatabaseTable, "sql.sql")
        if not ok then print(("^1[tgiann-lib] database: %s^0"):format(err)) end
        tablesReady:resolve(true)
    end)

    tgiLib.RegisterJobChangeHandler(OnFrameworkJobChange)
end
