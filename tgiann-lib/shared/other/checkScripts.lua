config.defaultInventory = true

---@param scriptName string
---Whether a resource is installed and started
---@param alreadyStart? boolean the resource must have been started before tgiann-lib (an error when it is not)
---@return boolean
tgiLib.ScriptIsStarted = function(scriptName, alreadyStart)
	local status = GetResourceState(scriptName)
	if status == "missing" then return false end
	if alreadyStart and status == "stopped" then
		tgiLib.SpamError(string.format("Please Start %s script before tgiann-lib in server.cfg (If you are not using this script, delete it from the resources folder)", scriptName))
		return false
	end
	return true
end
Export("ScriptIsStarted", tgiLib.ScriptIsStarted)

lib.print.info(string.format("Started withs;"))

local scripts = {
	["qb-target"] = { script = configCore.frameworkConfig.qbTarget, alreadyStart = false },
	["ox_target"] = { script = configCore.frameworkConfig.oxTarget, alreadyStart = false },
	["wasabi_ambulance"] = { script = configCore.frameworkConfig.wasabiAmbulance, alreadyStart = false }
}

local inventory = {
	{ name = "tgiann-inventory", script = configCore.frameworkConfig.tgiannInventoryScriptName, alreadyStart = false },
	{ name = "ox_inventory",     script = configCore.frameworkConfig.oxInventoryScriptName,     alreadyStart = true },
	{ name = "codem-inventory",  script = configCore.frameworkConfig.codemInventoryScriptName,  alreadyStart = true },
	{ name = "origen_inventory", script = configCore.frameworkConfig.origenInventoryScriptName, alreadyStart = true },
	{ name = "core_inventory",   script = configCore.frameworkConfig.coreInventoryScriptName,   alreadyStart = true }
}

lib.print.info(string.format("Language Setting: %s", config.lang))

-- the framework is the one running now: a framework folder left on the server (es_extended on a Qbox server) is
-- installed but stopped and must not be picked. When none runs yet (tgiann-lib ensured before the framework), the
-- installed one is picked so its framework file reports the wrong start order.
local frameworks = {
	configCore.frameworkConfig.aiCoreScriptName,
	configCore.frameworkConfig.esxScriptName,
	configCore.frameworkConfig.qbxScriptName, -- before qb-core: qbx_core provides qb-core
	configCore.frameworkConfig.koraScriptName, -- before qb-core: kora_core provides qb-core
	configCore.frameworkConfig.qbScriptName,
}

---@return string?
local function pickFramework()
	for i = 1, #frameworks do
		local state = GetResourceState(frameworks[i])
		if state == "started" or state == "starting" then return frameworks[i] end
	end
	for i = 1, #frameworks do
		if GetResourceState(frameworks[i]) ~= "missing" then return frameworks[i] end
	end
end

local framework = pickFramework()

if framework == configCore.frameworkConfig.aiCoreScriptName then
	config.framework = "aicore"
	lib.print.info(configCore.frameworkConfig.aiCoreScriptName)
	if not AiLib then tgiLib.SpamError("Start ai-lib before tgiann-lib in server.cfg") end
elseif framework == configCore.frameworkConfig.esxScriptName then
	config.framework = "esx"
	lib.print.info(configCore.frameworkConfig.esxScriptName)
elseif framework == configCore.frameworkConfig.qbxScriptName then
	config.framework = "qb"
	config.qbx = true
	lib.print.info(configCore.frameworkConfig.qbxScriptName)
elseif framework == configCore.frameworkConfig.koraScriptName then
	-- Kora answers as qb-core (QBCore object, events, zero-based grades); config.kora marks where its storage differs
	config.framework = "qb"
	config.kora = true
	lib.print.info(configCore.frameworkConfig.koraScriptName)
elseif framework == configCore.frameworkConfig.qbScriptName then
	config.framework = "qb"
	if GetConvar('qbx:enablebridge', 'true') == 'false' then
		return tgiLib.SpamError("qbx:enablebridge convar not true (https://docs.qbox.re/resources/qbx_core/convars#qbxenablebridge)")
	end
	lib.print.info(configCore.frameworkConfig.qbScriptName)
else
	config.framework = false
	lib.print.error("Started without any framework")
end

if tgiLib.ScriptIsStarted(configCore.frameworkConfig.oxMysqlScriptName) then
	config.mysql = "oxmysql"
	lib.print.info(configCore.frameworkConfig.oxMysqlScriptName)
elseif tgiLib.ScriptIsStarted("mysql-async") then
	tgiLib.SpamError("TGIANN scripts no longer uses MySQL-async! Please Use oxmysql! oxmysql is compatible with mysql async scripts (https://docs.tgiann.com/main/switching-from-mysql-async-to-oxmysql)")
else
	lib.print.info("Started without any SQL Script")
end

for script, data in pairs(scripts) do
	local isStarted = tgiLib.ScriptIsStarted(data.script, data.alreadyStart)
	if isStarted then
		config[script] = true
		lib.print.info(script)
	end
end

if not configCore.custom.customInventory then
	-- ai-core reaches every other inventory through its own inventory layer (its ai-inventory also answers as ox_inventory)
	if config.framework == "aicore" then inventory = { inventory[1] } end
	for _, data in pairs(inventory) do
		local isStarted = tgiLib.ScriptIsStarted(data.script, data.alreadyStart)
		if isStarted then
			config.defaultInventory = false
			config[data.name] = true
			lib.print.info(data.script)
			break
		end
	end
end
