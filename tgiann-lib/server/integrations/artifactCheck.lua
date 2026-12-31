---Prints a warning when the server's FXServer build is older than the one tgiann scripts need
local function checkArtifactVersion()
    local versionConvar = GetConvar("version", "unknown")
    local fxServerVersion = string.match(versionConvar, "v%d+%.%d+%.%d+%.(%d+)")
    if not fxServerVersion then return end -- GTA V Enhanced servers have their own version numbers
    local recommendedVersion = "25770"

    PerformHttpRequest("https://artifacts.jgscripts.com/check?artifact=" .. fxServerVersion, function(code, data, _, errorData)
        if code ~= 200 or errorData then return end
        if not data then return end

        local json = json.decode(data)
        if json.status == "BROKEN" then
            tgiLib.SpamError(("^1WARNING: The current FXServer version you are using (artifacts version) has known issues\n^0Current Artifact version:^3 %s\n^0Known issues:^3 %s^0\n^0Recommended version: ^3%s\n^2Please downgrade your artifact version from ^6https://runtime.fivem.net/artifacts/fivem/build_server_windows/master\n^4You can check artifacts at ^6https://artifacts.jgscripts.com/^0"):format(fxServerVersion, json.reason, recommendedVersion))
            return
        end
    end)
end
Export("CheckArtifactVersion", checkArtifactVersion)

if configCore.checkArtifactVersion then
    SetTimeout(1000, checkArtifactVersion)
end
