-- the custom inventory bridge (server/inventory/custom/main.lua, a customer file) calls inventory.search: the name stays
---@diagnostic disable-next-line: lowercase-global
inventory = {}

--- Big copy paste from https://github.com/CommunityOx/ox_inventory/blob/89736ce589f1ff6629779ad3097bbb3c38863595/modules/inventory/server.lua#L1224
--- @param invItems table
--- @param search "slots" | "count"
--- @param items any
--- @param metadata table | string | number | boolean
--- @return boolean|table
function inventory.search(invItems, search, items, metadata)
    if items then
        local searchType = search == 'slots' and 1 or search == 'count' and 2 or nil
        assert(searchType, "Invalid search type. Must be 'slots' or 'count'.")
        if type(items) == 'string' then items = { items } end

        local itemCount = #items
        local returnData = {}

        for i = 1, itemCount do
            local item = string.lower(items[i])

            if searchType == 1 then
                returnData[item] = {}
            elseif searchType == 2 then
                returnData[item] = 0
            end

            for _, v in pairs(invItems) do
                if v.name == item then
                    local itemMetadata = v.metadata or v.info or {}

                    if not metadata or lib.table.contains(itemMetadata, metadata) then
                        if searchType == 1 then
                            returnData[item][#returnData[item] + 1] = invItems[v.slot]
                        elseif searchType == 2 then
                            local amount = v.count or v.amount or 0
                            returnData[item] += amount
                        end
                    end
                end
            end
        end

        if next(returnData) then return itemCount == 1 and returnData[items[1]] or returnData end
    end

    return false
end
