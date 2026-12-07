---Opens the clothing shop of the clothing script the server runs
tgiLib.OpenClothingShop = function()
    if IsResourceStarted("tgiann-clothing") then
        exports["tgiann-clothing"]:openMenu({
            allowedMenus = { clothing = true },
            isBerberMenu = false,
        })
    elseif config.framework == "aicore" then
        AiLib.appearance.openMenu("clothing")
    elseif IsResourceStarted("rcore_clothing") then
        TriggerEvent('rcore_clothing:openShop', "binco")
    elseif IsResourceStarted("illenium-appearance") then
        TriggerEvent("illenium-appearance:client:openClothingShop")
    elseif config.framework == "qb" then
        TriggerEvent("qb-clothing:client:openOutfitMenu")
    elseif config.framework == "esx" then
        -- esx_skin's menu, saved to the character when it closes
        TriggerEvent("esx_skin:openSaveableMenu")
    end
end

--- Opens the saved-outfit changer of the active clothing system
--- @param stashName string? outfit stash name for clothing-as-item setups (tgiann-clothing)
tgiLib.OpenOutfitChanger = function(stashName)
    if IsResourceStarted("tgiann-clothing") then
        exports["tgiann-clothing"]:OpenOutfitChanger(stashName)
    elseif config.framework == "aicore" then
        AiLib.appearance.openMenu("outfits")
    elseif IsResourceStarted("illenium-appearance") then
        TriggerEvent("illenium-appearance:client:openOutfitMenu")
    elseif config.framework == "qb" then
        TriggerEvent("qb-clothing:client:openOutfitMenu")
    else
        assert(false, "There is no outfit changer open function in the client for the clothing system you are using!")
    end
end

RegisterNetEvent("tgiann-lib:client:openOutfitChanger")
AddEventHandler("tgiann-lib:client:openOutfitChanger", tgiLib.OpenOutfitChanger)
