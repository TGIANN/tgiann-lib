-- Dark mode of the core glass UIs (menu, text ui, input menu).
-- Config default + toggle command + SetDarkMode/GetDarkMode exports.
-- The player's choice is stored in the NUI localStorage and restored at load.

-- Client-side code
if not IsDuplicityVersion() then
    local darkMode = config.darkMode == true

    ---@param state boolean
    function SetDarkMode(state)
        darkMode = state == true
        SendUiMessage("setDarkMode", darkMode)
    end

    ---@return boolean
    function GetDarkMode()
        return darkMode
    end

    Export("SetDarkMode", SetDarkMode)
    Export("GetDarkMode", GetDarkMode)

    RegisterNetEvent("tgiann-lib:command:toggleDarkMode")
    AddEventHandler("tgiann-lib:command:toggleDarkMode", function()
        SetDarkMode(not darkMode)
        Notify(darkMode and "DARK_MODE_ENABLED" or "DARK_MODE_DISABLED", "success")
    end)

    -- The UI restores the saved choice (localStorage) at load and reports the active state back
    RegisterNuiCallback("setDarkModeState", function(data, cb)
        darkMode = data.state == true
        cb("")
    end)
else
    -- Deferred: t() is defined in lang.lua which loads after this file (alphabetical order)
    SetTimeout(0, function()
        lib.addCommand(configCore.commands.darkMode.name, {
            help = t(configCore.commands.darkMode.help),
        }, function(source)
            TriggerClientEvent("tgiann-lib:command:toggleDarkMode", source)
        end)
    end)
end
