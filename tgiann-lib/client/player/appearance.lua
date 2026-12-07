-- client: putting a saved look on a ped and the first character creation, on every framework and clothing script

---Dresses a ped (a scene ped, a preview) with a saved look (tgiLib.GetCharacterAppearance on the server):
---tgiann-clothing, rcore_clothing, crm-appearance, illenium-appearance, ai-core's appearance layer, qb-clothing.
---ESX's skinchanger only dresses the player's own ped, so a scene ped keeps its model there.
---@param ped integer a ped created with `look.model`
---@param look { model: integer|string, skin: table }
function tgiLib.ApplyAppearance(ped, look)
    if IsResourceStarted("tgiann-clothing") then
        TriggerEvent("tgiann-clothing:client:loadPedClothing", look.skin, ped)
    elseif IsResourceStarted("rcore_clothing") then
        exports.rcore_clothing:setPedSkin(ped, look.skin)
    elseif IsResourceStarted("crm-appearance") then
        exports["crm-appearance"]:crm_set_ped_appearance(ped, look.skin)
    elseif IsResourceStarted("illenium-appearance") then
        exports["illenium-appearance"]:setPedAppearance(ped, look.skin)
    elseif config.framework == "aicore" then
        AiLib.appearance.apply(ped, { model = look.model, data = look.skin })
    elseif config.framework == "qb" then
        TriggerEvent("qb-clothing:client:loadPlayerClothing", look.skin, ped)
    end
end

---Opens the clothing script's first character creation for the player's new character
function tgiLib.OpenCharacterCreator()
    if config.framework == "esx" then
        TriggerEvent("esx_skin:openSaveableMenu")
    elseif config.framework == "aicore" and not IsResourceStarted("tgiann-clothing") then
        -- ai-core's appearance layer: the clothing menu of whichever clothing script runs
        AiLib.appearance.openMenu("clothing")
    else
        -- qb-clothing, illenium-appearance, tgiann-clothing (also on ai-core, its aicore events are QB's)
        TriggerEvent("qb-clothes:client:CreateFirstCharacter")
    end
end
