-- tgiann-lib admin lib: the ped block every script that stands a ped somewhere shares (shop npc, job npc, informer,
-- salon ped). One data shape, one set of panel fields (the model picked from the FiveM ped list with its picture, the
-- spot placed in the world with that very ped as the ghost, its scenario / animation) and one runtime call.
-- A script merges Section() into its file's sections, puts Card() (or Fields()) into its tab and calls Apply() from
-- its renderer. The stored coord is the GROUND the ped stands on, the z CreatePed wants: never - 1.0, never + 1.0.
AdminPanel.Ped = {}

-- anim dicts hold @ and / ("amb@world_human_aa_coffee@base"), clips ^ and ' ("you're_back")
local ANIM_NAME = { type = "name", max = 128, pattern = "^[%w_%-%.@:/%^']+$", err = "ADMIN_PED_ERR_ANIM" }

---@class AdminPedData the stored ped of a record
---@field model string
---@field coord { x: number, y: number, z: number, w: number } the ground the ped stands on
---@field idle? { type: "scenario"|"anim", name?: string, dict?: string, clip?: string }
---@field spawnDistance? number
---@field frozen? boolean
---@field invincible? boolean

---@class AdminPedOptions
---@field optional? boolean the place may have no ped at all (a toggle card owns the section)
---@field idle? boolean the ped's scenario / animation (default true)
---@field advanced? boolean spawn distance, frozen, invincible (default true)

---Data model of one ped: a whole section, or a field inside one
---@param opts? AdminPedOptions
---@return table
function AdminPanel.Ped.Section(opts)
    opts = opts or {}
    local fields = {
        model = { type = "name", max = 64, pattern = "^[%w_%-]+$", err = "ADMIN_PED_ERR_MODEL" },
        coord = { type = "vec4" },
    }
    if opts.idle ~= false then
        fields.idle = {
            type = "variant",
            optional = true,
            variants = {
                scenario = { name = { type = "name", max = 64, pattern = "^[%u%d_]+$", err = "ADMIN_PED_ERR_SCENARIO" } },
                anim = { dict = ANIM_NAME, clip = ANIM_NAME },
            },
        }
    end
    if opts.advanced ~= false then
        fields.spawnDistance = { type = "number", min = 10, max = 500, integer = true, optional = true }
        fields.frozen = { type = "bool", optional = true }
        fields.invincible = { type = "bool", optional = true }
    end
    return { type = "object", optional = opts.optional or nil, fields = fields }
end

---@class AdminPedFieldOptions : AdminPedOptions
---@field path? string path of the ped object ("ped")
---@field showIf? table condition of every field

