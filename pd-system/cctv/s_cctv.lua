--[[
	LSPD CCTV network

	/addcctvlspd [name]	Scripter: place a new camera with the 3D editor.
	/showcctvlspd		Scripter: edit cameras, set them online or offline, or delete them.
	/checkcctv			LSPD on duty: list the cameras and watch the ones that are online.
]]

local LSPD_FACTION_ID = 1

-- Time for the area around the player to load again before they can move.
local UNFREEZE_DELAY = 2000

-- CCTVs always hung straight before the 3D editor existed.
local migrations = {
	"ALTER TABLE `lspd_cctv` ADD `rx` DOUBLE NOT NULL DEFAULT 0, ADD `ry` DOUBLE NOT NULL DEFAULT 0;",
}

local cameras = {} -- [id] = { id, name, area, x, y, z, rx, ry, rz, interior, dimension, online, object }
local sessions = {} -- [player] = what to restore when they stop watching
local openWindows = {} -- [player] = "watch" or "manage"
local unfreezeTimers = {} -- [player] = timer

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

local function getCameraList()
	local list = {}
	for _, camera in pairs(cameras) do
		table.insert(list, { id = camera.id, name = camera.name, area = camera.area, online = camera.online })
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

local function openWindow(player, mode)
	openWindows[player] = mode
	triggerClientEvent(player, "lspdcctv:openWindow", resourceRoot, mode, getCameraList())
end

local function closeWindow(player)
	openWindows[player] = nil
	triggerClientEvent(player, "lspdcctv:closeWindow", resourceRoot)
end

local function refreshWindows()
	local list = getCameraList()
	for player, mode in pairs(openWindows) do
		if canUseWindow(player, mode) then
			triggerClientEvent(player, "lspdcctv:refresh", resourceRoot, list)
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

-- WATCHING

local function cancelUnfreeze(player)
	if not unfreezeTimers[player] then
		return false
	end
	if isTimer(unfreezeTimers[player]) then
		killTimer(unfreezeTimers[player])
	end
	unfreezeTimers[player] = nil
	return true
end

local function isWhereSessionPutThem(player, session)
	return getElementInterior(player) == session.camera.interior and getElementDimension(player) == session.camera.dimension
end

local function showCamera(player, session, camera)
	-- Players only receive what happens in their own dimension, so the watcher has to be in the camera's.
	local moved = camera.interior ~= session.interior or camera.dimension ~= session.dimension
	if moved and not session.moved then
		session.alpha = getElementAlpha(player)
		setElementAlpha(player, 0)
		setElementCollisionsEnabled(player, false)
	end
	setElementInterior(player, camera.interior)
	setElementDimension(player, camera.dimension)
	setCameraInterior(player, camera.interior)
	if session.moved and not moved then
		setElementCollisionsEnabled(player, true)
		setElementAlpha(player, session.alpha)
	end
	session.moved = moved
	session.camera = camera

	local lensX, lensY, lensZ, heading, pitch = Cctv.getLens(camera)
	triggerClientEvent(player, "lspdcctv:startView", resourceRoot, {
		id = camera.id,
		name = camera.name,
		area = camera.area,
		x = lensX,
		y = lensY,
		z = lensZ,
		rotation = heading,
		pitch = pitch,
	})
end

local function startWatching(player, camera)
	local x, y, z = getElementPosition(player)
	local interior, dimension = getElementInterior(player), getElementDimension(player)

	local session = {
		interior = interior,
		dimension = dimension,
		-- A player still waiting to be unfrozen from the last camera was not frozen by anything else.
		frozen = not cancelUnfreeze(player) and isElementFrozen(player),
		moved = false,
	}
	sessions[player] = session

	-- saveplayer-system saves this position instead of the current one, and item-system blocks dropping items.
	setElementData(player, "viewingInterior", { dimension, interior, x, y, z })
	setElementFrozen(player, true)
	showCamera(player, session, camera)
end

