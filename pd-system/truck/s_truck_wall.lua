--[[
	The desk in front of the screen wall. On the left seat an officer chooses which camera is on the big screen, on the right
	seat an officer flies the drone from the roof.

	Who watches a camera is moved to where that camera is (see cctv/s_watching.lua). Everybody else still sees somebody on the
	chair, because a ped with the same clothes sits there. The operator's client sends a small picture of the big screen about
	once per second, and the others in the truck and at the briefing place get that one.
]]

local LIST_INTERVAL = 4000
local STEP = 500
local PICTURE_WAIT, PICTURE_SIZE = 600, 70000 -- milliseconds, bytes
local PICTURE_SPEED = 90000 -- bytes per second
local BRIEFING_REACH = 35 -- metres
local EYE_WAIT = 200
local CHAIR_HEIGHT = 1
local DRONE_CHARGE = 12 -- percent per minute on the roof
local ANIMATION = { "INT_OFFICE", "OFF_Sit_Idle_Loop" }

local seated = {} -- [player] = { truck, seat, standIn }
local mastWatchers = {} -- [player] = truck
local lastPicture = {} -- [player] = ticks

---- The chairs

-- The truck of somebody on one of the two chairs, also while they watch a camera far away
function Truck.getSeat(player)
	return seated[player] and seated[player].truck or nil
end

local function placeOnChair(person, truck, seat)
	local place = Truck.SEATS[seat]
	local x, y, z = Truck.toRoom(place[1], place[2] + 0.06, CHAIR_HEIGHT)
	setElementInterior(person, Truck.INTERIOR)
	setElementDimension(person, truck.dimension)
	setElementPosition(person, x, y, z)
	setElementRotation(person, 0, 0, 0, "default", true)
	setElementCollisionsEnabled(person, false)
	setPedAnimation(person, ANIMATION[1], ANIMATION[2], -1, true, false, false, false)
end

local function removeStandIn(entry)
	if isElement(entry.standIn) then
		destroyElement(entry.standIn)
	end
	entry.standIn = nil
end

local function addStandIn(player, entry)
	local ped = createPed(getElementModel(player), 0, 0, 0)
	setElementFrozen(ped, true)
	setElementCollisionsEnabled(ped, false)
	setElementData(ped, "name", getPlayerName(player))
	local clothes = getElementData(player, "clothing:id")
	if clothes then
		setElementData(ped, "clothing:id", clothes)
	end
	entry.standIn = ped
	placeOnChair(ped, entry.truck, entry.seat)
	setTimer(function() -- a new ped needs a moment before it can sit down
		if isElement(ped) then
			setPedAnimation(ped, ANIMATION[1], ANIMATION[2], -1, true, false, false, false)
		end
	end, 400, 2)
end

local function sendPicture(truck, picture, except)
	local list = Truck.getPeople(truck, except)
	if Truck.isReady(truck) then
		for _, player in ipairs(getElementsWithinRange(truck.x, truck.y, truck.z, BRIEFING_REACH, "player", 0, 0)) do
			table.insert(list, player ~= except and player or nil)
		end
	end
	if #list > 0 then
		if picture then
			triggerLatentClientEvent(list, "truck:picture", PICTURE_SPEED, false, resourceRoot, truck.trailer, picture)
		else
			triggerClientEvent(list, "truck:picture", resourceRoot, truck.trailer, false)
		end
	end
end

local function standUp(player)
	local entry = seated[player]
	if not entry then
		return
	end
	Watching.stop(player, nil, true)
	seated[player] = nil
	entry.truck.seats[entry.seat] = nil
	removeStandIn(entry)
	if entry.seat == 1 then
		sendPicture(entry.truck, false)
	end
	if not isElement(player) then
		return
	end
	triggerClientEvent(player, "truck:seat", resourceRoot, false)
	setPedAnimation(player)
	setElementCollisionsEnabled(player, true)
	setElementFrozen(player, false)
	if getElementDimension(player) == entry.truck.dimension then
		local place = Truck.SEATS[entry.seat]
		local x, y, z = Truck.toRoom(place[1], place[2] - 0.85, 1)
		setElementPosition(player, x, y, z)
	end
end
Truck.standUp = standUp