---Panel fields of one ped: model, spot, idle pose and (advanced) spawn settings
---@param opts? AdminPedFieldOptions
---@return table[]
function AdminPanel.Ped.Fields(opts)
    opts = opts or {}
    local base = opts.path or "ped"
    local showIf = opts.showIf
    local fields = {
        { widget = "model", path = base .. ".model", source = "peds", icon = "street-view", showIf = showIf, label = "ADMIN_PED_MODEL", hint = "ADMIN_PED_MODEL_HINT" },
        { widget = "point", path = base .. ".coord", mode = "point4", ped = base, showIf = showIf, label = "ADMIN_PED_COORD", hint = "ADMIN_PED_COORD_HINT" },
    }
    if opts.idle ~= false then
        fields[#fields + 1] = {
            widget = "variant",
            path = base .. ".idle",
            showIf = showIf,
            label = "ADMIN_PED_IDLE",
            none = { label = "ADMIN_PED_IDLE_NONE", hint = "ADMIN_PED_IDLE_NONE_HINT" },
            choices = {
                { value = "scenario", label = "ADMIN_PED_IDLE_SCENARIO", hint = "ADMIN_PED_IDLE_SCENARIO_HINT", fields = {
                    { widget = "select", path = "name", source = "scenarios", label = "ADMIN_PED_SCENARIO", hint = "ADMIN_PED_SCENARIO_HINT" },
                } },
                { value = "anim", label = "ADMIN_PED_IDLE_ANIM", hint = "ADMIN_PED_IDLE_ANIM_HINT", fields = {
                    { widget = "text", path = "dict", max = 128, mono = true, check = "animDict", placeholder = "ADMIN_PED_PH_DICT", label = "ADMIN_PED_DICT", hint = "ADMIN_PED_DICT_HINT" },
                    { widget = "text", path = "clip", max = 128, mono = true, placeholder = "ADMIN_PED_PH_CLIP", label = "ADMIN_PED_CLIP", hint = "ADMIN_PED_CLIP_HINT" },
                } },
            },
        }
    end
    if opts.advanced ~= false then
        fields[#fields + 1] = { widget = "number", path = base .. ".spawnDistance", min = 10, max = 500, step = 10, integer = true, unit = "m", advanced = true, showIf = showIf, label = "ADMIN_PED_DISTANCE", hint = "ADMIN_PED_DISTANCE_HINT" }
        fields[#fields + 1] = { widget = "switch", path = base .. ".frozen", defaultOn = true, advanced = true, showIf = showIf, label = "ADMIN_PED_FROZEN", hint = "ADMIN_PED_FROZEN_HINT" }
        fields[#fields + 1] = { widget = "switch", path = base .. ".invincible", defaultOn = true, advanced = true, showIf = showIf, label = "ADMIN_PED_INVINCIBLE", hint = "ADMIN_PED_INVINCIBLE_HINT" }
    end
    return fields
end

---@class AdminPedCardOptions : AdminPedFieldOptions
---@field group? string card group of the tab
---@field icon? string card icon (default "street-view")
---@field title? string card title (default ADMIN_PED_TITLE)
---@field desc? string card desc (default ADMIN_PED_DESC)
---@field toggle? table the ped is optional: toggle of its section ({ section = "ped", default = { ... } })

---The ped's own card
---@param opts? AdminPedCardOptions
---@return table
function AdminPanel.Ped.Card(opts)
    opts = opts or {}
    return {
        group = opts.group,
        icon = opts.icon or "street-view",
        title = opts.title or "ADMIN_PED_TITLE",
        desc = opts.desc or "ADMIN_PED_DESC",
        showIf = opts.showIf,
        toggle = opts.toggle,
        fields = AdminPanel.Ped.Fields(opts),
    }
end

---Preview data of a ped for the freecam pick (the lib passes it, a script's own creator may too)
---@param ped table the stored ped object
---@return table
function AdminPanel.Ped.Preview(ped)
    local idle = type(ped) == "table" and ped.idle or nil
    local scenario = idle and idle.type == "scenario" and idle.name or nil
    return {
        pedModel = ped.model,
        scenario = scenario,
        -- the creator places a ghost ped with SetEntityCoordsNoOffset (its root at the given z), so a ground point
        -- needs the metre to the ped's middle; a scenario ghost is pinned by the scenario native, which takes the
        -- ground z like CreatePed does
        offset = not scenario and { x = 0.0, y = 0.0, z = 1.0 } or nil,
        anim = idle and idle.type == "anim" and idle.dict and idle.clip and { dict = idle.dict, name = idle.clip } or nil,
    }
end

---@class AdminPedApplyExtra
---@field onSpawn? fun(ped: number, name: string)
---@field onDelete? fun(ped: number, name: string)
---@field spawnDistance? number used when the record has none

---Client: the ped of a record in the world, created / replaced / removed in one call (the script's renderer calls it
---on load and on every patch, nil removes it)
---@param name string unique ped name (the script's prefix + the record key)
---@param ped table|nil the stored ped object
---@param extra? AdminPedApplyExtra
---@return table|nil the tgiann-lib ped object
function AdminPanel.Ped.Apply(name, ped, extra)
    local core = exports["tgiann-lib"]
    -- the coord may be a plain table (the record) or a vector4 (a runtime table built with vec4): a CfxLua vector is
    -- not type "table", so only the x tells whether there is a point
    local coord = type(ped) == "table" and ped.coord or nil
    if type(ped) ~= "table" or type(ped.model) ~= "string" or coord == nil or coord.x == nil then
        core:peddelete(name)
        return nil
    end
    extra = extra or {}
    local idle = ped.idle
    local c = coord
    return core:pedcreate(name, ped.model, c.x + 0.0, c.y + 0.0, c.z + 0.0, (c.w or 0.0) + 0.0, {
        scenario = idle and idle.type == "scenario" and idle.name or nil,
        anim = idle and idle.type == "anim" and idle.dict and idle.clip and { dict = idle.dict, clip = idle.clip } or nil,
        spawnDistance = ped.spawnDistance or extra.spawnDistance,
        frozen = ped.frozen ~= false,
        invincible = ped.invincible ~= false,
        onSpawn = extra.onSpawn,
        onDelete = extra.onDelete,
    })
end
