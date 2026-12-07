-- client: the job of a character without one

local unemployed

---ai-core's panel setting (read once from the server), else configCore.unemployedJob
---@return { name: string, grade: integer }
function tgiLib.GetUnemployedJob()
    if config.framework ~= "aicore" then return { name = configCore.unemployedJob.name, grade = configCore.unemployedJob.grade or 0 } end
    unemployed = unemployed or lib.callback.await("tgiann-lib:server:unemployedJob", false)
    return unemployed
end
