-- SERVER ONLY: keys here never reach players
-- Every tgiann script logs through tgiann-lib. This file picks where the logs go;
-- each script only names its log channels (Discord webhook, dataset) in its own server config.

---@type LogConfig
configCore.logs = {
    -- Systems that get every log; several can be on at the same time
    providers = {
        discord = true, -- the Discord webhook of the script's channel (a channel without a webhook is skipped)
        fivemanage = false, -- https://fivemanage.com logs, needs fivemanage.apiKey
        fivemstats = false, -- https://fivemstats.net/ FiveM Stats (tgiann-fivem-stats-script) self-hosted logs
        mystash8 = false, -- https://mystash8.com logs, needs the mystash8 resource started (its API key goes in server.cfg)
        ox = false, -- ox_lib logger: set it up with convars (ox:logger "datadog" / "fivemanage" / "loki", see the ox_lib docs)
        custom = false, -- configCore.logs.custom below
        aicore = true, -- ai-core servers only: ai-core's log system (its admin panel picks where they go)
    },

    -- Logs below this level are dropped: "debug", "info", "warn", "error"
    minLevel = "info",

    -- Every identifier of the player goes into the log (license, discord, steam, fivem...).
    -- true also adds the ip: logs end up in Discord channels and third party services, keep it off unless you need it
    includeIp = false,

    discord = {
        name = "TGIANN", -- webhook user name
        avatar = "", -- webhook avatar url
    },

    fivemanage = {
        apiKey = "", -- Fivemanage logs API key (Fivemanage panel > API Keys)
    },

    fivemstats = {
        resource = "tgiann-fivem-stats-script",
    },

    -- Your own log service; used when providers.custom = true
    ---@param entry LogEntry
    custom = function(entry)
        -- example: write it to the server console
        print(("[%s] [%s] %s: %s"):format(entry.dataset, entry.level, entry.channel, entry.message))
    end,
}
