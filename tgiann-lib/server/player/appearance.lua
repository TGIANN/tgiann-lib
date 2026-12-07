-- server: a character's saved look on every framework and clothing script

---@param raw any
---@return table
local function decode(raw)
    if type(raw) == "table" then return raw end
    local value = type(raw) == "string" and json.decode(raw) or nil
    return type(value) == "table" and value or {}
end

local MALE = joaat("mp_m_freemode_01")

---The saved look of a character by citizenid, online or not: tgiann-clothing, illenium-appearance, rcore_clothing,
---ai-core's appearance layer, qb-clothing / crm-appearance (playerskins), else ESX's users.skin. The male freemode
---model and an empty skin when nothing is saved. Waits.
---@param citizenId string
---@return { model: integer|string, skin: table }
function tgiLib.GetCharacterAppearance(citizenId)
    if GetResourceState("tgiann-clothing") ~= "missing" then
        local row = MySQL.single.await("SELECT `skin`, `model` FROM `tgiann_skin` WHERE `citizenid` = ? LIMIT 1", { citizenId })
        if row and row.model and row.skin then return { model = row.model, skin = decode(row.skin) } end
        return { model = MALE, skin = {} }
    end
    if GetResourceState("illenium-appearance") ~= "missing" then
        local row = MySQL.single.await("SELECT `skin` FROM `playerskins` WHERE `citizenid` = ? AND `active` = 1 LIMIT 1", { citizenId })
        local skin = decode(row and row.skin)
        return { model = skin.model and joaat(skin.model) or MALE, skin = skin }
    end
    if IsResourceStarted("rcore_clothing") then
        local skin = exports.rcore_clothing:getSkinByIdentifier(citizenId)
        if skin then return { model = skin.ped_model, skin = skin.skin } end
        return { model = MALE, skin = {} }
    end
    if config.framework == "aicore" then
        local look = AiLib.appearance.get(tonumber(citizenId))
        return { model = look and look.model or MALE, skin = look and look.data or {} }
    end
    if config.framework == "qb" then
        local row = MySQL.single.await("SELECT `skin`, `model` FROM `playerskins` WHERE `citizenid` = ? AND `active` = 1 LIMIT 1", { citizenId })
        return { model = row and row.model or MALE, skin = decode(row and row.skin) }
    end
    local row = MySQL.single.await("SELECT `skin`, `sex` FROM `users` WHERE `identifier` = ? LIMIT 1", { citizenId })
    return { model = (not row or row.sex == "m") and MALE or joaat("mp_f_freemode_01"), skin = decode(row and row.skin) }
end
