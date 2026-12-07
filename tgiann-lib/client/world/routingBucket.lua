-- The bucket the server put this player in (set only by the server: routing buckets have no client API)
LocalPlayer.state.tgi_bucket = 0

RegisterNetEvent("tgiann-lib:client:changePlayerBucket")
AddEventHandler("tgiann-lib:client:changePlayerBucket", function(bucket)
    LocalPlayer.state.tgi_bucket = bucket
end)
