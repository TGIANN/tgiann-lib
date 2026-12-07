---Whether a job / gang name and grade pass a filter: a name, a list of names, or { [name] = true | min grade | grades }
---@param table string|string[]|table<string, boolean|integer|integer[]>
---@param name string
---@param grade number
---@return boolean
tgiLib.HasJobOrGangGrade = function(table, name, grade)
    -- a string: the name itself
    if type(table) == "string" then
        return table == name
    end

    -- a list: one of the names
    if lib.array.isArray(table) then
        return lib.array.includes(table, name)
    end

    -- a map: the name is a key
    local tableData = table[name]
    if not tableData then return false end
    if tableData == true then return true end

    -- a number: the lowest grade
    if type(tableData) == "number" then
        return grade >= tableData
    end

    -- a list: the allowed grades
    if type(tableData) == "table" then
        return lib.table.contains(tableData, grade)
    end

    return false
end
