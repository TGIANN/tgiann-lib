---Whether the database is reachable and is MariaDB (always true when config.autoCreateDatabase is off)
---@return boolean ok
---@return string message
function DatabaseHasConnected()
    if not config.autoCreateDatabase then
        return true, "Auto create database is disabled"
    end

    local database = MySQL.scalar.await("SELECT DATABASE()")
    if not database then
        return false, "Failed to get database name"
    end

    local databaseVersion = MySQL.scalar.await("SELECT VERSION()") or ""
    if not databaseVersion:find("MariaDB") then
        return false, "Database is not MariaDB"
    end

    return true, "Database Connected"
end

-- Messages go through ox_lib's lib.print: a resource that imports this file loads @ox_lib/init.lua before it
---@param msg string
local function sendSuccessMsg(msg)
    lib.print.info(("[DATABASE CREATOR] %s - Please Restart Your Server"):format(msg))
end

---@param msg string
---@return string
local function getErrorMsg(msg)
    return ("[DATABASE CREATOR] %s - The database was not created automatically. Set the config.autoCreateDatabase setting to false in the config.")
        :format(msg)
end

---@param tableName string
---@return boolean
local function isDatabaseTableExist(tableName)
    local result = MySQL.scalar.await(
        "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = ?",
        { tableName })
    return result and result > 0
end

---@param tableName string
---@param columnName string
---@return boolean
local function isDatabaseTableCollumnExist(tableName, columnName)
    local result = MySQL.scalar.await(
        "SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?",
        { tableName, columnName })
    return result and result > 0
end

