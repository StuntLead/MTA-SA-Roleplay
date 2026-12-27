--[[
	Recordings of body cams and dash cams: replaying the last three minutes, saving them, and giving them to the LSPD.

	Owners do this with the Dash Cam app on their phone, officers with the CCTV window. A recording belongs to a character,
	is in the archive of the LSPD, or both. It is deleted from the database when it is in neither.
]]

local MAX_OWN = 10 -- saved recordings of one character
local MAX_ARCHIVE = 200 -- in the archive of the LSPD
local WAIT = 2000 -- between two uses of the memory or the database by one player
local SPEED = 400000 -- bytes per second to a player who watches
local REPLAY_DIMENSION = 64000 -- everyone has their own from here, so that no real cars and people are in the replay

local replays = {} -- [player] = { number, slot, isPolice }
local replayNumber = 0
local lastUse = {} -- [player] = ticks

local function getConnection()
	return exports.mysql:getConn("mta")
end

local function getCharacter(player)
	return tonumber(getElementData(player, "dbid")) or 0
end

-- False if the player asked for something else a moment ago
local function isAllowedNow(player)
	if getTickCount() - (lastUse[player] or -WAIT) < WAIT then
		return false
	end
	lastUse[player] = getTickCount()
	return true
end

-- REPLAYS

-- What was said, the way this player understands the languages
local function getLinesFor(player, lines)
	local skills, result = {}, {}
	for i, line in ipairs(lines or {}) do
		local language, message = line[4], tostring(line[5])
		if language and language > 0 then
			skills[language] = skills[language] or tonumber(exports["language-system"]:getSkillFromLanguage(player, language)) or 0
			message = message:gsub("%a", function(letter)
				if math.random(100) > skills[language] then
					return string.char(math.random(0, 25) + (letter:match("%u") and 65 or 97))
				end
			end)
		end
		result[i] = { line[1], line[2], line[3], message, line[6] }
	end
	return result
end

local function getFreeSlot()
	local isUsed = {}
	for _, replay in pairs(replays) do
		isUsed[replay.slot] = true
	end
	local slot = 1
	while isUsed[slot] do
		slot = slot + 1
	end
	return slot
end

-- Returns why it isn't possible, or nil when it starts
local function startReplay(player, info, text, isPolice)
	local problem = Watching.getProblem(player, "a recording")
	if problem then
		return problem
	end

	replayNumber = replayNumber + 1
	local number = replayNumber
	replays[player] = { number = number, slot = getFreeSlot(), isPolice = isPolice }
	Watching.start(player, info.interior, REPLAY_DIMENSION + replays[player].slot, function()
		replays[player] = nil
		triggerClientEvent(player, "cams:stopReplay", resourceRoot, number)
	end)
	triggerClientEvent(player, "cams:prepareReplay", resourceRoot, number)
	triggerLatentClientEvent(player, "cams:startReplay", SPEED, false, resourceRoot, number, {
		kind = info.kind,
		name = info.name,
		area = info.area,
		start = info.start,
		seconds = info.seconds,
		actors = info.actors,
		lines = getLinesFor(player, info.lines),
	}, text)
end

local function stopReplay(player, message, unfreezeNow)
	return replays[player] ~= nil and Watching.stop(player, message, unfreezeNow)
end

addEvent("cams:stopReplay", true)
addEventHandler("cams:stopReplay", resourceRoot, function()
	local player = client
	local replay = player and replays[player]
	if replay then
		local isPolice, isSaved = replay.isPolice, replay.isSaved
		stopReplay(player)
		if isPolice and Cctv.canWatch(player) then
			Cctv.openWindow(player, isSaved and "recordings" or "live")
		end
	end
end)

-- The last three minutes of a camera
local function replayMemory(player, camera, asOwner)
	if not Cams.canSee(player, camera, asOwner) then
		return "That camera is not available."
	end
	local info, text = Recorder.build(camera, Cams.getName(camera), Cams.getArea(camera))
	if not info then
		return "This camera has not recorded anything yet."
	end
	return startReplay(player, info, text, not asOwner)
