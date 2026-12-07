---The key prompt texts on the screen now (contextOpen / contextClose, client/interface/rightMenu.lua): a text is sent
---only when it or its key changes.
---@class DrawTextContext : OxClass
---@field active table<string, { text: string, button: string }> name -> what shows
DrawTextContext = Class("DrawTextContext")

function DrawTextContext:constructor()
    self.active = {}
end

---Shows the key prompt UI
---@param name string
---@param button string
---@param text string|table<string, string> text, or one per language
---@return boolean shown false when it already shows the same text and key
function DrawTextContext:open(name, button, text)
    local oldData = self.active[name]
    local textLabel = type(text) == "table" and text[config.lang] or text

    if oldData and oldData.text == textLabel and oldData.button == button then
        return false
    end

    self.active[name] = { text = textLabel, button = button }

    if configCore.custom.drawText.active then
        configCore.custom.drawText.openFunc(name, button, textLabel)
    else
        SendUiMessage("showDrawText", { name = name, button = button, text = textLabel })
    end
    return true
end

---Hides the key prompt UI
---@param name string
function DrawTextContext:close(name)
    if not self.active[name] then return end
    if configCore.custom.drawText.active then
        configCore.custom.drawText.closeFunc(name)
    else
        SendUiMessage("closeDrawText", name)
    end
    self.active[name] = nil
end

DrawTexts = DrawTextContext:new()
