local unknownGang = {
    name = "unknown",
    label = "Unknown",
    grade = 0,
    gradeLabel = "Unknown",
}

---@return GangData
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.GetGangData = function()
    if config.framework == "aicore" then
        if not PlayerData then PlayerData = GetPlayerData() end
        return AiCoreClient.GangData() or unknownGang
    end
    if config.framework ~= "qb" then return unknownGang end

    local playerJobData = PlayerData?.gang
    if not playerJobData then PlayerData = GetPlayerData() end
    if not playerJobData then return unknownGang end

    local playerGangName = PlayerData.gang.name
    local playerGangGrade = tonumber(PlayerData.gang.grade.level) --[[@as number]]

    return {
        name = playerGangName,
        label = PlayerData.gang.label,
        grade = playerGangGrade,
        gradeLabel = PlayerData.gang.grade.name,
    }
end