end

-- THE DATABASE

-- Calls onDone with why it was not saved, or with nil
local function saveRecording(player, camera, asOwner, onDone)
	if not Cams.canSee(player, camera, asOwner) then
		return onDone("That camera is not available.")
	end
	local info, text = Recorder.build(camera, Cams.getName(camera), Cams.getArea(camera))
	if not info then
		return onDone("This camera has not recorded anything yet.")
	end
	local owner, name = asOwner and getCharacter(player) or 0, getPlayerName(player):gsub("_", " ")

	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not result then
			return onDone("The recording could not be saved.")
		elseif tonumber(result[1].amount) >= (asOwner and MAX_OWN or MAX_ARCHIVE) then
			return onDone(asOwner and "You have " .. MAX_OWN .. " recordings already. Delete one first."
				or "The archive is full. A leader of the LSPD has to delete recordings first.")
		end
		dbQuery(function(insertQuery)
			if not dbPoll(insertQuery, 0) then
				return onDone("The recording could not be saved.")
			end
			if isElement(player) then
				exports.logs:dbLog(player, 4, player, "SAVED A RECORDING OF " .. info.name)
			end
			onDone()
		end, getConnection(),
			"INSERT INTO `cam_recordings` (`owner`, `lspd`, `given_by`, `kind`, `name`, `area`, `recorded`, `seconds`, `data`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
			owner, asOwner and 0 or 1, asOwner and "" or name, info.kind, info.name, info.area, info.start, info.seconds, toJSON(info, true) .. "\n" .. text)
	end, getConnection(), "SELECT COUNT(*) AS `amount` FROM `cam_recordings` WHERE " .. (asOwner and "`owner` = ?" or "`lspd` = ?"), asOwner and owner or 1)
end

-- Calls onDone with a list, the newest first
local function getRecordings(condition, value, onDone)
	dbQuery(function(query)
		local list = {}
		for i, row in ipairs(dbPoll(query, 0) or {}) do
			list[i] = {
				id = tonumber(row.id),
				kind = tostring(row.kind),
				name = tostring(row.name),
				area = tostring(row.area),
				givenBy = tostring(row.given_by or ""),
				recorded = tonumber(row.recorded),
				seconds = tonumber(row.seconds),
				isGiven = tonumber(row.lspd) == 1,
			}
		end
		onDone(list)
	end, getConnection(), "SELECT `id`, `kind`, `name`, `area`, `given_by`, `recorded`, `seconds`, `lspd` FROM `cam_recordings` WHERE " .. condition .. " ORDER BY `id` DESC LIMIT " .. MAX_ARCHIVE, value)
end

local function watchRecording(player, id, asOwner, onDone)
	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not isElement(player) then
			return
		elseif not asOwner and not Cctv.canWatch(player) then
			return onDone("Only on-duty LSPD members can watch that.")
		elseif not result or not result[1] then
			return onDone("That recording does not exist anymore.")
		end
		local json, text = tostring(result[1].data):match("^([^\n]*)\n(.*)$")
		local info = json and fromJSON(json)
		if not info then
			return onDone("That recording is damaged.")
		end
		local problem = startReplay(player, info, text, not asOwner)
		if not problem then
			replays[player].isSaved = true
		end
		onDone(problem)
	end, getConnection(), "SELECT `data` FROM `cam_recordings` WHERE `id` = ? AND " .. (asOwner and "`owner` = ?" or "`lspd` = ?"), tonumber(id) or 0, asOwner and getCharacter(player) or 1)
end

local function removeForgotten()
	dbExec(getConnection(), "DELETE FROM `cam_recordings` WHERE `owner` = 0 AND `lspd` = 0")
end

-- THE CCTV WINDOW

