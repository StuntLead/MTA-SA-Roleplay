--[[
	Hunger and thirst of every character.

	They go down while playing, and thirst also goes down by sprinting. Food and drinks fill them again: item-system calls
	addNeeds. What the player notices of it is in c_needs.lua, the numbers are in g_needs.lua.

	/sethunger [player] [0-100]		Scripter: change the hunger of a player. Without a player: your own.
	/setthirst [player] [0-100]		The same for thirst.

	Nothing changes for players who are dead, AFK, in admin jail or on staff duty.
]]

local SAVE_INTERVAL = 2 * 60 * 1000
local RETRY_DELAY = 30 * 1000

local WARNINGS = {
	hunger = {
		{ 20, "You are getting very hungry. Eat something soon." },
		{ 0, "You are starving and about to black out. Eat something!" },
	},
	thirst = {
		{ 20, "You are getting thirsty. You can't run as far as usual." },
		{ 0, "You are dehydrated. You can only run for a few seconds." },
	},
}

local characters = {} -- [player] = { id, hunger, thirst, shown, paused, unsaved, died, lastReport }. No hunger and thirst while loading.
local lastPulse = getTickCount()

local function isScripter(player)
	return exports.integration:isPlayerLeadScripter(player) == true
end

local function isPaused(player)
	return isPedDead(player) or getElementData(player, "afk") or getElementData(player, "adminjailed")
		or exports.global:isStaffOnDuty(player) or false
end

-- The player's screen only gets whole numbers, and only when they change. 0 is only shown when it is really empty.
local function show(player, character, key)
	local value = math.ceil(character[key])
	if character.shown[key] ~= value then
		character.shown[key] = value
		exports.anticheat:setEld(player, key, value, "one")
	end
end

local function setNeed(player, key, value)
	local character = characters[player]
	local old = character[key]
	character[key] = math.max(0, math.min(100, value))
	character.unsaved = true
	show(player, character, key)

	local message
	for _, warning in ipairs(WARNINGS[key]) do
		if old > warning[1] and character[key] <= warning[1] then
			message = warning[2]
		end
	end
	if message then
		outputChatBox(message, player, 255, 194, 14)
	end
end

local function isLoaded(player)
	return characters[player] and characters[player].hunger ~= nil
end

-- What a player eats or drinks. Both are percentages.
function addNeeds(player, hunger, thirst)
	if not isLoaded(player) then
		return false
	end
	setNeed(player, "hunger", characters[player].hunger + (tonumber(hunger) or 0))
	setNeed(player, "thirst", characters[player].thirst + (tonumber(thirst) or 0))
	return true
end

-- LOADING AND SAVING

local function save(character)
	local mysql = getResourceFromName("mysql")
	if not character.unsaved or not mysql or getResourceState(mysql) ~= "running" then
		return
	end
	character.unsaved = false
	dbExec(exports.mysql:getConn("mta"), [[
		INSERT INTO `character_needs` (`character_id`, `hunger`, `thirst`) VALUES (?, ?, ?)
		ON DUPLICATE KEY UPDATE `hunger` = VALUES(`hunger`), `thirst` = VALUES(`thirst`)
	]], character.id, character.hunger, character.thirst)
end

local function saveAll()
	for _, character in pairs(characters) do
		save(character)
	end
end

local function load(player, id)
	local character = { id = id, shown = {} }
	characters[player] = character

	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not isElement(player) or characters[player] ~= character then
			return -- left or changed character in the meantime
		end
		if not result then
			outputDebugString("[Needs] Could not load the hunger and thirst of character " .. id .. ", trying again.", 2)
			setTimer(function()
				if characters[player] == character then
					characters[player] = nil
				end
			end, RETRY_DELAY, 1)
			return
		end

		local row = result[1] or {}
		character.hunger = tonumber(row.hunger) or 100
		character.thirst = tonumber(row.thirst) or 100
		character.lastReport = getTickCount()
		show(player, character, "hunger")
		show(player, character, "thirst")
	end, exports.mysql:getConn("mta"), "SELECT `hunger`, `thirst` FROM `character_needs` WHERE `character_id` = ?", id)
end

local function unload(player)
	save(characters[player])
	characters[player] = nil
end

-- PLAYING

