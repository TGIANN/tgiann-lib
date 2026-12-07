---Picture url of one item: its own image file from the item list, else <name> with the picture extension
---(config.itemImages)
---@param itemName string
---@return string
tgiLib.GetItemImage = function(itemName)
    local item = tgiLib.item(itemName)
    if item and type(item.image) == "string" and item.image ~= "" then
        local location = tgiLib.GetItemImageLocation()
        return ("https://cfx-nui-%s/%s"):format(location, item.image)
    end
    return (tgiLib.GetItemImageUrl():gsub("{item}", itemName))
end

Export("GetItemImage", tgiLib.GetItemImage)