---The text with everything inside quotes ('...', "...", `...`, a \' escape included) turned into spaces, same length:
---searching it finds parens, commas, comments and keywords of the sql only, at the same positions as in the text
---@param text string
---@return string
local function maskQuoted(text)
    local out, quote, escaped = {}, nil, false
    for i = 1, #text do
        local char = text:sub(i, i)
        if quote then
            if escaped then
                escaped = false
            elseif char == "\\" then
                escaped = true
            elseif char == quote then
                quote = nil
                out[i] = char
                goto continue
            end
            out[i] = " "
        else
            if char == "'" or char == '"' or char == "`" then quote = char end
            out[i] = char
        end
        ::continue::
    end
    return table.concat(out)
end

---Column details (name, type, length, null, autoIncrement, default) of one column line of a CREATE TABLE
---@param columnDef string
---@return table
local function parseColumnDefinition(columnDef)
    local column = {}

    -- Extract column name
    column.name = columnDef:match("`?([%w_]+)`?")
    assert(column.name, getErrorMsg("Failed to parse column name from definition: " .. columnDef))

    -- Extract data type part (everything after column name)
    local dataTypePart = columnDef:match("`?[%w_]+`?%s+(.+)")
    assert(dataTypePart, getErrorMsg("Could not extract data type part from: " .. columnDef))

    -- the type is the first word; its arguments follow it: varchar(255), decimal(5,2). Words later on the line (a
    -- CHECK (json_valid(...)), a COMMENT) are not the type
    column.type = dataTypePart:match("^(%w+)")
    column.length = dataTypePart:match("^%w+%s*%(%s*(%d+)")
    column.precision, column.scale = dataTypePart:match("^%w+%s*%(%s*(%d+)%s*,%s*(%d+)%s*%)")
    -- ADD / MODIFY write the line as the sql file has it, so nothing the parser does not compare (scale, UNSIGNED,
    -- COLLATE, ON UPDATE, CHECK) is lost
    column.definition = dataTypePart

    -- Check constraints
    column.null = not dataTypePart:upper():find("NOT NULL")
    column.autoIncrement = dataTypePart:upper():find("AUTO_INCREMENT") ~= nil
    -- a quoted default is the whole quoted text ('a (b), c', 'it\'s'), otherwise the word after DEFAULT
    local masked = maskQuoted(dataTypePart)
    local _, defaultEnd = masked:upper():find("%f[%w]DEFAULT%s+")
    if defaultEnd then
        local first = dataTypePart:sub(defaultEnd + 1, defaultEnd + 1)
        local close = (first == "'" or first == '"') and masked:find(first, defaultEnd + 2, true)
        column.default = close and dataTypePart:sub(defaultEnd + 1, close) or dataTypePart:match("^[^%s,]+", defaultEnd + 1)
    end

    return column
end

---The column as the database has it, in parseColumnDefinition's shape
---@param tableName string
---@param columnName string
---@return table?
local function getDatabaseColumnInfo(tableName, columnName)
    local query = [[
        SELECT
            COLUMN_NAME,
            DATA_TYPE,
            CHARACTER_MAXIMUM_LENGTH,
            NUMERIC_PRECISION,
            NUMERIC_SCALE,
            IS_NULLABLE,
            COLUMN_DEFAULT,
            EXTRA
        FROM information_schema.columns
        WHERE table_schema = DATABASE()
        AND table_name = ?
        AND column_name = ?
    ]]

    local result = MySQL.single.await(query, { tableName, columnName })
    if not result then
        return nil
    end

    return {
        name = result.COLUMN_NAME,
        type = result.DATA_TYPE:upper(),
        length = result.CHARACTER_MAXIMUM_LENGTH,
        precision = result.NUMERIC_PRECISION,
        scale = result.NUMERIC_SCALE,
        null = result.IS_NULLABLE == "YES",
        default = result.COLUMN_DEFAULT,
        autoIncrement = result.EXTRA:find("auto_increment") ~= nil
    }
end

---A column line without its inline PRIMARY KEY / UNIQUE (KEY): MODIFY must not add a second key to the column
---@param definition string
---@return string
local function withoutKeys(definition)
    for _, word in ipairs({ "%s+PRIMARY%s+KEY", "%s+UNIQUE%s+KEY", "%s+UNIQUE" }) do
        local from, to = maskQuoted(definition):upper():find(word .. "%f[%W]")
        if from then definition = definition:sub(1, from - 1) .. definition:sub(to + 1) end
    end
    return definition
end

---Whether the column of the sql file and the database's column are the same
---@param sqlColumn table?
---@param dbColumn table?
---@return boolean
local function compareColumns(sqlColumn, dbColumn)
    if not sqlColumn or not dbColumn then
        return false
    end

    -- Normalize types for comparison
    ---@param type string
    ---@return string
    local function normalizeType(type)
        type = type:upper()
        if type == "INT" then
            return "INT"
        elseif type == "INTEGER" then
            return "INT"
        elseif type == "TINYINT" then
            return "TINYINT"
        elseif type == "SMALLINT" then
            return "SMALLINT"
        elseif type == "MEDIUMINT" then
            return "MEDIUMINT"
        elseif type == "BIGINT" then
            return "BIGINT"
        elseif type == "VARCHAR" then
            return "VARCHAR"
        elseif type == "CHAR" then
            return "CHAR"
        elseif type == "TEXT" then
            return "TEXT"
        elseif type == "LONGTEXT" then
            return "LONGTEXT"
        elseif type == "MEDIUMTEXT" then
            return "MEDIUMTEXT"
        elseif type == "TINYTEXT" then
            return "TINYTEXT"
        end
        return type
    end

    local sqlType = normalizeType(sqlColumn.type)
    local dbType = normalizeType(dbColumn.type)

    -- Type mismatch
    if sqlType ~= dbType then
        return false
    end

    -- Length mismatch for varchar/char types
    if (sqlType == "VARCHAR" or sqlType == "CHAR") and sqlColumn.length then
        if tonumber(sqlColumn.length) ~= tonumber(dbColumn.length) then
            return false
        end
    end

    -- Precision / scale mismatch for decimal types
    if sqlType == "DECIMAL" and sqlColumn.precision then
        if tonumber(sqlColumn.precision) ~= tonumber(dbColumn.precision) or tonumber(sqlColumn.scale) ~= tonumber(dbColumn.scale) then
            return false
        end
    end

    -- Null constraint mismatch
    if sqlColumn.null ~= dbColumn.null then
        return false
    end

    -- Auto increment mismatch
    if sqlColumn.autoIncrement ~= dbColumn.autoIncrement then
        return false
    end

    -- Default value mismatch
    ---@param default any
    ---@return string?
    local function normalizeDefault(default)
        if default == nil then
            return nil
        end
        default = tostring(default)
        -- a quoted default is compared by its text ('0' of an INT is 0): the sql file escapes a quote as \' or '',
        -- MariaDB reports it as ''
        local quoted = default:match("^'(.*)'$") or default:match('^"(.*)"$')
        if quoted then
            return (quoted:gsub("\\(.)", "%1"):gsub("''", "'"):gsub('""', '"'))
        end
        if default:upper() == "NULL" then
            return nil
        end
        -- MariaDB reports CURRENT_TIMESTAMP as current_timestamp()
        if default:lower():match("^current_timestamp%(?%)?$") then
            return "current_timestamp()"
        end
        return default
    end

    local sqlDefault, dbDefault = normalizeDefault(sqlColumn.default), normalizeDefault(dbColumn.default)
    -- numbers by value: MariaDB reports DEFAULT 0 of a decimal(5,2) as 0.00
    if tonumber(sqlDefault) and tonumber(dbDefault) then
        if tonumber(sqlDefault) ~= tonumber(dbDefault) then return false end
    elseif sqlDefault ~= dbDefault then
        return false
    end

    return true
end

---Tables a CREATE TABLE statement references through foreign keys
---@param statement string
---@return table<string, true>
local function extractForeignKeyReferences(statement)
    local references = {}
    for ref in statement:gmatch("REFERENCES%s+`?([%w_]+)`?") do
        references[ref] = true
    end
    return references
end

---Tables in creation order: a referenced table comes before the table that references it
---@param statementsWithInfo table<string, table>
---@return table[]
local function sortTablesByDependencies(statementsWithInfo)
    local sorted = {}
    local visited = {}
    local visiting = {}

    ---@param name string
    ---@return boolean
    local function visit(name)
        if visited[name] then return true end
        if visiting[name] then return true end -- circular dependency, just continue

        visiting[name] = true

        local info = statementsWithInfo[name]
        if info and info.references then
            for refTable in pairs(info.references) do
                if statementsWithInfo[refTable] then
                    visit(refTable)
                end
            end
        end

        visiting[name] = nil
        visited[name] = true

        if info then
            sorted[#sorted + 1] = info
        end

        return true
    end

    for name in pairs(statementsWithInfo) do
        visit(name)
    end

    return sorted
end

---`KEY` / `UNIQUE KEY` line of a CREATE TABLE: name, unique flag and its column list ("a,b", prefix lengths dropped)
---@param definition string
---@return { name: string, unique: boolean, columns: string, definition: string }?
local function parseIndexDefinition(definition)
    local name = definition:match("KEY%s+`?([%w_]+)`?%s*%(")
    local inner = definition:match("%((.*)%)")
    if not name or not inner then return nil end
    local columns = {}
    for part in inner:gmatch("[^,]+") do
        local column = part:match("`?([%w_]+)`?")
        if column then columns[#columns + 1] = column:lower() end
    end
    return {
        name = name,
        unique = definition:upper():find("^UNIQUE") ~= nil,
        columns = table.concat(columns, ","),
        definition = definition,
    }
end

---Indexes a table already has, by name and by column list (PRIMARY included)
---@param tableName string
---@return table<string, true> names
---@return table<string, true> columnSets
local function getDatabaseIndexes(tableName)
    local rows = MySQL.query.await(
        "SELECT index_name AS indexName, column_name AS columnName FROM information_schema.statistics WHERE table_schema = DATABASE() AND table_name = ? ORDER BY index_name, seq_in_index",
        { tableName }) or {}
    local byName = {}
    for i = 1, #rows do
        local name = rows[i].indexName:lower()
        byName[name] = byName[name] or {}
        byName[name][#byName[name] + 1] = rows[i].columnName:lower()
    end
    local names, columnSets = {}, {}
    for name, columns in pairs(byName) do
        names[name] = true
        columnSets[table.concat(columns, ",")] = true
    end
    return names, columnSets
end

---Table name, columns and indexes of a CREATE TABLE statement
---@param statement string
---@return table?
local function parseCreateTableStatement(statement)
    local tableName = statement:match("CREATE TABLE IF NOT EXISTS%s+`?([%w_]+)`?")
    if not tableName then
        return nil
    end

    local tbl = {
        name = tableName,
        columns = {},
        primaryKey = nil,
        indexes = {},
        references = extractForeignKeyReferences(statement)
    }

    -- the column section: from the first "(" to the ")" that closes it (table options after it, ENGINE or none, do not
    -- matter)
    local startPos = statement:find("%(")
    local endPos
    if startPos then
        -- parens and commas inside quotes ('a (b', `name`) are text
        local masked = maskQuoted(statement)
        local depth = 0
        for i = startPos, #masked do
            local char = masked:sub(i, i)
            if char == "(" then
                depth = depth + 1
            elseif char == ")" then
                depth = depth - 1
                if depth == 0 then
                    endPos = i
                    break
                end
            end
        end
    end
    if not startPos or not endPos then
        lib.print.warn(("[DATABASE CREATOR] Could not read the columns of table %s, its missing columns are not added"):format(tableName))
        return tbl
    end

    local columnsSection = statement:sub(startPos + 1, endPos - 1)

    -- split on the commas outside parentheses
    local columns = {}
    local start = 1
    local parenLevel = 0

    ---@param part string
    local function addColumn(part)
        local trimmed = part:match("^%s*(.-)%s*$")
        if trimmed ~= "" then columns[#columns + 1] = trimmed end
    end

    local maskedSection = maskQuoted(columnsSection)
    for i = 1, #maskedSection do
        local char = maskedSection:sub(i, i)
        if char == "(" then
            parenLevel = parenLevel + 1
        elseif char == ")" then
            parenLevel = parenLevel - 1
        elseif char == "," and parenLevel == 0 then
            addColumn(columnsSection:sub(start, i - 1))
            start = i + 1
        end
    end
    addColumn(columnsSection:sub(start))

    -- Parse each column
    for _, columnDef in ipairs(columns) do
        local upperDef = columnDef:upper()
        if upperDef:find("PRIMARY KEY") then
            tbl.primaryKey = columnDef:match("PRIMARY KEY%s*%(`?([%w_]+)`?%)")
        elseif upperDef:find("UNIQUE KEY") or upperDef:find("^KEY") then
            tbl.indexes[#tbl.indexes + 1] = parseIndexDefinition(columnDef)
        elseif upperDef:find("^CONSTRAINT") or upperDef:find("^FOREIGN KEY") then
            -- Skip constraints and foreign keys
        else
            local column = parseColumnDefinition(columnDef)
            assert(column, getErrorMsg("Failed to parse column definition: " .. columnDef))

            tbl.columns[column.name] = column
        end
    end

    return tbl
end

---Creates the tables of a resource's sql file and adds the columns and indexes an existing table lacks
---(config.autoCreateDatabase, MariaDB only)
---@param fileLocation string path of the sql file inside the calling resource
function CreateDatabaseTable(fileLocation)
    if not config.autoCreateDatabase then return end

    Wait(2000)

    local databaseConnected, errorMsg = DatabaseHasConnected()
    assert(databaseConnected, getErrorMsg(errorMsg))

    local file = LoadResourceFile(cache.resource, fileLocation)
    if not file then return end

    -- Clean the SQL file from MySQL dump comments
    file = file:gsub("/%*!%d+.-%;", "")
    file = file:gsub("/%*.-%*/", "")

    local statementsWithInfo = {}
    local alterStatements = {}
    ---@type string[] lines of the statement being read
    local statementLines = {}

    -- Better SQL parsing - preserve formatting better
    for rawLine in file:gmatch("[^\r\n]+") do
        -- a comment at the end of a line (`-- note`, `# note`) is no sql; a "--" or "#" inside quotes is text
        local masked = maskQuoted(rawLine)
        local commentAt = masked:find("%-%-%s") or masked:find("%-%-$") or masked:find("#")
        local line = (commentAt and rawLine:sub(1, commentAt - 1) or rawLine):match("^%s*(.-)%s*$") -- trim
        if line ~= "" and not line:match("^%-%-") and not line:match("^/%*") then
            statementLines[#statementLines + 1] = line
            if line:match(";%s*$") then
                local currentStatement = table.concat(statementLines, "\n"):gsub(";%s*$", "")
                statementLines = {}
                if currentStatement:match("CREATE TABLE") then
                    local tableInfo = parseCreateTableStatement(currentStatement)
                    if tableInfo then
                        tableInfo.statement = currentStatement
                        statementsWithInfo[tableInfo.name] = tableInfo
                    end
                elseif currentStatement:match("^ALTER%s+TABLE") then
                    -- Standalone ALTER statements (columns on framework tables the script does not own)
                    alterStatements[#alterStatements + 1] = currentStatement
                end
            end
        end
    end

    -- Sort tables by foreign key dependencies
    local sortedTables = sortTablesByDependencies(statementsWithInfo)

    for _, tableInfo in ipairs(sortedTables) do
        local statement = tableInfo.statement

        if isDatabaseTableExist(tableInfo.name) then
            -- Table exists, check columns
            for columnName, sqlColumn in pairs(tableInfo.columns) do
                if isDatabaseTableCollumnExist(tableInfo.name, columnName) then
                    -- Column exists, check if it matches
                    local dbColumn = getDatabaseColumnInfo(tableInfo.name, columnName)
                    if not compareColumns(sqlColumn, dbColumn) then
                        -- Construct ALTER TABLE statement
                        local alterStatement = string.format("ALTER TABLE `%s` MODIFY COLUMN `%s`", tableInfo.name,
                            columnName)

                        alterStatement = alterStatement .. " " .. withoutKeys(sqlColumn.definition)

                        local success, err = pcall(function()
                            MySQL.query.await(alterStatement)
                        end)
                        assert(success,
                            getErrorMsg("Failed to update column: " ..
                                columnName .. " in table: " .. tableInfo.name .. " Error: " .. tostring(err)))
                        sendSuccessMsg("Updated column " .. columnName .. " in table " .. tableInfo.name)
                    end
                else
                    local alterStatement = string.format("ALTER TABLE `%s` ADD COLUMN `%s`", tableInfo.name, columnName)

                    local columnDef = sqlColumn.definition
                    -- an AUTO_INCREMENT column must be a key in the same statement (error 1075 otherwise)
                    if sqlColumn.autoIncrement then
                        columnDef = withoutKeys(columnDef) .. (tableInfo.primaryKey == columnName and " PRIMARY KEY" or " UNIQUE KEY")
                    end

                    alterStatement = alterStatement .. " " .. columnDef

                    local success, err = pcall(function()
                        MySQL.query.await(alterStatement)
                    end)
                    assert(success,
                        getErrorMsg("Failed to add column: " ..
                            columnName .. " to table: " .. tableInfo.name .. " Error: " .. tostring(err)))

                    sendSuccessMsg("Added column " .. columnName .. " to table " .. tableInfo.name)
                end
            end

            -- Primary key drift: tables created by older sql files may miss the primary key,
            -- which silently breaks INSERT ... ON DUPLICATE KEY UPDATE (every save inserts a new row)
            if tableInfo.primaryKey then
                local hasPrimaryKey = MySQL.scalar.await(
                    "SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = ? AND constraint_type = 'PRIMARY KEY'",
                    { tableInfo.name })
                if not hasPrimaryKey or hasPrimaryKey == 0 then
                    local addKeyStatement = string.format("ADD PRIMARY KEY (`%s`)", tableInfo.primaryKey)
                    local success = pcall(function()
                        MySQL.query.await(string.format("ALTER TABLE `%s` %s", tableInfo.name, addKeyStatement))
                    end)
                    if not success then
                        -- duplicate rows block the key; MariaDB's ALTER IGNORE drops the duplicates (keeps the first row)
                        local ignoreSuccess, err = pcall(function()
                            MySQL.query.await(string.format("ALTER IGNORE TABLE `%s` %s", tableInfo.name, addKeyStatement))
                        end)
                        assert(ignoreSuccess,
                            getErrorMsg("Failed to add primary key to table: " .. tableInfo.name .. " Error: " .. tostring(err)))
                    end
                    sendSuccessMsg("Added primary key to table " .. tableInfo.name)
                end
            end

            -- Indexes added to the sql file after the table was created. An index with the same name or the same
            -- columns counts as present. A UNIQUE key blocked by duplicate rows is not forced: a warning, and the
            -- next start tries again once the duplicates are gone.
            if #tableInfo.indexes > 0 then
                local names, columnSets = getDatabaseIndexes(tableInfo.name)
                for _, index in ipairs(tableInfo.indexes) do
                    if not names[index.name:lower()] and not columnSets[index.columns] then
                        local success, err = pcall(function()
                            MySQL.query.await(string.format("ALTER TABLE `%s` ADD %s", tableInfo.name, index.definition))
                        end)
                        if success then
                            sendSuccessMsg("Added index " .. index.name .. " to table " .. tableInfo.name)
                        else
                            lib.print.warn(("[DATABASE CREATOR] Could not add index %s to table %s%s: %s"):format(
                                index.name, tableInfo.name, index.unique and " (rows with the same value block a UNIQUE key)" or "", tostring(err)))
                        end
                    end
                end
            end
        else
            local success, err = pcall(function()
                MySQL.query.await(statement)
            end)

            assert(success, getErrorMsg("Failed to create table: " .. tableInfo.name .. " Error: " .. tostring(err)))
            sendSuccessMsg("Created table " .. tableInfo.name)
        end
    end

    -- ALTER TABLE ... ADD COLUMN statements: the column is added only when the target
    -- table exists and the column is still missing (idempotent on every restart)
    for i = 1, #alterStatements do
        local statement = alterStatements[i]
        local tableName = statement:match("ALTER%s+TABLE%s+`?([%w_]+)`?")
        local columnName = statement:match("ADD%s+COLUMN%s+`?([%w_]+)`?")
        if tableName and columnName and isDatabaseTableExist(tableName) and not isDatabaseTableCollumnExist(tableName, columnName) then
            local success, err = pcall(function()
                MySQL.query.await(statement)
            end)
            assert(success,
                getErrorMsg("Failed to add column: " .. columnName .. " to table: " .. tableName .. " Error: " .. tostring(err)))
            sendSuccessMsg("Added column " .. columnName .. " to table " .. tableName)
        end
    end
end
