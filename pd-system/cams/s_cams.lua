--[[
	Body cams, dash cams and drones: which ones there are, who can see them, and watching them live.

	/bodycam	LSPD on duty: turns the own body cam on or off.
	/checkcctv	LSPD on duty: the window with the CCTVs also has the body cams, the dash cams of LSPD cars and recordings.

	Every LSPD car has a dash cam. Other cars need the dash cam item (Cams.ITEM) in their inventory, and only their owner
	sees the pictures, with the Dash Cam app on their phone. For a faction's car that is the leader of the faction.

	A camera is simply the element that has it: a player with a body cam, a vehicle with a dash cam or a drone.
]]

local SCAN_INTERVAL = 3000
local CHECK_INTERVAL = 500
local BODY_CAM_WAIT = 2000 -- between turning it on and off

local bodyCams = {} -- [player] = true
local dashCams = {} -- [vehicle] = true
local installed = {} -- [vehicle ID] = true when it has the dash cam item
local live = {} -- [player] = { camera = element, isOwner = watches their own car with the phone }
local lastBodyCamUse = {} -- [player] = ticks

local isOnDuty = Cctv.canWatch

local function isLSPDCar(vehicle)
	return tonumber(getElementData(vehicle, "faction")) == Cams.LSPD
end

local function hasDashCam(vehicle)
	return isLSPDCar(vehicle) or installed[tonumber(getElementData(vehicle, "dbid"))] == true
end

function Cams.isOwner(player, vehicle)
	local faction = tonumber(getElementData(vehicle, "faction")) or -1
	if faction > 0 then
		local _, _, isLeader = exports.factions:isPlayerInFaction(player, faction)
		return isLeader == true
	end
	local id = tonumber(getElementData(player, "dbid"))
	return id ~= nil and id > 0 and tonumber(getElementData(vehicle, "owner")) == id
end

-- Can this player watch this camera, as an officer or as the owner of the car?
function Cams.canSee(player, camera, asOwner)
	if not isElement(camera) or getElementData(player, "loggedin") ~= 1 then
		return false
	end
	local kind = getElementType(camera)
	if asOwner then
		return kind == "vehicle" and not isLSPDCar(camera) and hasDashCam(camera) and Cams.isOwner(player, camera)
	elseif not isOnDuty(player) then
		return false
	end
	return kind == "player" and bodyCams[camera] == true or kind == "vehicle" and isLSPDCar(camera) or kind == "drone" and Drones.exists(camera)
end

function Cams.isWatching(player, camera)
	return live[player] ~= nil and live[player].camera == camera
end

function Cams.getName(camera)
	if getElementType(camera) == "player" then
		return (getPlayerName(camera):gsub("_", " "))
	elseif Cams.isDrone(camera) then
		return "Drone of " .. Drones.getName(camera)
	end
	local plate = getElementData(camera, "plate")
	return exports.global:getVehicleName(camera) .. (plate and " (" .. tostring(plate) .. ")" or "")
end

function Cams.getArea(camera)
	return exports.global:getElementZoneName(camera) or "Unknown"
end

local function isInUse(camera)
	if Cams.isDrone(camera) then
		return Drones.isFlying(camera)
	end
	return getElementType(camera) == "player" or next(getVehicleOccupants(camera) or {}) ~= nil
end

local function getDroneEntry(camera)
	return {
		camera = camera,
		id = 0,
		kind = "Drone",
		name = Drones.getName(camera),
		area = Cams.getArea(camera),
		isInUse = isInUse(camera),
		status = Drones.getStatus(camera),
		seconds = Recorder.getSeconds(camera),
	}
end

local function getEntry(camera)
	if Cams.isDrone(camera) then
		return getDroneEntry(camera)
	end
	local isBody, isHelicopter = getElementType(camera) == "player", HeliCam.isIn(camera)
	return {
		camera = camera,
		id = tonumber(getElementData(camera, "dbid")) or 0,
		kind = isBody and "Body cam" or isHelicopter and "Helicopter" or "Dash cam",
		name = Cams.getName(camera),
		area = Cams.getArea(camera),
		isInUse = isInUse(camera),
		status = isBody and (getPedOccupiedVehicle(camera) and "In a car" or "On foot") or not isInUse(camera) and "Parked"
			or isHelicopter and (HeliCam.isInUse(camera) and "Camera in use" or "Flying") or "Driving",
		seconds = Recorder.getSeconds(camera),
	}