local function pulse()
	local now = getTickCount()
	local hours = math.min(now - lastPulse, 5000) / 3600000
	lastPulse = now

	for _, player in ipairs(getElementsByType("player")) do
		local id = getElementData(player, "loggedin") == 1 and tonumber(getElementData(player, "dbid")) or 0
		if characters[player] and characters[player].id ~= id then
			unload(player)
			exports.anticheat:setEld(player, "hunger", false, "one")
			exports.anticheat:setEld(player, "thirst", false, "one")
		end

		if id > 0 and not characters[player] then
			load(player, id)
		elseif isLoaded(player) then
			local character = characters[player]
			local paused = isPaused(player)
			if character.paused ~= paused then
				character.paused = paused
				exports.anticheat:setEld(player, "needs:paused", paused, "one")
			end
			if not paused then
				setNeed(player, "hunger", character.hunger - 100 * hours / Needs.HUNGER_HOURS)
				setNeed(player, "thirst", character.thirst - 100 * hours / Needs.THIRST_HOURS)
			end
		end
	end
end

-- The player's game tells how many seconds they sprinted since the last time.
addEvent("needs:sprinted", true)
addEventHandler("needs:sprinted", resourceRoot, function(seconds)
	if not client or not isLoaded(client) or type(seconds) ~= "number" or seconds ~= seconds then
		return
	end
	local character = characters[client]
	local now = getTickCount()
	local longest = (now - character.lastReport) / 1000 + 1
	character.lastReport = now
	if not character.paused then
		setNeed(client, "thirst", character.thirst - math.max(0, math.min(longest, seconds)) * Needs.SPRINT_THIRST)
	end
end)

addEventHandler("onPlayerWasted", root, function()
	if characters[source] then
		characters[source].died = true
	end
end)

addEventHandler("onPlayerSpawn", root, function()
	local character = characters[source]
	if character and character.died then
		character.died = nil
		if isLoaded(source) then
			setNeed(source, "hunger", math.max(Needs.AFTER_DEATH, character.hunger))
			setNeed(source, "thirst", math.max(Needs.AFTER_DEATH, character.thirst))
		end
	end
end)

addEventHandler("onPlayerQuit", root, function()
	if characters[source] then
		unload(source)
	end
end)

addEventHandler("onResourceStop", resourceRoot, saveAll)

addEventHandler("onResourceStart", resourceRoot, function()
	dbExec(exports.mysql:getConn("mta"), [[
		CREATE TABLE IF NOT EXISTS `character_needs` (
			`character_id` INT NOT NULL PRIMARY KEY,
			`hunger` DECIMAL(5,2) NOT NULL DEFAULT 100,
			`thirst` DECIMAL(5,2) NOT NULL DEFAULT 100
		)
	]])
	setTimer(pulse, 1000, 0)
	setTimer(saveAll, SAVE_INTERVAL, 0)
end)

-- COMMANDS

local function addSetCommand(command, key)
	addCommandHandler(command, function(thePlayer, commandName, target, amount)
		if not isScripter(thePlayer) then
			return
		end

		local targetPlayer, targetName = thePlayer, getPlayerName(thePlayer):gsub("_", " ")
		if not amount then
			amount = target
		else
			targetPlayer, targetName = exports.global:findPlayerByPartialNick(thePlayer, target)
			if not targetPlayer then
				return -- findPlayerByPartialNick already told them
			end
		end

		amount = tonumber(amount)
		if not amount or not (amount >= 0 and amount <= 100) then
			outputChatBox("SYNTAX: /" .. commandName .. " [Player Partial Nick / ID] [0-100]", thePlayer, 255, 194, 14)
			outputChatBox("Without a player it changes your own. 100 is full, 0 is empty.", thePlayer, 255, 194, 14)
		elseif not isLoaded(targetPlayer) then
			outputChatBox(targetName .. " isn't playing a character yet.", thePlayer, 255, 0, 0)
		else
			setNeed(targetPlayer, key, amount)
			outputChatBox("The " .. key .. " of " .. targetName .. " is now " .. math.ceil(amount) .. "%.", thePlayer, 0, 255, 0)
			if isPaused(targetPlayer) then
				outputChatBox("They won't notice it while they are on staff duty, AFK, dead or in admin jail.", thePlayer, 255, 194, 14)
			end
			exports.logs:dbLog(thePlayer, 4, targetPlayer, command:upper() .. " " .. amount)
		end
	end, false, false)
end
addSetCommand("sethunger", "hunger")
addSetCommand("setthirst", "thirst")
