fx_version "cerulean"
games { "gta5", "gta5enhanced" }
version "5.10.0"
lua54 "yes"
nui_callback_strict_mode 'true'

dependencies { "ox_lib" }

ui_page "ui/build/index.html"

files {
    "ui/build/**.*",
    "ui/flags/*.webp",
    "client/animHook.lua",
    "lib/*.lua",
    "init.lua",
    "adminPanel/**.lua",
}

-- open source (LGPL-3.0): no file of the lib is escrowed
escrow_ignore {
    "*.lua",
    "**/*.lua",
}

shared_scripts {
    '@ox_lib/init.lua',
    "lib/resources.lua",
    "import.lua",
    "configs/config.lua",
    "configs/playerOwnableConfig.lua",
    "languages/*.lua",
    "shared/functions/*.lua",
    "shared/other/*.lua",
    "shared/classes/*.lua",
}

client_scripts {
    "client/classes/*.lua",
    "client/adminPanel/*.lua",
    "client/animHook.lua",
    "client/camera/*.lua",
    "client/exports.lua",
    "lib/events.lua",
    "client/framework/**.lua",
    "client/network/*.lua",
    "client/world/*.lua",
    "client/player/*.lua",
    "client/jobs/*.lua",
    "client/vehicle/*.lua",
    "client/interface/*.lua",
    "client/inventory/*.lua",
    "client/gizmo/*.lua",
    "client/inventory/aicore/*.lua",
    "client/inventory/codem/*.lua",
    "client/inventory/core/*.lua",
    "client/inventory/custom/*.lua",
    "client/inventory/esx/*.lua",
    "client/inventory/origen/*.lua",
    "client/inventory/ox/*.lua",
    "client/inventory/qb/*.lua",
    "client/inventory/tgiann/*.lua",
    "client/keyHelp/*.lua",
    "client/keyHints/*.lua",
    "client/main.lua",
    "client/menu/*.lua",
    "client/playerOwnable/*.lua",
    "client/target/*.lua",
    "client/zoneCreator/*.lua",
}

server_scripts {
    "@oxmysql/lib/MySQL.lua",
    "configs/discordConfig.lua",
    "configs/webhookConfig.lua",
    "configs/logConfig.lua",
    "server/databaseCreator/*.lua",
    "server/classes/*.lua",
    "server/log/main.lua",
    "server/log/providers/*.lua",
    "server/network/*.lua",
    "server/world/*.lua",
    "server/player/*.lua",
    "server/jobs/*.lua",
    "server/vehicle/*.lua",
    "server/interface/*.lua",
    "server/integrations/*.lua",
    "server/inventory/inventory.lua",
    "server/framework/**.lua",
    "server/inventory/utility.lua",
    "server/inventory/aicore/*.lua",
    "server/inventory/codem/*.lua",
    "server/inventory/core/*.lua",
    "server/inventory/custom/*.lua",
    "server/inventory/esx/*.lua",
    "server/inventory/origen/*.lua",
    "server/inventory/ox/*.lua",
    "server/inventory/qb/*.lua",
    "server/inventory/tgiann/*.lua",
    "server/playerOwnable/**.lua",
}
