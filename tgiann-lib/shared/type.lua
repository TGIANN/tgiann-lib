---@alias JobData {name: string, label: string, grade: number, gradeLabel: string, onDuty: boolean, isBoss: boolean}
---@alias GangData {name: string, label: string, grade: number, gradeLabel: string}

---@class TgiCoreChatTag
---@field tag string Tag text
---@field bgColor? number[] Tag background color {r, g, b}
---@field textColor? number[] Tag text color {r, g, b}

---@class TgiCoreChatMessage
---@field title string Tag/author text, always used on the default FiveM chat
---@field message string Message text
---@field color? number[] Message color {r, g, b} on the default FiveM chat, tag background on tgiann-chat when no tags are given
---@field tags? TgiCoreChatTag[] tgiann-chat only: full tag list, replaces the title tag
---@field textColor? number[] tgiann-chat only: message text color {r, g, b}
---@field multiline? boolean tgiann-chat only: allow line breaks

---The global `config` (configs/config.lua, the framework and SQL found in shared/other/checkScripts.lua). A tgiann-*
---script gets it from `exports["tgiann-lib"]:getConfig()` and puts its own settings on top: its config class extends this.
---@class TgiannLibConfig
---@field lang string
---@field locale { timeLocale: string, moneyLocale: string, moneyCurrency: string, moneyDecimals: integer }
---@field policeJobs string[]
---@field defaultColor { background: string, color: string }
---@field itemImages string "auto" or an address with {item}
---@field vehicleImages string address with {model}
---@field darkMode boolean
---@field autoCreateDatabase boolean
---@field test boolean
---@field defaultInventory boolean
---@field framework "aicore"|"esx"|"qb"|false
---@field qbx? boolean
---@field kora? boolean
---@field mysql? "oxmysql"
---@field ["qb-target"]? boolean started (checkScripts.lua sets the found scripts true)
---@field ox_target? boolean
---@field wasabi_ambulance? boolean
---@field ["tgiann-inventory"]? boolean the inventory found, when not the framework's own
---@field ox_inventory? boolean
---@field ["codem-inventory"]? boolean
---@field origen_inventory? boolean
---@field core_inventory? boolean

---@alias LogLevel "debug"|"info"|"warn"|"error"

---@class LogChannel One log channel of a script (its server config)
---@field active? boolean false = the channel logs nowhere
---@field discord? string Discord webhook url; empty = no Discord message for this channel
---@field dataset? string Fivemanage / FiveM Stats dataset (default: the script's resource name)

---@class LogOptions
---@field level? LogLevel default "info"
---@field source? number player the log is about
---@field target? number second player (pm target, robbed player...)
---@field metadata? table extra fields; Discord shows them under the message

---@class LogPlayer
---@field serverId number
---@field name string character name (FiveM name when no character is loaded)
---@field cid? string tgiLib.getCid
---@field identifiers table<string, string> every identifier (the ip only with configCore.logs.includeIp), by type: { license = "license:...", discord = "discord:...", steam = ..., fivem = ..., license2 = ..., xbl = ..., live = ... }

---@class LogEntry What every provider gets
---@field resource string script that logged
---@field channel string channel name ("log" for the old discordLog event)
---@field level LogLevel
---@field message string
---@field time integer os.time()
---@field dataset string
---@field discord? string webhook of the channel
---@field source? number
---@field target? number
---@field player? LogPlayer
---@field targetPlayer? LogPlayer
---@field metadata table

---@class LogConfig
---@field providers { discord: boolean, fivemanage: boolean, fivemstats: boolean, mystash8?: boolean, ox: boolean, custom: boolean, aicore: boolean }
---@field minLevel LogLevel
---@field includeIp boolean
---@field discord { name: string, avatar: string }
---@field fivemanage { apiKey: string }
---@field fivemstats { resource: string }
---@field custom fun(entry: LogEntry)