end

local KIND_ORDER = { ["Drone"] = 1, ["Helicopter"] = 2, ["Body cam"] = 3, ["Dash cam"] = 4 }

local function sortEntries(list)
	table.sort(list, function(a, b)
		if a.kind ~= b.kind then
			return KIND_ORDER[a.kind] < KIND_ORDER[b.kind]
		elseif a.isInUse ~= b.isInUse then
			return a.isInUse
		elseif a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return list
end

-- The drones, body cams and dash cams of the LSPD
function Cams.getPoliceList()
	local list = {}
	for _, drone in ipairs(Drones.getAll()) do
		list[#list + 1] = getEntry(drone)
	end
	for player in pairs(bodyCams) do
		list[#list + 1] = getEntry(player)
	end
	for vehicle in pairs(dashCams) do
		if isElement(vehicle) and isLSPDCar(vehicle) then
			list[#list + 1] = getEntry(vehicle)
		end
	end
	return sortEntries(list)
end

-- The cars of a player that have a dash cam
function Cams.getOwnList(player)
	local list = {}
	for vehicle in pairs(dashCams) do
		if Cams.canSee(player, vehicle, true) then
			list[#list + 1] = getEntry(vehicle)
		end
	end
	return sortEntries(list)
end

local function findCameras()
	dashCams = {}
	local cameras = {}
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		if hasDashCam(vehicle) then
			dashCams[vehicle], cameras[vehicle] = true, true
		end
	end
	for player in pairs(bodyCams) do
		cameras[player] = true
	end
	for _, drone in ipairs(Drones.getAll()) do
		cameras[drone] = true
	end
	Recorder.setCameras(cameras)
end
Cams.refresh = findCameras

-- WATCHING LIVE

-- Used by the client for as long as it doesn't have the car or officer itself, because they are too far away
local function getPlace(camera)
	if Cams.isDrone(camera) then
		local x, y, z, heading, pitch = Drones.getPlace(camera)
		return { x = x, y = y, z = z, rx = pitch, ry = 0, rz = heading }
	end
	local x, y, z = getElementPosition(camera)
	local rx, ry, rz = getElementRotation(camera)
	return { x = x, y = y, z = z, rx = rx, ry = ry, rz = rz }
end

local function showLive(player, camera)
	local session = live[player]
	session.camera = camera
	local isBody, isDrone = getElementType(camera) == "player", Cams.isDrone(camera)
	Watching.show(player, getElementInterior(camera), getElementDimension(camera))
	triggerClientEvent(player, "cams:startLive", resourceRoot, {
		camera = camera,
		place = getPlace(camera),
		isBody = isBody,
		isDrone = isDrone,
		title = isDrone and "LSPD DRONE" or HeliCam.isIn(camera) and "LSPD HELICOPTER" or isBody and "LSPD BODY CAM" or session.isOwner and "DASH CAM" or "LSPD DASH CAM",
		name = Cams.getName(camera),
		area = Cams.getArea(camera),
		isScreen = Watching.isScreen(player),
	})
end

-- isScreen: on the screen of a police computer. Returns why it isn't possible, or nil when they are watching
function Cams.watch(player, camera, asOwner, isScreen)
	if not Cams.canSee(player, camera, asOwner) then
		return "That camera is not available."
	elseif camera == player then
		return "That is your own body cam."
	elseif Cams.isDrone(camera) and not Drones.isFlying(camera) then
		return "The drone has landed. You can still replay or save its last 3 minutes."
	end
	local problem
	if isScreen then
		problem = Watching.getScreenProblem(player, getElementInterior(camera), getElementDimension(camera))
	else
		problem = Watching.getProblem(player, "a camera")
	end
	if problem then
		return problem
	end

	live[player] = { isOwner = asOwner }
	Watching.start(player, getElementInterior(camera), getElementDimension(camera), function()
		live[player] = nil
		triggerClientEvent(player, "cams:stopLive", resourceRoot)
	end, isScreen)
	showLive(player, camera)
	exports.logs:dbLog(player, 4, { player, camera }, "WATCHED THE CAM OF " .. Cams.getName(camera))
end

local function stopLive(player, message, unfreezeNow)
	return live[player] ~= nil and Watching.stop(player, message, unfreezeNow)
end

local function checkLive()
	local players = {}
	for player in pairs(live) do
		players[#players + 1] = player
	end
	for _, player in ipairs(players) do
		local session = live[player]
		local camera = session.camera
		if not Watching.isInPlace(player) then
			stopLive(player) -- an admin moved them
		elseif not Cams.canSee(player, camera, session.isOwner) then
			stopLive(player, "The signal of the camera was lost.")
		elseif Cams.isDrone(camera) and not Drones.isFlying(camera) then
			stopLive(player, Drones.getStatus(camera) == "Landed" and "The drone has landed." or "The signal of the drone was lost.")
		elseif not Watching.canShow(player, getElementInterior(camera), getElementDimension(camera)) then
			stopLive(player, "The camera went into a building. Watch it on a computer at a desk, not in a car.")
		else
			if getElementInterior(camera) ~= getElementInterior(player) or getElementDimension(camera) ~= getElementDimension(player) then
				Watching.show(player, getElementInterior(camera), getElementDimension(camera))
			end
			triggerClientEvent(player, "cams:place", resourceRoot, camera, getPlace(camera))
		end
	end
end

addEvent("cams:switch", true)
addEventHandler("cams:switch", resourceRoot, function(direction)
	local player = client
	local session = player and live[player]
	if not session or not Watching.isInPlace(player) then
		return
	end

	local list, position = {}, nil
	for _, entry in ipairs(session.isOwner and Cams.getOwnList(player) or Cams.getPoliceList()) do
		if entry.camera == session.camera or entry.camera ~= player and (entry.isInUse or session.isOwner) then
			list[#list + 1] = entry.camera
			if entry.camera == session.camera then
				position = #list
			end
		end
	end
	if not position or #list < 2 then
		outputChatBox("There is no other camera to switch to.", player, 255, 194, 14)
		return
	end
	showLive(player, list[(position - 1 + (direction == -1 and -1 or 1)) % #list + 1])
end)

addEvent("cams:stop", true)
addEventHandler("cams:stop", resourceRoot, function()
	local player = client
	local session = player and live[player]
	if session then
		local isOwner = session.isOwner
		stopLive(player)
		if not isOwner and isOnDuty(player) then
			Cctv.openWindow(player, "live")
		end
	end
end)

-- THE TAB OF THE CCTV WINDOW

addEvent("cams:list", true)
addEventHandler("cams:list", resourceRoot, function()
	if client and isOnDuty(client) then
		triggerClientEvent(client, "cams:list", resourceRoot, Cams.getPoliceList())
	end
end)

addEvent("cams:view", true)
addEventHandler("cams:view", resourceRoot, function(camera)
	local player = client
	if not player then
		return
	end
	local problem = Cams.watch(player, camera, false)
	if problem then
		outputChatBox(problem, player, 255, 0, 0)
	else
		Cctv.closeWindow(player)
	end
end)

-- BODY CAMS

local function setBodyCam(player, isOn)
	bodyCams[player] = isOn or nil
	triggerClientEvent(player, "cams:bodyCam", resourceRoot, isOn)
	findCameras()
	if isOn then
		Recorder.step() -- so that the memory starts right away
	end
	exports.logs:dbLog(player, 4, player, "BODY CAM " .. (isOn and "ON" or "OFF"))
end

addCommandHandler("bodycam", function(player)
	if getElementType(player) ~= "player" or getElementData(player, "loggedin") ~= 1 then
		return
	elseif not bodyCams[player] and not isOnDuty(player) then
		outputChatBox("Only on-duty LSPD members have a body cam.", player, 255, 0, 0)
		return
	elseif isPedDead(player) then
		return
	elseif getTickCount() - (lastBodyCamUse[player] or -BODY_CAM_WAIT) < BODY_CAM_WAIT then
		return
	end
	lastBodyCamUse[player] = getTickCount()

	local isOn = not bodyCams[player]
	setBodyCam(player, isOn)
	triggerEvent("sendAme", player, isOn and "presses a button on their body cam, a red light turns on." or "presses a button on their body cam, the red light turns off.")
	if isOn then
		outputChatBox("Your body cam is on. Officers on duty can watch it with /checkcctv, and save the last 3 minutes. Type /bodycam to turn it off.", player, 0, 255, 0)
	else
		outputChatBox("Your body cam is off.", player, 255, 194, 14)
	end
end, false, false)

-- SOUND

--[[
	chat-system tells what someone says in the local chat. Watchers of a camera nearby see it in their chat, and recordings
	keep it. closedVehicle is the car of the speaker when its windows are up: then only a camera in that car hears it.
]]
addEvent("chat:said", false)
addEventHandler("chat:said", root, function(name, message, language, languageName, range, isShout, closedVehicle)
	local speaker = source
	local x, y, z = getElementPosition(speaker)
	local interior, dimension = getElementInterior(speaker), getElementDimension(speaker)
	name, languageName = tostring(name or "Someone"), tostring(languageName or "?")

	local function canHear(camera)
		if not isElement(camera) or Cams.isDrone(camera) then -- a drone has no microphone, its rotors are too loud
			return false
		elseif closedVehicle then
			return camera == closedVehicle or getElementType(camera) == "player" and getPedOccupiedVehicle(camera) == closedVehicle
		elseif getElementInterior(camera) ~= interior or getElementDimension(camera) ~= dimension then
			return false
		end
		local cameraX, cameraY, cameraZ = getElementPosition(camera)
		return getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ) < range
	end

	local listeners = {}
	for player, session in pairs(live) do
		if player ~= speaker and canHear(session.camera) then
			local ownX, ownY, ownZ = getElementPosition(player)
			local isNear = not closedVehicle and getElementInterior(player) == interior and getElementDimension(player) == dimension
				and getDistanceBetweenPoints3D(x, y, z, ownX, ownY, ownZ) < range
			if not isNear then -- or they see it already
				listeners[#listeners + 1] = player
			end
		end
	end
	for _, player in ipairs(listeners) do
		local text = exports["language-system"]:applyLanguage(speaker, player, message, language) or message
		outputChatBox("[CAM] [" .. languageName .. "] " .. name .. (isShout and " shouts: " .. text .. "!" or " says: " .. text), player, 175, 200, 225)
	end
	if #listeners > 0 and getElementType(speaker) == "player" then
		exports.logs:dbLog(speaker, 7, listeners, "[CAM] " .. languageName .. ": " .. message)
	end

	for _, cameras in ipairs({ dashCams, bodyCams }) do
		for camera in pairs(cameras) do
			if Recorder.isListening(camera) and canHear(camera) then
				Recorder.hear(camera, { name = name, languageName = languageName, language = tonumber(language) or 0, message = message, isShout = isShout })
			end
		end
	end
end)

-- LOSING ACCESS AND CLEANING UP

addEventHandler("onElementDataChange", root, function(key)
	if (key ~= "duty" and key ~= "faction" and key ~= "loggedin") or getElementType(source) ~= "player" then
		return
	end

	local isLoggedOut = getElementData(source, "loggedin") ~= 1
	if bodyCams[source] and (isLoggedOut or not isOnDuty(source)) then
		setBodyCam(source, false)
		if not isLoggedOut then
			outputChatBox("Your body cam turned off, because you are no longer on duty.", source, 255, 194, 14)
		end
	end
	local session = live[source]
	if session and not Cams.canSee(source, session.camera, session.isOwner) then
		stopLive(source, not isLoggedOut and "The signal of the camera was lost." or nil, isLoggedOut)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	bodyCams[source], live[source], lastBodyCamUse[source] = nil, nil, nil
end)

-- item-system tells when a vehicle gets a dash cam or loses it.
addEvent("dashcam:installed", false)
addEventHandler("dashcam:installed", root, function(isInstalled)
	local id = tonumber(getElementData(source, "dbid"))
	if id then
		installed[id] = isInstalled or nil
		findCameras()
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(findCameras, SCAN_INTERVAL, 0)
	setTimer(checkLive, CHECK_INTERVAL, 0)
	setTimer(Recorder.step, Cams.RECORD_STEP, 0)

	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not result then
			outputDebugString("[Dash cams] Could not load from the database which vehicles have one.", 1)
			return
		end
		for _, row in ipairs(result) do
			installed[tonumber(row.owner)] = true
		end
		findCameras()
	end, exports.mysql:getConn("mta"), "SELECT DISTINCT `owner` FROM `items` WHERE `type` = 2 AND `itemID` = ?", Cams.ITEM)
end)
