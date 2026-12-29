--[[
	LSPD CCTV network

	/addcctvlspd [name]	Scripter: place a new camera with the 3D editor.
	/showcctvlspd		Scripter: edit cameras, set them online or offline, or delete them.
	/checkcctv			LSPD on duty: list the cameras and watch the ones that are online. The same window has the body
						cams, dash cams and recordings of cams/.

	The CCTVs on the poles of speedcams can be watched too. They come from camera-system, with an ID such as "S4".
]]

local LSPD_FACTION_ID = 1

-- CCTVs always hung straight before the 3D editor existed.
local migrations = {
	"ALTER TABLE `lspd_cctv` ADD `rx` DOUBLE NOT NULL DEFAULT 0, ADD `ry` DOUBLE NOT NULL DEFAULT 0;",
}

local cameras = {} -- [id] = { id, name, area, x, y, z, rx, ry, rz, interior, dimension, online, object }
local speedcamCctvs = {} -- [id] = { id, number, name, area, online, interior, dimension }, and the lens: x, y, z, rotation, pitch
local watched = {} -- [player] = the camera they are watching
local openWindows = {} -- [player] = "watch" or "manage"

-- isPlayerScripter also accepts Trial Scripters; isPlayerLeadScripter starts at the "Scripter" staff rank.
local function isScripter(player)
	return exports.integration:isPlayerLeadScripter(player) == true
end

local function canWatch(player)
	return getElementData(player, "loggedin") == 1
		and tonumber(exports.factions:getCurrentFactionDuty(player) or nil) == LSPD_FACTION_ID
end

local function canUseWindow(player, mode)
	if mode == "manage" then
		return isScripter(player)
	end
	return canWatch(player)
end

local function findCamera(id)
	return speedcamCctvs[id] or cameras[tonumber(id)]
end

-- The speedcams are only for watching, after the others. Scripters manage them with /showspeedcams.
local function getCameraList(mode)
	local list = {}
	for _, camera in pairs(cameras) do
		table.insert(list, { id = camera.id, name = camera.name, area = camera.area, online = camera.online })
	end
	table.sort(list, function(a, b) return a.id < b.id end)

	if mode == "watch" then
		local speedcams = {}
		for _, camera in pairs(speedcamCctvs) do
			table.insert(speedcams, camera)
		end
		table.sort(speedcams, function(a, b) return a.number < b.number end)
		for _, camera in ipairs(speedcams) do
			table.insert(list, { id = camera.id, name = camera.name, area = camera.area, online = camera.online })
		end
	end
	return list
end

-- The tab is the one to show first: "live" or "recordings", or nothing for the CCTVs.
local function openWindow(player, mode, tab)
	openWindows[player] = mode
	triggerClientEvent(player, "lspdcctv:openWindow", resourceRoot, mode, getCameraList(mode), tab)
end

local function closeWindow(player)
	openWindows[player] = nil
	triggerClientEvent(player, "lspdcctv:closeWindow", resourceRoot)
end

local function refreshWindows()
	for player, mode in pairs(openWindows) do
		if canUseWindow(player, mode) then
			triggerClientEvent(player, "lspdcctv:refresh", resourceRoot, getCameraList(mode))
		else
			closeWindow(player)
		end
	end
end

local function spawnCamera(row)
	local camera = {
		id = tonumber(row.id),
		name = tostring(row.name),
		area = tostring(row.area),
		x = tonumber(row.x),
		y = tonumber(row.y),
		z = tonumber(row.z),
		rx = tonumber(row.rx) or 0,
		ry = tonumber(row.ry) or 0,
		rz = Cctv.getModelHeading(tonumber(row.rotation)),
		interior = tonumber(row.interior),
		dimension = tonumber(row.dimension),
		online = tonumber(row.online) == 1,
	}

	camera.object = createObject(Cctv.MODEL, camera.x, camera.y, camera.z, camera.rx, camera.ry, camera.rz)
	if camera.object then
		setElementInterior(camera.object, camera.interior)
		setElementDimension(camera.object, camera.dimension)
		setElementFrozen(camera.object, true)
	end

	cameras[camera.id] = camera
	return camera
