-- client

-- Support for inventory scripts:
-- qb-inventory
-- tgiann-inventory
-- ox_inventory
-- qs-inventory
-- codem-inventory
-- origen_inventory
-- core_inventory

--- @param data table {stashName: string, slots: number, maxWeight: number, label: string, blacklist: table, whitelist: table, isPlayer: boolean}
--- @diagnostic disable-next-line dublicate-function
tgiLib.OpenStash = function(data)
    if next(data) then data.maxWeight = data.maxweight or data.maxWeight end
    if config["qs-inventory"] then
        local stashName = ("Stash_%s"):format(data.stashName)
        --exports["qs-inventory"]:RegisterStash(stashName, data.slots, data.maxWeight) -- Probably not needed
        TriggerServerEvent("inventory:server:OpenInventory", "stash", stashName, {
            maxweight = data.maxWeight,
            slots = data.slots,
        })
        TriggerEvent("inventory:client:SetCurrentStash", stashName)
    elseif config["codem-inventory"] then
        TriggerServerEvent('inventory:server:OpenInventory', 'stash', data.stashName, { maxweight = data.maxWeight, slots = data.slots })
    else
        assert(false, "There is no open stash event in the client for the inventory you are using!")
    end
end

RegisterNetEvent("tgiann-lib:client:openInventory")
AddEventHandler("tgiann-lib:client:openInventory", tgiLib.OpenStash)

-- SHOP

--- @param data  table { shopName: string, items: table }
--- @diagnostic disable-next-line dublicate-function
tgiLib.OpenShop = function(data)
    if config.ox_inventory then
        exports.ox_inventory:openInventory("shop", { type = data.shopName, id = 1 })
    elseif config["qs-inventory"] then
        local Items = {
            label = data.shopName,
            items = data.items
        }
        TriggerServerEvent("inventory:server:OpenInventory", "shop", "Itemshop_" .. data.shopName, Items)
    elseif config["codem-inventory"] then
        TriggerEvent('codem-inventory:openshop', data.shopName)
    else
        assert(false, "There is no open shop event in the client for the inventory you are using!")
    end
end

RegisterNetEvent("tgiann-lib:client:openShop")
AddEventHandler("tgiann-lib:client:openShop", tgiLib.OpenShop)

-- TARGET PLAYER

--- @param targetSrc number
--- @diagnostic disable-next-line dublicate-function
tgiLib.OpenTargetPlayerInventory = function(targetSrc)
    if config.core_inventory then
        TriggerServerEvent('core_inventory:server:openInventory', targetSrc, 'otherplayer', nil, nil, true)
    elseif config.ox_inventory then
        exports.ox_inventory:openInventory("player", targetSrc)
    elseif config["qs-inventory"] then
        TriggerServerEvent("inventory:server:OpenInventory", "otherplayer", targetSrc)
    elseif config["codem-inventory"] then
        TriggerEvent('codem-inventory:client:robplayer', targetSrc)
    else
        assert(false, "There is no open target player inventory event in the client for the inventory you are using!")
    end
end

RegisterNetEvent("tgiann-lib:client:OpenTargetPlayerInventory")
AddEventHandler("tgiann-lib:client:OpenTargetPlayerInventory", tgiLib.OpenTargetPlayerInventory)

-- WEAPON IN HAND

local WEAPON_UNARMED = joaat("WEAPON_UNARMED")

---Puts the weapon in the player's hand away through the inventory, so its own weapon state follows (ammo saved, no
---weapon left "equipped"); the item stays in the inventory. Inventories without a put-away event only get the ped
---unarmed: add yours here. Can wait for the inventory's draw / holster animation: call it from a thread.
---@diagnostic disable-next-line: duplicate-set-field
tgiLib.HolsterWeapon = function()
    local ped = cache.ped
    if GetSelectedPedWeapon(ped) == WEAPON_UNARMED then return end
    if config["tgiann-inventory"] then
        -- a weapon still being drawn is put away once it is in hand
        exports[configCore.frameworkConfig.tgiannInventoryScriptName]:RemoveWeapon()
    elseif config.ox_inventory then
        TriggerEvent("ox_inventory:disarm", true) -- true: no holster animation
    elseif config.framework == "qb" and config.defaultInventory then
        -- qb-weapons' own put-away path (using the weapon in hand again)
        TriggerEvent("qb-weapons:client:DrawWeapon", nil)
        SetCurrentPedWeapon(ped, WEAPON_UNARMED, true)
        RemoveAllPedWeapons(ped, true)
        TriggerEvent("qb-weapons:client:SetCurrentWeapon", nil, false)
    else
        -- ESX loadout, codem, origen, core_inventory, ai-core, custom: unarmed only
        SetCurrentPedWeapon(ped, WEAPON_UNARMED, true)
    end
end