local function sendArchive(player)
	getRecordings("`lspd` = ?", 1, function(list)
		if isElement(player) and Cctv.canWatch(player) then
			local _, _, isLeader = exports.factions:isPlayerInFaction(player, Cams.LSPD)
			triggerClientEvent(player, "cams:recordings", resourceRoot, list, isLeader == true)
		end
	end)
end

local function tellResult(player, problem, success)
	if isElement(player) and (problem or success) then
		outputChatBox(problem or success, player, problem and 255 or 0, problem and 0 or 255, 0)
	end
end

addEvent("cams:recordings", true)
addEventHandler("cams:recordings", resourceRoot, function()
	if client and Cctv.canWatch(client) then
		sendArchive(client)
	end
end)

addEvent("cams:replay", true)
addEventHandler("cams:replay", resourceRoot, function(camera)
	local player = client
	if not player then
		return
	elseif not isAllowedNow(player) then
		return tellResult(player, "Wait a moment.")
	end
	local problem = replayMemory(player, camera, false)
	if problem then
		tellResult(player, problem)
	else
		Cctv.closeWindow(player)
	end
end)

addEvent("cams:save", true)
addEventHandler("cams:save", resourceRoot, function(camera)
	local player = client
	if not player then
		return
	elseif not isAllowedNow(player) then
		return tellResult(player, "Wait a moment.")
	end
	saveRecording(player, camera, false, function(problem)
		tellResult(player, problem, "The last 3 minutes of this camera are saved in the Recordings tab.")
		if not problem and isElement(player) then
			sendArchive(player)
		end
	end)
end)

addEvent("cams:watchRecording", true)
addEventHandler("cams:watchRecording", resourceRoot, function(id)
	local player = client
	if not player or not Cctv.canWatch(player) then
		return
	elseif not isAllowedNow(player) then
		return tellResult(player, "Wait a moment.")
	end
	watchRecording(player, id, false, function(problem)
		if problem then
			tellResult(player, problem)
		else
			Cctv.closeWindow(player)
		end
	end)
end)

addEvent("cams:deleteRecording", true)
addEventHandler("cams:deleteRecording", resourceRoot, function(id)
	local player = client
	id = tonumber(id)
	if not player or not id or not Cctv.canWatch(player) then
		return
	end
	local _, _, isLeader = exports.factions:isPlayerInFaction(player, Cams.LSPD)
	if not isLeader then
		tellResult(player, "Only leaders of the LSPD can delete recordings.")
		return
	end
	dbExec(getConnection(), "UPDATE `cam_recordings` SET `lspd` = 0 WHERE `id` = ?", id)
	removeForgotten()
	exports.logs:dbLog(player, 4, player, "DELETED CAM RECORDING #" .. id .. " OF THE LSPD")
	sendArchive(player)
end)

-- THE PHONE

local function sendApp(player)
	getRecordings("`owner` = ?", getCharacter(player), function(list)
		if isElement(player) and getElementData(player, "loggedin") == 1 then
			triggerClientEvent(player, "dashcam:app", player, Cams.getOwnList(player), list)
		end
	end)
end

-- Tells the app how it went. It closes itself when the player starts to watch something.
local function answer(player, problem, success, isWatching)
	if isElement(player) then
		triggerClientEvent(player, "dashcam:answer", player, problem or success, problem ~= nil, isWatching and not problem)
	end
end

local function addPhoneEvent(name, handler)
	addEvent(name, true)
	addEventHandler(name, root, function(...)
		if client and getElementData(client, "loggedin") == 1 and getCharacter(client) > 0 then
			handler(client, ...)
		end
	end)
end

addPhoneEvent("dashcam:open", sendApp)

addPhoneEvent("dashcam:live", function(player, camera)
	answer(player, Cams.watch(player, camera, true), nil, true)
end)

addPhoneEvent("dashcam:replay", function(player, camera)
	if isAllowedNow(player) then
		answer(player, replayMemory(player, camera, true), nil, true)
	else
		answer(player, "Wait a moment.")
	end
end)

