---"1.2.3-b4" -> { 1, 2, 3 }, "b", 4. No suffix (a release) gives a nil label.
---@param text string
---@return integer[]? numbers, string? label, integer? number
local function parseVersion(text)
    local major, minor, patch, rest = text:match('^%s*v?(%d+)%.(%d+)%.(%d+)(.*)$')
    if not major then return nil end
    local label, number = rest:match('^%-(%a*)%.?(%d*)')
    return { tonumber(major), tonumber(minor), tonumber(patch) }, label, tonumber(number or '') or 0
end

---Returns -1 when a is older than b, 0 when they are the same, 1 when a is newer. A pre-release (-b2) is older than its release.
---@param a string
---@param b string
---@return integer?
local function compareVersions(a, b)
    local numbersA, labelA, numberA = parseVersion(a)
    local numbersB, labelB, numberB = parseVersion(b)
    if not numbersA or not numbersB then return nil end
    for i = 1, 3 do
        if numbersA[i] ~= numbersB[i] then return numbersA[i] < numbersB[i] and -1 or 1 end
    end
    if labelA == labelB then
        if numberA == numberB then return 0 end
        return numberA < numberB and -1 or 1
    end
    if labelA == nil then return 1 end
    if labelB == nil then return -1 end
    return labelA < labelB and -1 or 1
end

---Prints an error when a resource is older than the version a script needs
---@param resourceName string
---@param needVersion string "1.2.3"
---@param link? string where to download it
tgiLib.VersionCheck = function(resourceName, needVersion, link)
    -- a resource that provides this one (kora_lib for ox_lib) reports the version it hosts as `<name>_version`
    local currentVersion = GetResourceMetadata(resourceName, resourceName .. '_version', 0) or GetResourceMetadata(resourceName, 'version', 0)
    if not currentVersion or not parseVersion(currentVersion) then return lib.print.error(("Unable to determine current resource version for '%s'"):format(resourceName)) end

    local result = compareVersions(currentVersion, needVersion)
    if not result or result >= 0 then return end

    link = link and ('Download it here: %s'):format(link) or ''
    return tgiLib.SpamError(('Update required for %s script (current version: %s) (minimum version required: %s) %s'):format(resourceName, currentVersion, needVersion, link))
end

tgiLib.VersionCheck('ox_lib', '3.43.0', 'https://github.com/overextended/ox/releases/latest/download/ox_lib.zip')
