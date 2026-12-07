-- Item picture url of the server, shared by every tgiann script. config.itemImages = "auto" picks the installed
-- inventory; any other value is used as is. {item} in the url is the item name.

local PRESETS = {
    { name = "tgiann-inventory", resource = "inventory_images", url = "https://cfx-nui-inventory_images/images/{item}.webp" },
    -- before ox_inventory: ai-inventory also answers to that name
    { name = "ai-inventory", resource = "ai-inventory", url = "https://cfx-nui-ai-inventory/dist/web/images/{item}.png" },
    { name = "ox_inventory", resource = "ox_inventory", url = "https://cfx-nui-ox_inventory/web/images/{item}.png" },
    { name = "qb-inventory", resource = "qb-inventory", url = "https://cfx-nui-qb-inventory/html/images/{item}.png" },
    { name = "ps-inventory", resource = "ps-inventory", url = "https://cfx-nui-ps-inventory/html/images/{item}.png" },
    { name = "qs-inventory", resource = "qs-inventory", url = "https://cfx-nui-qs-inventory/html/images/{item}.png" },
    { name = "codem-inventory", resource = "codem-inventory", url = "https://cfx-nui-codem-inventory/html/itemimages/{item}.png" },
    { name = "core_inventory", resource = "core_inventory", url = "https://cfx-nui-core_inventory/html/img/{item}.png" },
}

---@type string|nil resolved "auto" url; inventories usually start after tgiann-lib, so it is found on first use
local resolved = nil

---@return { name: string, url: string, started: boolean }[]
tgiLib.GetItemImagePresets = function()
    local out = {}
    for i, preset in ipairs(PRESETS) do
        out[i] = { name = preset.name, url = preset.url, started = IsResourceStarted(preset.resource) }
    end
    return out
end

---@return string url with {item}
tgiLib.GetItemImageUrl = function()
    if config.itemImages ~= "auto" then return config.itemImages end
    if resolved then return resolved end
    for _, preset in ipairs(PRESETS) do
        if IsResourceStarted(preset.resource) then
            resolved = preset.url
            return resolved
        end
    end
    -- nothing installed yet: answer the first preset without remembering it
    return PRESETS[1].url
end

---Picture folder and default extension for scripts that show an item's own image file (nui://<location>/<file>).
---Read from GetItemImageUrl, so config.itemImages must be a https://cfx-nui-<resource>/... url for them.
---@return string location "<resource>/<path>", e.g. "inventory_images/images"
---@return string extension of a picture file named after the item, e.g. ".webp"
tgiLib.GetItemImageLocation = function()
    local location, extension = tgiLib.GetItemImageUrl():match("^https://cfx%-nui%-(.-)/{item}(%.%w+)$")
    return location or "inventory_images/images", extension or ".webp"
end

Export("GetItemImageUrl", tgiLib.GetItemImageUrl)
Export("GetItemImagePresets", tgiLib.GetItemImagePresets)
Export("GetItemImageLocation", tgiLib.GetItemImageLocation)