Truck.on("sit", function(player, truck, seat)
	seat = seat == 2 and 2 or 1
	if not Truck.isOfficer(player) then
		return Truck.tell(player, "Only LSPD members on duty can use this desk.")
	elseif seated[player] or Truck.getOf(player) ~= truck or tonumber(getElementData(player, "restrain")) == 1 then
		return
	elseif isElement(truck.seats[seat]) then
		return Truck.tell(player, "Somebody sits there already.")
	end
	seated[player] = { truck = truck, seat = seat }
	truck.seats[seat] = player
	setElementFrozen(player, true)
	setElementCollisionsEnabled(player, false)
	placeOnChair(player, truck, seat)
	triggerClientEvent(player, "truck:seat", resourceRoot, seat, truck.trailer)
	if seat == 1 then
		Truck.sendCameras(truck, player)
	end
end)

Truck.on("standUp", function(player)
	standUp(player)
end)

---- Which cameras there are

-- The own cameras of the truck come first.
local function getCameras(truck, officer)
	local list = {
		{ kind = "Mast", name = "Mast camera", area = "This truck", own = "mast",
			isOn = Truck.isReady(truck) and not truck.state.broken.mast, status = truck.state.broken.mast and "Broken" or Truck.isReady(truck) and "Online" or "Folded in" },
		{ kind = "Room", name = "Interview room", area = "This truck", own = "room", isOn = true, status = "Online" },
	}
	if truck.state.broken.dish or not officer then
		return list
	end
	local cctvs, others = getPoliceCameras(officer)
	for _, entry in ipairs(others or {}) do
		table.insert(list, { kind = entry.kind, name = entry.name, area = entry.area, camera = entry.camera, isOn = entry.isInUse, status = entry.status })
	end
	for _, entry in ipairs(cctvs or {}) do
		table.insert(list, {
			kind = "CCTV", name = entry.name ~= "" and entry.name or "CCTV #" .. entry.id, area = entry.area, id = entry.id, isOn = entry.online,
			status = entry.online and "Online" or "Offline",
		})
	end
	return list
end

function Truck.sendCameras(truck, onlyTo)
	local audience = onlyTo and { onlyTo } or Truck.getAudience(truck)
	local officer
	for _, player in ipairs(audience) do
		officer = officer or Truck.isOfficer(player) and player
	end
	if #audience > 0 then
		triggerClientEvent(audience, "truck:cameras", resourceRoot, getCameras(truck, officer), truck.state.broken.dish == true)
	end
end

Truck.on("page", function(player, truck, page)
	if truck.seats[1] == player and type(page) == "number" and page >= 1 and page < 1000 then
		Truck.change(truck, "page", math.floor(page))
	end
end)

---- Watching them

local function watchOwn(player, truck, name)
	local interior, dimension = 0, 0
	if name == "room" then
		interior, dimension = Truck.INTERIOR, truck.dimension
	elseif truck.state.broken.mast then
		return "The mast is broken. Somebody has to repair it at the ladder outside."
	elseif not Truck.isReady(truck) then
		return "The mast only works when the truck is set up."
	end
	local problem = Watching.getProblem(player, "a camera")
	if problem then
		return problem
	end
	Watching.start(player, interior, dimension, function()
		mastWatchers[player] = nil
		if isElement(player) then
			triggerClientEvent(player, "truck:view", resourceRoot, false)
		end
	end, true)
	mastWatchers[player] = name == "mast" and truck or nil
	triggerClientEvent(player, "truck:view", resourceRoot, name, truck.trailer)
end

-- camera: "mast", "room", the ID of a CCTV, the element of another camera, or nothing to stop
Truck.on("watch", function(player, truck, camera)
	if truck.seats[1] ~= player then
		return
	end
	stopPoliceCamera(player)
	if not camera then
		return sendPicture(truck, false, player)
	end
	local problem
	if camera == "mast" or camera == "room" then
		problem = watchOwn(player, truck, camera)
	elseif truck.state.broken.dish then
		problem = "The satellite dish is broken, there is no signal. Somebody has to repair it at the ladder outside."
	elseif isElement(camera) or tonumber(camera) then
		problem = watchPoliceCamera(player, isElement(camera) and camera or tonumber(camera))
	end
	if problem then
		triggerClientEvent(player, "truck:problem", resourceRoot, problem)
	end
end)

-- The operator turns the camera on the mast.
Truck.on("eye", function(player, truck, heading, pitch)
	if mastWatchers[player] ~= truck or type(heading) ~= "number" or type(pitch) ~= "number" or not (math.abs(heading) < 1000 and math.abs(pitch) < 95) then
		return
	end
	local now = getTickCount()
	if now - (truck.lastEye or 0) >= EYE_WAIT and isElement(truck.trailer) then
		truck.lastEye = now
		setElementData(truck.trailer, "command:eye", { math.floor(heading % 360 * 10) / 10, math.floor(pitch * 10) / 10 })
	end
end)

