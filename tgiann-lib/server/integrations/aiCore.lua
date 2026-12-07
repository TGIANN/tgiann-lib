-- server: what only ai-core has (its ledger, stored characters by account, character deletion). Scripts reach ai-lib
-- through these, never through ai-lib in their own manifest. Off ai-core they answer nil / false / {}.

---@return boolean
local function aiCore() return config.framework == "aicore" end

---ai-core's ledger rows of an account (`{ rows = { amount, reason, balance, at, id, actor }[], next? }`). Waits.
---@param owner { source: integer, account: string }
---@param options { since?: integer, before?: integer, limit?: integer }
---@return table
function tgiLib.GetMoneyHistory(owner, options)
    if not aiCore() then return { rows = {} } end
    return AiLib.money.history(owner, options) or { rows = {} }
end

---A stored ai-core character (info, money, jobs, gangs, metadata), loaded or not; nil when unknown. Waits.
---@param citizenId string|integer
---@return table|nil
function tgiLib.GetStoredCharacter(citizenId)
    if not aiCore() then return nil end
    return AiLib.characters.get(tonumber(citizenId))
end

---The ai-core characters of an account id or license. Waits.
---@param user integer|string|nil
---@return table[]
function tgiLib.GetCharactersOfUser(user)
    if not aiCore() or not user then return {} end
    return AiLib.characters.ofUser(user) or {}
end

---Deletes an ai-core character for good (`src` = who asked, for the log). Waits.
---@param citizenId string|integer
---@param src? integer
---@return { ok: boolean, error?: string }
function tgiLib.DeleteCharacter(citizenId, src)
    if not aiCore() then return { ok = false } end
    return AiLib.characters.remove(tonumber(citizenId), src)
end

