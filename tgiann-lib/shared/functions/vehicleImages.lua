-- Vehicle picture url of the server, shared by every tgiann script (config.vehicleImages). tgiann-media-lib saves
-- its vehicle photos as <spawn name>.webp, with provider "server" into tgiann-vehicle-images/images/.

---@return string url with %s = spawn name (adder, sultan...)
tgiLib.GetVehicleImageUrl = function()
    return (config.vehicleImages:gsub("{model}", "%%s"))
end

Export("GetVehicleImageUrl", tgiLib.GetVehicleImageUrl)
