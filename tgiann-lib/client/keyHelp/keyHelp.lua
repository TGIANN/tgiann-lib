---Shows the key help list
---@param data { icon?: string|string[], label: string, style?: "title"|"hint" }[] a `title` / `hint` row shows only its label
function OpenKeyHelpMenu(data)
    SendUiMessage("openKeyHelpMenu", data)
end

---Hides the key help list
function CloseKeyHelpMenu()
    SendUiMessage("closeKeyHelpMenu")
end

Export("OpenKeyHelpMenu", OpenKeyHelpMenu)
Export("CloseKeyHelpMenu", CloseKeyHelpMenu)
