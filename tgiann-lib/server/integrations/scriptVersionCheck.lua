---Asks tgiann.com whether a newer version of the script is out and prints it
---@param resource string
---@param packageId string|integer Tebex package id
tgiLib.VersionCheckFromApi = function(resource, packageId)
    local currentVersion = GetResourceMetadata(resource, 'version', 0)
    if currentVersion then currentVersion = currentVersion:match('%d+%.%d+%.%d+') end
    if not currentVersion then return end

    local url = "https://tgiann.com/api/check-version?packageId=" .. packageId .. "&version=" .. currentVersion

    PerformHttpRequest(url, function(errorCode, resultData, _, _)
        if errorCode ~= 200 then return end

        local data = json.decode(resultData)
        if not data then return end

        if data.isLatest == true then return end

        print("^1╔════════════════════════════════════════════════════════════════╗^0")
        print("^1║                    UPDATE AVAILABLE                            ║^0")
        print("^1╠════════════════════════════════════════════════════════════════╣^0")
        print("^1║^0 Script: ^3" .. resource .. "^0")
        print("^1║^0 Current Version: ^1" .. data.currentVersion .. "^0")
        print("^1║^0 Latest Version:  ^2" .. data.latestVersion .. "^0")
        print("^1║^0")
        print("^1║^0 Update Notes: ^5" .. data.updatesUrl .. "^0")
        print("^1║^0 Download: ^4https://portal.cfx.re/assets/granted-assets?page=1&sort=asset.updated_at&direction=desc&search=" .. resource .. "^0")
        print("^1╚════════════════════════════════════════════════════════════════╝^0")
    end)
end
