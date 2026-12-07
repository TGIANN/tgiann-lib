---Shows the key help list
---@param data { icon: string, label: string }[]
function OpenKeyHelpMenu(data)
    SendUiMessage("openKeyHelpMenu", data)
end

---Hides the key help list
function CloseKeyHelpMenu()
    SendUiMessage("closeKeyHelpMenu")
end

Export("OpenKeyHelpMenu", OpenKeyHelpMenu)
Export("CloseKeyHelpMenu", CloseKeyHelpMenu)
