---@class TgiSyncScenePed
---@field ped number
---@field anim { dict: string, clip: string, inSpeed: number, outSpeed: number }

---@class TgiSyncSceneData
---@field coords vector3
---@field rotation number
---@field time number ms the scene plays before it is stopped
---@field peds? TgiSyncScenePed[]

---Plays a networked synchronised scene with the given peds and stops it after `data.time`. Yields until then.
---@param data TgiSyncSceneData
tgiLib.CreateSyncScene = function(data)
    local intro = NetworkCreateSynchronisedScene(data.coords.x, data.coords.y, data.coords.z, data.rotation, 2, false, false, 1065353216, 0, 1.0)

    if data.peds then
        for i = 1, #data.peds do
            local pedData = data.peds[i]
            lib.requestAnimDict(pedData.anim.dict)
            NetworkAddPedToSynchronisedScene(pedData.ped, intro, pedData.anim.dict, pedData.anim.clip, pedData.anim.inSpeed, pedData.anim.outSpeed, 1, 16, 1148846080, 0)
        end
    end

    NetworkStartSynchronisedScene(intro)
    Wait(data.time)
    NetworkStopSynchronisedScene(intro)
end