local function stopWatching(player, message, unfreezeNow)
	local session = sessions[player]
	if not session then
		return false
	end
	sessions[player] = nil

	removeElementData(player, "viewingInterior")

	if session.moved then
		-- Leave the player alone if something else, such as an admin, has moved them since.
		if isWhereSessionPutThem(player, session) then
			setElementInterior(player, session.interior)
			setElementDimension(player, session.dimension)
		end
		setElementCollisionsEnabled(player, true)
		setElementAlpha(player, session.alpha)
	end
	setCameraInterior(player, getElementInterior(player))
	setCameraTarget(player, player)

	if not session.frozen then
		if unfreezeNow then
			setElementFrozen(player, false)
		else
			unfreezeTimers[player] = setTimer(function()
				unfreezeTimers[player] = nil
				if isElement(player) then
					setElementFrozen(player, false)
				end
			end, UNFREEZE_DELAY, 1)
		end
	end

	triggerClientEvent(player, "lspdcctv:stopView", resourceRoot)
	if message then
		outputChatBox(message, player, 255, 194, 14)
	end
	return true
end

local function stopWatchersOf(camera, message)
	for player, session in pairs(sessions) do
		if session.camera == camera then
			stopWatching(player, message)
		end
	end
end

addEvent("lspdcctv:view", true)
addEventHandler("lspdcctv:view", resourceRoot, function(cameraID)
	local player = client
	if not player or sessions[player] then
		return
	end

	if not canWatch(player) then
		closeWindow(player)
		outputChatBox("Only on-duty LSPD members can access the CCTV network.", player, 255, 0, 0)
		return
	end

	local camera = cameras[tonumber(cameraID)]
	if not camera or not camera.online then
		outputChatBox("That CCTV is offline.", player, 255, 0, 0)
		return
	end

	if isPedDead(player) or getPedOccupiedVehicle(player) then
		outputChatBox("You must be on foot to watch a CCTV.", player, 255, 0, 0)
		return
	end

	-- Already in recon, freecam, TV, an interior preview or something similar.
	if getCameraTarget(player) ~= player or getElementData(player, "viewingInterior") or isElementAttached(player) then
		outputChatBox("You can't watch a CCTV at the moment.", player, 255, 0, 0)
		return
	end

	closeWindow(player)
	startWatching(player, camera)
end)

-- The next or previous online camera in list order, going round at either end.
local function getNeighbourCamera(current, direction)
	local online, position = {}, nil
	for _, entry in ipairs(getCameraList()) do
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
	return cameras[online[(position - 1 + direction) % #online + 1]]
end

addEvent("lspdcctv:switch", true)
addEventHandler("lspdcctv:switch", resourceRoot, function(direction)
	local player = client
	local session = player and sessions[player]
	if not session then
		return
	end

	-- An admin moved them, so don't pull them back to a camera.
	if not canWatch(player) or not isWhereSessionPutThem(player, session) then
		stopWatching(player)
		return
	end

	local camera = getNeighbourCamera(session.camera, direction == -1 and -1 or 1)
	if camera then
		showCamera(player, session, camera)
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
	if getElementType(player) ~= "player" or stopWatching(player) then
		return
	end

	if not canWatch(player) then
		outputChatBox("Only on-duty LSPD members can access the CCTV network.", player, 255, 0, 0)
		return
	end
	openWindow(player, "watch")
end, false, false)

-- MANAGING

addCommandHandler("addcctvlspd", function(player, commandName, ...)
	if getElementType(player) ~= "player" or not isScripter(player) then
		return
	end

	if sessions[player] then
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

		for watcher, session in pairs(sessions) do
			if session.camera == camera and isWhereSessionPutThem(watcher, session) then
				showCamera(watcher, session, camera)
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

	if sessions[player] then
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
	if sessions[source] and not canWatch(source) then
		local loggedOut = getElementData(source, "loggedin") ~= 1
		stopWatching(source, not loggedOut and "You are no longer on duty, so the CCTV was disconnected." or nil, loggedOut)
	end
end)

addEventHandler("onPlayerWasted", root, function()
	stopWatching(source, nil, true)
end)

addEventHandler("onPlayerQuit", root, function()
	cancelUnfreeze(source)
	sessions[source] = nil
	openWindows[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(sessions) do
		stopWatching(player, nil, true)
	end
	for player in pairs(unfreezeTimers) do
		if isElement(player) then
			setElementFrozen(player, false)
		end
	end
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
