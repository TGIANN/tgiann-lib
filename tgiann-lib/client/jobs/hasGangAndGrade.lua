---@return boolean
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.HasGangAndGrade = function(table)
    local gangData = tgiLib.GetGangData()
    return tgiLib.HasJobOrGangGrade(table, gangData.name, gangData.grade)
end