addPhoneEvent("dashcam:save", function(player, camera)
	if not isAllowedNow(player) then
		return answer(player, "Wait a moment.")
	end
	saveRecording(player, camera, true, function(problem)
		answer(player, problem, "The last 3 minutes are saved.")
		if not problem and isElement(player) then
			sendApp(player)
		end
	end)
end)

addPhoneEvent("dashcam:watch", function(player, id)
	if not isAllowedNow(player) then
		return answer(player, "Wait a moment.")
	end
	watchRecording(player, id, true, function(problem)
		answer(player, problem, nil, true)
	end)
end)

addPhoneEvent("dashcam:give", function(player, id)
	local name = getPlayerName(player):gsub("_", " ")
	getRecordings("`owner` = " .. getCharacter(player) .. " AND `id` = ?", tonumber(id) or 0, function(list)
		local recording = list[1]
		if not isElement(player) then
			return
		elseif not recording then
			return answer(player, "That recording does not exist anymore.")
		elseif recording.isGiven then
			return answer(player, "The LSPD has that recording already.")
		end
		getRecordings("`lspd` = ?", 1, function(archive)
			if #archive >= MAX_ARCHIVE then
				return answer(player, "The LSPD can't take more recordings at the moment.")
			end
			dbExec(getConnection(), "UPDATE `cam_recordings` SET `lspd` = 1, `given_by` = ? WHERE `id` = ?", name, recording.id)
			for _, officer in ipairs(getElementsByType("player")) do
				if Cctv.canWatch(officer) then
					outputChatBox("[LSPD] " .. name .. " sent a dash cam recording: " .. recording.name .. ", " .. recording.area .. ". Watch it with /checkcctv, Recordings.", officer, 100, 180, 255)
				end
			end
			if isElement(player) then
				exports.logs:dbLog(player, 4, player, "GAVE CAM RECORDING #" .. recording.id .. " TO THE LSPD")
				answer(player, nil, "The LSPD has the recording now.")
				sendApp(player)
			end
		end)
	end)
end)

addPhoneEvent("dashcam:delete", function(player, id)
	dbExec(getConnection(), "UPDATE `cam_recordings` SET `owner` = 0 WHERE `id` = ? AND `owner` = ?", tonumber(id) or 0, getCharacter(player))
	removeForgotten()
	answer(player, nil, "The recording is deleted.")
	sendApp(player)
end)

-- LOSING ACCESS AND CLEANING UP

addEventHandler("onElementDataChange", root, function(key)
	if key ~= "duty" and key ~= "faction" and key ~= "loggedin" then
		return
	end
	local replay = replays[source]
	if replay then
		local isLoggedOut = getElementData(source, "loggedin") ~= 1
		if isLoggedOut or replay.isPolice and not Cctv.canWatch(source) then
			stopReplay(source, nil, isLoggedOut)
		end
	end
end)

addEventHandler("onPlayerQuit", root, function()
	replays[source], lastUse[source] = nil, nil
end)

addEventHandler("onResourceStart", resourceRoot, function()
	dbExec(getConnection(), [[
		CREATE TABLE IF NOT EXISTS `cam_recordings` (
			`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`owner` INT NOT NULL DEFAULT 0,
			`lspd` TINYINT(1) NOT NULL DEFAULT 0,
			`given_by` VARCHAR(50) NOT NULL DEFAULT '',
			`kind` VARCHAR(10) NOT NULL DEFAULT 'dash',
			`name` VARCHAR(100) NOT NULL DEFAULT '',
			`area` VARCHAR(150) NOT NULL DEFAULT '',
			`recorded` INT NOT NULL DEFAULT 0,
			`seconds` INT NOT NULL DEFAULT 0,
			`data` MEDIUMTEXT NOT NULL,
			`created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
			INDEX (`owner`),
			INDEX (`lspd`)
		)
	]])
end)