addEvent("truck:picture", true)
addEventHandler("truck:picture", resourceRoot, function(picture)
	local player = client
	local entry = player and seated[player]
	local now = getTickCount()
	if not entry or entry.seat ~= 1 or type(picture) ~= "string" or #picture > PICTURE_SIZE or now - (lastPicture[player] or 0) < PICTURE_WAIT or not Watching.isScreen(player) then
		return
	end
	lastPicture[player] = now
	sendPicture(entry.truck, picture, player)
end)

---- The drone on the roof

function Truck.landDrone(truck)
	if truck.drone then
		Drones.callHome(truck.drone, "The truck folds in, so the drone landed on its roof.")
	end
end

local function launch(player, truck)
	if truck.drone then
		if Drones.getPilot(truck.drone) ~= player then
			return "Another officer flies the drone at the moment."
		end
		return Drones.takeBack(player)
	elseif not Truck.isReady(truck) then
		return "The drone only flies when the truck is set up."
	elseif truck.droneBroken and getTickCount() < truck.droneBroken then
		return "The drone was shot down. A new one is ready in " .. math.ceil((truck.droneBroken - getTickCount()) / 60000) .. " minutes."
	end
	local drone, problem = Drones.launchFromRoof(player, {
		vehicle = truck.trailer, place = Truck.PAD, battery = truck.battery,
		onEnd = function(battery, isBroken)
			truck.drone, truck.battery = nil, isBroken and 100 or battery
			truck.droneBroken = isBroken and getTickCount() + 600000 or nil
			Truck.change(truck, "drone", not isBroken)
		end,
	})
	if not drone then
		return problem
	end
	truck.drone = drone
	Truck.change(truck, "drone", false)
	Truck.log(player, "DRONE LAUNCHED FROM " .. truck.id)
end

Truck.on("drone", function(player, truck)
	if truck.seats[2] ~= player or Watching.isAway(player) then
		return
	end
	local problem = launch(player, truck)
	if problem then
		triggerClientEvent(player, "truck:problem", resourceRoot, problem)
	end
end)

---- Every moment

local function step()
	for player, entry in pairs(seated) do
		if not isElement(player) then
			seated[player] = nil
			removeStandIn(entry)
		elseif not Truck.isOfficer(player) or isPedDead(player) or getElementData(player, "loggedin") ~= 1 then
			standUp(player)
		elseif Watching.isAway(player) then
			if not entry.standIn then
				addStandIn(player, entry)
			end
		elseif getElementDimension(player) ~= entry.truck.dimension then
			standUp(player) -- an admin moved them
		elseif entry.standIn then
			removeStandIn(entry)
			placeOnChair(player, entry.truck, entry.seat)
		end
	end
	for player, truck in pairs(mastWatchers) do
		if isElement(player) and (truck.state.broken.mast or not truck.state.up) then
			Watching.stop(player, truck.state.broken.mast and "The picture is gone. The mast is broken." or nil)
		end
	end
	for _, truck in pairs(Truck.trucks) do
		if not truck.drone and truck.battery < 100 then
			truck.battery = math.min(100, truck.battery + DRONE_CHARGE / 60 * STEP / 1000)
		end
		if truck.droneBroken and getTickCount() >= truck.droneBroken then
			truck.droneBroken = nil
			Truck.change(truck, "drone", true)
		end
	end
end

addEventHandler("onPlayerQuit", root, function()
	local entry = seated[source]
	if entry then
		-- Their place is saved while they still sit there: it has to be the one in the truck, and not on the chair.
		seated[source] = nil
		entry.truck.seats[entry.seat] = nil
		removeStandIn(entry)
		if entry.seat == 1 then
			sendPicture(entry.truck, false)
		end
	end
	mastWatchers[source], lastPicture[source] = nil, nil
end)

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(step, STEP, 0)
	setTimer(function()
		for _, truck in pairs(Truck.trucks) do
			if isElement(truck.trailer) then
				Truck.sendCameras(truck)
			end
		end
	end, LIST_INTERVAL, 0)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	local list = {}
	for player in pairs(seated) do
		table.insert(list, player)
	end
	for _, player in ipairs(list) do
		standUp(player)
	end
end)
