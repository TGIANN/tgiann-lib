-- tgiann-lib admin lib: the clothes a character wears, one shape for every script (naked set, a job outfit, a team
-- outfit). A value is { male?, female? }, each { components = { ["<id>"] = PART }, props = { ["<id>"] = PART } };
-- PART = { collection, index, texture, textures? } with the collection name ("base" = the game's own clothes), the
-- index inside that collection (-1 on a prop = nothing worn there) and the texture (textures = one picked at random).
-- The panel's `outfit` widget fills it from the admin's character ("Take what I wear") and dresses two peds with it
-- ("Try"); client/tools/outfit.lua does the game side.
AdminPanel.Outfit = {}
local Outfit = AdminPanel.Outfit

Outfit.COMPONENTS = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }
Outfit.PROPS = { 0, 1, 2, 6, 7 }
-- face (0) and hair (2) stay the player's own unless a field asks for them
Outfit.CLOTHES = { components = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 11 }, props = { 0, 1, 2, 6, 7 } }

local PART = {
    type = "object",
    fields = {
        collection = { type = "text", min = 1, max = 64 },
        index = { type = "number", min = -1, max = 5000, integer = true },
        texture = { type = "number", min = 0, max = 255, integer = true },
        textures = { type = "list", min = 1, max = 32, optional = true, of = { type = "number", min = 0, max = 255, integer = true } },
    },
}

-- a gender may set only components (a menu outfit) or only props
local SLOTS = { type = "map", max = 16, keyPattern = "^%d+$", optional = true, of = PART }
local ONE = { type = "object", optional = true, fields = { components = SLOTS, props = SLOTS } }

---Data spec of one { male?, female? } outfit section
---@param opts? { optional?: boolean }
---@return table
function Outfit.Section(opts)
    return { type = "object", optional = opts and opts.optional or nil, fields = { male = ONE, female = ONE } }
end

---The panel field: rows per gender, "Take what I wear", "Try on two peds", clear.
---@param path string section path
---@param opts? { label?: string, hint?: string, slots?: { components?: integer[], props?: integer[] }, advanced?: boolean, showIf?: table }
---@return table
function Outfit.Field(path, opts)
    opts = opts or {}
    return {
        widget = "outfit",
        path = path,
        label = opts.label,
        hint = opts.hint,
        slots = opts.slots or Outfit.CLOTHES,
        advanced = opts.advanced,
        showIf = opts.showIf,
    }
end

---A stored outfit in the runtime shape scripts used in their configs: number keys, texture picked from textures
---@param one table|nil { components, props }
---@return { components: table<integer, table>, props: table<integer, table> }|nil
function Outfit.Runtime(one)
    if type(one) ~= "table" then return nil end
    local out = { components = {}, props = {} }
    for _, kind in ipairs({ "components", "props" }) do
        for id, part in pairs(type(one[kind]) == "table" and one[kind] or {}) do
            local n = tonumber(id)
            if n and type(part) == "table" then
                out[kind][n] = {
                    collection = part.collection,
                    index = part.index,
                    texture = type(part.textures) == "table" and #part.textures > 0 and part.textures or part.texture,
                }
            end
        end
    end
    return out
end