end

-- For cams/, which uses the same window
Cctv.canWatch = canWatch

function Cctv.openWindow(player, tab)
	openWindow(player, "watch", tab)
end

function Cctv.closeWindow(player)
	if openWindows[player] then
		closeWindow(player)
	end
end

-- WATCHING

local function showCamera(player, camera)
	Watching.show(player, camera.interior, camera.dimension)
	watched[player] = camera

	local lensX, lensY, lensZ, heading, pitch
	if speedcamCctvs[camera.id] then
		lensX, lensY, lensZ, heading, pitch = camera.x, camera.y, camera.z, camera.rotation, camera.pitch
	else
		lensX, lensY, lensZ, heading, pitch = Cctv.getLens(camera)
	end
	triggerClientEvent(player, "lspdcctv:startView", resourceRoot, {
		id = camera.id,
		name = camera.name,
		area = camera.area,
		x = lensX,
		y = lensY,
		z = lensZ,
		rotation = heading,
		pitch = pitch,
		isScreen = Watching.isScreen(player),
	})
end

local function startWatching(player, camera, isScreen)
	Watching.start(player, camera.interior, camera.dimension, function()
		watched[player] = nil
		triggerClientEvent(player, "lspdcctv:stopView", resourceRoot)
	end, isScreen)
	showCamera(player, camera)
end

-- For the police computer, see cams/s_screen.lua. Returns why it isn't possible, or nil when they are watching.
function Cctv.watchOnScreen(player, id)
	local camera = findCamera(id)
	if not camera or not camera.online then
		return "This CCTV is offline."
	end
	local problem = Watching.getScreenProblem(player, camera.interior, camera.dimension)
	if not problem then
		closeWindow(player)
		startWatching(player, camera, true)
	end
	return problem
end

-- All CCTVs with their places
function Cctv.getScreenList()
	local list = getCameraList("watch")
	for _, entry in ipairs(list) do
		local camera = findCamera(entry.id)
		entry.x, entry.y = camera.x, camera.y
		entry.isInside = camera.interior ~= 0 or camera.dimension ~= 0
	end
	return list
end

local function stopWatching(player, message, unfreezeNow)
	return watched[player] ~= nil and Watching.stop(player, message, unfreezeNow)
end

local function stopWatchersOf(camera, message)
	local players = {}
	for player, watchedCamera in pairs(watched) do
		if watchedCamera == camera then
			table.insert(players, player)
		end
	end
	for _, player in ipairs(players) do
		stopWatching(player, message)
	end
end

addEvent("lspdcctv:view", true)
addEventHandler("lspdcctv:view", resourceRoot, function(cameraID)
	local player = client
	if not player or watched[player] then
		return
	end

	if not canWatch(player) then
		closeWindow(player)
		outputChatBox("Only on-duty LSPD members can access the CCTV network.", player, 255, 0, 0)
		return
	end

	local camera = findCamera(cameraID)
	if not camera or not camera.online then
		outputChatBox("That CCTV is offline.", player, 255, 0, 0)
		return
	end

	local problem = Watching.getProblem(player, "a CCTV")
	if problem then
		outputChatBox(problem, player, 255, 0, 0)
		return
	end

	closeWindow(player)
	startWatching(player, camera)
end)

