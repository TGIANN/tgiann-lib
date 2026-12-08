-- tgiann-core (v4) kept its data in tgiann_core_* tables; v5 names them tgiann_lib_*. They are renamed once, on the
-- first start of tgiann-lib, before anything reads them or the table creator makes empty new ones. RENAME TABLE keeps
-- the rows, the indexes and the AUTO_INCREMENT, and the old names are gone afterwards.

local RENAMED = { "lang", "player_ownable", "player_ownable_purchases", "player_ownable_employee" }

local renamed = promise.new()

---@param msg string
local function fail(msg)
    print(("^1[tgiann-lib] database: %s^0"):format(msg))
end

local function renameTables()
    local names = {}
    for i = 1, #RENAMED do
        names[#names + 1] = "tgiann_core_" .. RENAMED[i]
        names[#names + 1] = "tgiann_lib_" .. RENAMED[i]
    end
    -- lower case: a server with lower_case_table_names reports them so
    local exists = {}
    local rows = MySQL.query.await("SELECT `TABLE_NAME` AS `name` FROM `information_schema`.`TABLES` WHERE `TABLE_SCHEMA` = DATABASE() AND `TABLE_NAME` IN (?)", { names }) or {}
    for i = 1, #rows do exists[rows[i].name:lower()] = true end

    local pairsToRename, emptyNew, mergeLang = {}, {}, false
    for i = 1, #RENAMED do
        local old, new = "tgiann_core_" .. RENAMED[i], "tgiann_lib_" .. RENAMED[i]
        if exists[old] then
            if not exists[new] then
                pairsToRename[#pairsToRename + 1] = ("`%s` TO `%s`"):format(old, new)
            elseif (MySQL.scalar.await(("SELECT COUNT(*) FROM `%s`"):format(new)) or 0) == 0 then
                -- an empty new table (made by hand from sql.sql): moved aside in the same statement, dropped after
                pairsToRename[#pairsToRename + 1] = ("`%s` TO `%s_v5empty`, `%s` TO `%s`"):format(new, new, old, new)
                emptyNew[#emptyNew + 1] = new .. "_v5empty"
            elseif RENAMED[i] == "lang" then
                mergeLang = true
            else
                fail(("both %s and %s have rows, nothing was moved: copy the rows you need into %s and drop %s"):format(old, new, new, old))
            end
        end
    end
    if #pairsToRename > 0 then
        -- one statement: every table is renamed, or none
        MySQL.query.await("RENAME TABLE " .. table.concat(pairsToRename, ", "))
        for i = 1, #emptyNew do MySQL.query.await(("DROP TABLE `%s`"):format(emptyNew[i])) end
        print(("^2[tgiann-lib] database: tgiann_core_* tables renamed to tgiann_lib_* (%d)^0"):format(#pairsToRename))
    end

    -- both language tables have rows: a choice per player, so the old rows are copied in (a player in both keeps the
    -- v5 choice). After the rename, so a failure here never stops the other tables. A tgiann-core still on the server
    -- writes into its table and would make it again, so the old table stays then
    if mergeLang then
        local added = MySQL.update.await("INSERT IGNORE INTO `tgiann_lib_lang` (`identifier`, `lang`) SELECT `identifier`, `lang` FROM `tgiann_core_lang`") or 0
        if GetResourceState("tgiann-core") == "missing" then MySQL.query.await("DROP TABLE `tgiann_core_lang`") end
        if added > 0 then print(("^2[tgiann-lib] database: %d language choice(s) copied from tgiann_core_lang to tgiann_lib_lang^0"):format(added)) end
    end
end

MySQL.ready(function()
    local ok, err = pcall(renameTables)
    if not ok then fail(("tgiann_core_* tables could not be renamed to tgiann_lib_*: %s"):format(err)) end
    renamed:resolve(ok)
end)

-- Blocks until the tgiann_core_* tables were renamed (or the rename failed); call it before reading a tgiann_lib_* table
-- at start.
function WaitLibTablesRenamed()
    return Citizen.Await(renamed)
end
