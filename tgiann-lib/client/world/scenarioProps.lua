---The game holds a scenario's prop (the BBQ spatula, a cup, a clipboard) as the ped's weapon object and drops it to the
---ground when the scenario is cut, so it is deleted before the ped's tasks are cleared or the ped is deleted. Props
---scripts attach are mission entities and stay, and so does a real weapon.
---@param ped number
function tgiLib.DeleteScenarioProps(ped)
    local weapon = IsPedArmed(ped, 7) and GetCurrentPedWeaponEntityIndex(ped, 0) or 0
    -- an attached prop is always at the ped
    for _, nearby in ipairs(lib.getNearbyObjects(GetEntityCoords(ped), 5.0)) do
        local object = nearby.object
        if object ~= weapon and GetEntityAttachedTo(object) == ped and not IsEntityAMissionEntity(object) then
            SetEntityAsMissionEntity(object, true, true)
            DeleteEntity(object)
        end
    end
end