-- The next or previous online camera in list order, going round at either end.
local function getNeighbourCamera(current, direction)
	local online, position = {}, nil
	for _, entry in ipairs(getCameraList("watch")) do
		if entry.online then
			table.insert(online, entry.id)
			if entry.id == current.id then
				position = #online
			end
		end
	end
	if not position or #online < 2 then
		return nil
	end
	return findCamera(online[(position - 1 + direction) % #online + 1])
end

addEvent("lspdcctv:switch", true)
addEventHandler("lspdcctv:switch", resourceRoot, function(direction)
	local player = client
	local current = player and watched[player]
	if not current then
		return
	end

	-- An admin moved them, so don't pull them back to a camera.
	if not canWatch(player) or not Watching.isInPlace(player) then
		stopWatching(player)
		return
	end

	local camera = getNeighbourCamera(current, direction == -1 and -1 or 1)
	if camera then
		showCamera(player, camera)
	else
		outputChatBox("No other CCTV is online.", player, 255, 194, 14)
	end
end)

addEvent("lspdcctv:stop", true)
addEventHandler("lspdcctv:stop", resourceRoot, function()
	local player = client
	if player and stopWatching(player) and canWatch(player) then
		openWindow(player, "watch")
	end
end)

addEvent("lspdcctv:windowClosed", true)
addEventHandler("lspdcctv:windowClosed", resourceRoot, function()
	if client then
		openWindows[client] = nil
	end
end)

addCommandHandler("checkcctv", function(player)
	if getElementType(player) ~= "player" or Watching.stop(player) then
		return -- they were watching something
	end

	if not canWatch(player) then
		outputChatBox("Only on-duty LSPD members can access the CCTV network.", player, 255, 0, 0)
		return
	end
	openWindow(player, "watch")
end, false, false)

-- SPEEDCAMS

-- camera-system calls this with the CCTVs of all speedcams after each change.
function setSpeedcamCctvs(list)
	speedcamCctvs = {}
	for _, camera in ipairs(list) do
		camera.id = "S" .. camera.number
		speedcamCctvs[camera.id] = camera
	end

	local watchers = {}
	for player, camera in pairs(watched) do
		if type(camera.id) == "string" then
			watchers[player] = camera
		end
	end
	for player, old in pairs(watchers) do
		local camera = speedcamCctvs[old.id]
		if not camera or not camera.online then
			stopWatching(player, "The CCTV signal was lost.")
		else
			watched[player] = camera
			for _, field in ipairs({ "name", "x", "y", "z", "rotation", "pitch" }) do
				if camera[field] ~= old[field] and Watching.isInPlace(player) then
					showCamera(player, camera)
					break
				end
			end
		end
	end
	refreshWindows()
end

addEventHandler("onResourceStart", resourceRoot, function()
	local resource = getResourceFromName("camera-system")
	if resource and getResourceState(resource) == "running" then
		setSpeedcamCctvs(exports["camera-system"]:getSpeedcamCctvs())
	end
end)

-- MANAGING

addCommandHandler("addcctvlspd", function(player, commandName, ...)
	if getElementType(player) ~= "player" or not isScripter(player) then
		return
	end

	if watched[player] then
		outputChatBox("Stop watching the CCTV first.", player, 255, 0, 0)
		return
	end

	local name = table.concat({ ... }, " ")
	if #name > Cctv.MAX_NAME_LENGTH then
		outputChatBox("The CCTV name can't be longer than " .. Cctv.MAX_NAME_LENGTH .. " characters.", player, 255, 0, 0)
		return
	end

	if openWindows[player] then
		closeWindow(player)
	end
	triggerClientEvent(player, "lspdcctv:openEditor", resourceRoot, { name = name })
end, false, false)

addEvent("lspdcctv:edit", true)
addEventHandler("lspdcctv:edit", resourceRoot, function(cameraID)
	local player = client
	local camera = cameras[tonumber(cameraID)]
	if not player or not camera or not isScripter(player) then
		return
	end

	if getElementInterior(player) ~= camera.interior or getElementDimension(player) ~= camera.dimension then
		outputChatBox("That CCTV is in another interior or dimension (" .. camera.area .. "). Go to it first.", player, 255, 0, 0)
		return
	end

	closeWindow(player)
	triggerClientEvent(player, "lspdcctv:openEditor", resourceRoot, {
		id = camera.id,
		name = camera.name,
		x = camera.x, y = camera.y, z = camera.z,
		rx = camera.rx, ry = camera.ry, rz = camera.rz,
	}, camera.object)
end)

-- The name of the area that a place is in. The player is always in the same interior and dimension.
local function getArea(player, place)
	if getElementInterior(player) == 0 and getElementDimension(player) == 0 then
		return getZoneName(place.x, place.y, place.z) .. ", " .. getZoneName(place.x, place.y, place.z, true)
	end
	return exports.global:getElementZoneName(player) or "Unknown"
end

local function finishSaving(player, problem)
	if isElement(player) then
		if problem then
			outputChatBox("The CCTV was not saved: " .. problem .. ".", player, 255, 0, 0)
		end
		triggerClientEvent(player, "lspdcctv:saveResult", resourceRoot, not problem)
	end
end

local function addCamera(player, place)
	local row = {
		name = place.name,
		area = getArea(player, place),
		x = place.x, y = place.y, z = place.z,
		rx = place.rx, ry = place.ry, rotation = Cctv.getLensHeading(place.rz),
		interior = getElementInterior(player),
		dimension = getElementDimension(player),
		online = 1,
	}

	return dbQuery(function(query)
		local result, _, insertID = dbPoll(query, 0)
		if not result or not tonumber(insertID) then
			finishSaving(player, "the database did not accept it")
			return
		end

		row.id = insertID
		local camera = spawnCamera(row)
		refreshWindows()
		finishSaving(player)
		if isElement(player) then
			outputChatBox("CCTV #" .. camera.id .. " added at " .. camera.area .. ". It is online.", player, 0, 255, 0)
			exports.logs:dbLog(player, 4, player, "LSPD CCTV ADDED #" .. camera.id .. " AT " .. camera.area)
		end
	end, exports.mysql:getConn("mta"),
		"INSERT INTO `lspd_cctv` (`name`, `area`, `x`, `y`, `z`, `rx`, `ry`, `rotation`, `interior`, `dimension`, `online`, `created_by`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
		row.name, row.area, row.x, row.y, row.z, row.rx, row.ry, row.rotation, row.interior, row.dimension, row.online, tonumber(getElementData(player, "account:id")) or 0)
end

local function changeCamera(player, camera, place)
	local area = getArea(player, place)

	return dbQuery(function(query)
		if not dbPoll(query, 0) then
			finishSaving(player, "the database did not accept it")
			return
		elseif cameras[camera.id] ~= camera then
			finishSaving(player, "it has been deleted")
			return
		end

		camera.name, camera.area = place.name, area
		camera.x, camera.y, camera.z = place.x, place.y, place.z
		camera.rx, camera.ry, camera.rz = place.rx, place.ry, place.rz
		if isElement(camera.object) then
			setElementPosition(camera.object, camera.x, camera.y, camera.z)
			setElementRotation(camera.object, camera.rx, camera.ry, camera.rz)
		end

		for watcher, watchedCamera in pairs(watched) do
			if watchedCamera == camera and Watching.isInPlace(watcher) then
				showCamera(watcher, camera)
			end
		end
		refreshWindows()
		finishSaving(player)
		if isElement(player) then
			outputChatBox("CCTV #" .. camera.id .. " saved.", player, 0, 255, 0)
			exports.logs:dbLog(player, 4, player, "LSPD CCTV CHANGED #" .. camera.id .. " AT " .. camera.area)
		end
	end, exports.mysql:getConn("mta"),
		"UPDATE `lspd_cctv` SET `name` = ?, `area` = ?, `x` = ?, `y` = ?, `z` = ?, `rx` = ?, `ry` = ?, `rotation` = ? WHERE `id` = ?",
		place.name, area, place.x, place.y, place.z, place.rx, place.ry, Cctv.getLensHeading(place.rz), camera.id)
end

addEvent("lspdcctv:save", true)
addEventHandler("lspdcctv:save", resourceRoot, function(data)
	local player = client
	if not player or not isScripter(player) then
		return
	end

	local place, problem = Cctv.clean(data)
	local camera = place and place.id and cameras[place.id]
	if place and place.id and not camera then
		problem = "it has been deleted"
	elseif camera and (getElementInterior(player) ~= camera.interior or getElementDimension(player) ~= camera.dimension) then
		problem = "it is in another interior or dimension"
	end
	if problem then
		finishSaving(player, problem)
		return
	end

	local isSent
	if camera then
		isSent = changeCamera(player, camera, place)
	else
		isSent = addCamera(player, place)
	end
	if not isSent then
		finishSaving(player, "the database did not accept it")
	end
end)

addCommandHandler("showcctvlspd", function(player)
	if getElementType(player) ~= "player" or not isScripter(player) then
		return
	end

	if watched[player] then
		outputChatBox("Stop watching the CCTV first.", player, 255, 0, 0)
		return
	end
	openWindow(player, "manage")
end, false, false)

addEvent("lspdcctv:setOnline", true)
addEventHandler("lspdcctv:setOnline", resourceRoot, function(cameraID, online)
	local player = client
	local camera = cameras[tonumber(cameraID)]
	if not player or not camera or not isScripter(player) then
		return
	end

	online = online == true
	if camera.online ~= online then
		if not dbExec(exports.mysql:getConn("mta"), "UPDATE `lspd_cctv` SET `online` = ? WHERE `id` = ?", online and 1 or 0, camera.id) then
			outputChatBox("The CCTV could not be updated in the database.", player, 255, 0, 0)
			return
		end

		camera.online = online
		if not online then
			stopWatchersOf(camera, "The CCTV signal was lost.")
		end
		exports.logs:dbLog(player, 4, player, "LSPD CCTV #" .. camera.id .. " SET " .. (online and "ONLINE" or "OFFLINE"))
	end
	refreshWindows()
end)

addEvent("lspdcctv:delete", true)
addEventHandler("lspdcctv:delete", resourceRoot, function(cameraID)
	local player = client
	local camera = cameras[tonumber(cameraID)]
	if not player or not camera or not isScripter(player) then
		return
	end

	if not dbExec(exports.mysql:getConn("mta"), "DELETE FROM `lspd_cctv` WHERE `id` = ?", camera.id) then
		outputChatBox("The CCTV could not be deleted from the database.", player, 255, 0, 0)
		return
	end

	stopWatchersOf(camera, "The CCTV signal was lost.")
	if isElement(camera.object) then
		destroyElement(camera.object)
	end
	cameras[camera.id] = nil

	outputChatBox("CCTV #" .. camera.id .. " deleted.", player, 0, 255, 0)
	exports.logs:dbLog(player, 4, player, "LSPD CCTV DELETED #" .. camera.id .. " AT " .. camera.area)
	refreshWindows()
end)

-- LOSING ACCESS AND CLEANING UP

addEventHandler("onElementDataChange", root, function(key)
	if key ~= "duty" and key ~= "faction" and key ~= "loggedin" then
		return
	end

	if openWindows[source] and not canUseWindow(source, openWindows[source]) then
		closeWindow(source)
	end
	if watched[source] and not canWatch(source) then
		local loggedOut = getElementData(source, "loggedin") ~= 1
		stopWatching(source, not loggedOut and "You are no longer on duty, so the CCTV was disconnected." or nil, loggedOut)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	watched[source] = nil
	openWindows[source] = nil
end)

addEventHandler("onResourceStart", resourceRoot, function(resource)
	local connection = exports.mysql:getConn("mta")
	dbExec(connection, [[
		CREATE TABLE IF NOT EXISTS `lspd_cctv` (
			`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`name` VARCHAR(50) NOT NULL DEFAULT '',
			`area` VARCHAR(100) NOT NULL DEFAULT '',
			`x` DOUBLE NOT NULL,
			`y` DOUBLE NOT NULL,
			`z` DOUBLE NOT NULL,
			`rotation` DOUBLE NOT NULL DEFAULT 0,
			`interior` INT NOT NULL DEFAULT 0,
			`dimension` INT NOT NULL DEFAULT 0,
			`online` TINYINT(1) NOT NULL DEFAULT 1,
			`created_by` INT NOT NULL DEFAULT 0,
			`created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
		)
	]])
	exports.mysql:createMigrations(getResourceName(resource), migrations)

	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not result then
			outputDebugString("[LSPD CCTV] Could not load the cameras from the database.", 1)
			return
		end
		for _, row in ipairs(result) do
			spawnCamera(row)
		end
	end, connection, "SELECT * FROM `lspd_cctv`")
end)
