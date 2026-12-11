-- Event hooks for the player ownable system, same idea as the inventory hooks:
-- another resource registers a callback per event, returning false cancels the action.
--
--   exports["tgiann-lib"]:RegisterOwnableHook("businessBuy", function(payload)
--       print(json.encode(payload))
--       if payload.price > 1000000 then return false end -- cancels the purchase
--   end, { keyFilter = { mechanic_lsc = true } })
--
-- Events and their payloads (every payload carries keyName, businessName and source):
--   businessBuy          { keyName, businessName, source, citizenId, price, priceType }
--   businessSellBack     { keyName, businessName, source, citizenId, money }
--   businessTransferRequest { keyName, businessName, source, fromCitizenId, toCitizenId, price, priceType, rentMultiplier }
--                        (source = the owner sending the offer; cancelling here stops the offer before the target sees it)
--   businessTransfer     { keyName, businessName, source, fromCitizenId, toCitizenId, price, priceType, rentMultiplier }
--                        (source = the target accepting the offer)
--   businessHireEmployee { keyName, businessName, source, ownerCitizenId, citizenId }
--   businessFireEmployee { keyName, businessName, source, ownerCitizenId, citizenId }
--   businessPayRent      { keyName, businessName, source, citizenId, rentMoney, priceType }
--   businessWithdraw     { keyName, businessName, source, citizenId, amount }
--   businessAddMoney     { keyName, businessName, citizenId = owner, amount, resource }   (ControlPanelAddMoney export)
--   businessRemoveMoney  { keyName, businessName, citizenId = owner, amount, resource }   (ControlPanelRemoveMoney export)
--   businessRemove       { keyName, businessName, source?, citizenIds, isBought, resource?, admin }
--                        (removeOwnableLocation command and DeleteControlPanel export; cancelling keeps the business)
--
-- Admin grants (addOwnableLocation command, AddOwnableMember / RemoveOwnableMember exports) run the same
-- pre hooks as the player paths with price = 0, priceType = "admin" and admin = true in the payload:
-- businessBuy, businessTransfer, businessHireEmployee, businessFireEmployee; removing the boss of a business
-- with employees is a businessTransfer to toCitizenId = "0", removing the last member is businessRemove.
-- Export calls carry resource (the calling resource) and no source.
-- Framework job sync (a job change coming from the framework) does not run pre hooks, only the post hooks below.
--
-- Post hooks run after the change was written, their return value is ignored (nothing to cancel).
-- They also fire for changes the pre hooks never see: admin commands, framework job sync, rent expiry,
-- exports (ControlPanelAddMoney / RemoveMoney). Every payload carries keyName, businessName and
-- citizenIds (everyone affected; "0" is the NO_OWNER placeholder of a staff-only business):
--   businessBought           { citizenIds = { owner }, owner }
--   businessOwnerChanged     { citizenIds = { previousOwner, owner }, previousOwner, owner }
--   businessEmployeeAdded    { citizenIds = { employee }, citizenId, owner }
--   businessEmployeeRemoved  { citizenIds = { employee }, citizenId, owner }
--   businessClosed           { citizenIds = { owner, ...employees }, reason = "sellBack" | "expired" | "removed" | "closed", owner?, paidOut }
--                        (paidOut = money of the safe paid into the owner's bank account, 0 when it was empty or could not be paid)
--   businessRentPaid         { citizenIds = { owner }, citizenId, rentMoney, priceType, rentTime, canRentTime, lastRentTime }
--   businessBalanceChanged   { citizenIds = { owner }, owner, delta, money, resource, withdrawnBy? }   (income from scripts, withdraw, RemoveMoney)
--                        (resource = the resource that called ControlPanelAddMoney / RemoveMoney, "tgiann-lib" for core's own
--                        moves; withdrawnBy = citizenid of the owner emptying the safe from the boss menu)
--   businessMoneyWithdrawn   { citizenIds = { owner }, citizenId, source, amount }
--   businessTransferDeclined { citizenIds = { from, to }, fromCitizenId, toCitizenId, price, priceType }
--   businessUpdated          { citizenIds = { owner } (empty while nobody bought it), owner? }
--                        (its script called CreateControlPanel again or UpdateControlPanelData: it started again or
--                        changed the business; read the business with GetControlPanelData)
--
-- Query hooks: the action never gets cancelled, the hook returns a table that is
-- merged into the result (every hook's table is merged, later hooks override keys).
--   businessRentPeriod   { keyName, businessName, source, citizenId, rentPeriodDay, priceType }
--       return { multiplier?: number, label?: string }
--       multiplier scales the rent period the player gets on buy / pay rent
--       (multipliers of several hooks are multiplied together), label is shown
--       next to the rent period in the boss menu.
--
--   exports["tgiann-lib"]:RegisterOwnableHook("businessRentPeriod", function(payload)
--       if hasSubscription(payload.citizenId) then
--           return { multiplier = 2, label = "Subscriber bonus: 2x rent period" }
--       end
--   end)


---@param event string
---@param payload table
---@return boolean continue false when a hook cancelled the action
---@return table result merged table responses of the hooks (query hooks)
function TriggerOwnableHooks(event, payload)
    return OwnableHooks:trigger(event, payload)
end

---@param event string
---@param cb fun(payload: table): boolean? return false to cancel the action
---@param options? { keyFilter?: table<string, boolean>, print?: boolean }
---@return number hookId
Export("RegisterOwnableHook", function(event, cb, options)
    return OwnableHooks:register(GetInvokingResource() or "tgiann-lib", event, cb, options)
end)

AddEventHandler("onResourceStop", function(resource)
    OwnableHooks:remove(resource)
end)

---@param id? number removes one hook of the calling resource, or all of them
Export("RemoveOwnableHooks", function(id)
    OwnableHooks:remove(GetInvokingResource() or "tgiann-lib", id)
end)
