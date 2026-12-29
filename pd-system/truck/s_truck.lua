--[[
	The command truck: which trailers are one, the command that makes it, its door, and folding everything out and in.

	state.json has the IDs of the trailers and of the Linerunner that was made with each one. What a truck does at the moment is only known until the next restart.
]]

local FILE = "truck/state.json"
local CHECK_INTERVAL = 2000
local LOAD_TIME = 1500 -- milliseconds until the room or the street is there for somebody who goes through the door
local MOVED = 4 -- metres, then something else has moved a truck that is set up
local DOOR_REACH, ESCORT_REACH = 3, 3.5
local STATION = { 1544, -1675.5, 13.6, 90 } -- where people go whose truck is gone
local TIMEOUT = 10000

--[[
	[ID of the vehicle] = { id, cab = ID of its Linerunner, trailer, state = see g_truck.lua, dimension, battery = of the drone, health = { dish, mast },
		x, y, z = where it was set up, tractor = the frozen one, movingUntil, knocks = { [player] = ticks }, seats = { player, player } }
]]
local trucks = {}
local handlers = {}
Truck.trucks = trucks

function Truck.tell(player, message, isBad)
	outputChatBox(message, player, 255, isBad and 90 or 194, isBad and 70 or 14)
end

function Truck.isOfficer(player)
	return isElement(player) and Cctv.canWatch(player)
end

function Truck.log(player, text)
	exports.logs:dbLog(player, 4, player, "COMMAND TRUCK: " .. text)
end

---- What the trucks are

local function saveIDs()
	local list = {}
	for id in pairs(trucks) do
		table.insert(list, { trailer = id, tractor = trucks[id].cab })
	end
	if fileExists(FILE) then
		fileDelete(FILE)
	end
	local file = fileCreate(FILE)
	fileWrite(file, toJSON(list, true))
	fileClose(file)
end

local function loadIDs()
	if fileExists(FILE) then
		local file = fileOpen(FILE, true)
		local list = fromJSON(fileRead(file, fileGetSize(file)))
		fileClose(file)
		for _, entry in ipairs(list or {}) do
			Truck.add(tonumber(entry.trailer), tonumber(entry.tractor))
		end
	end
end

function Truck.add(id, cab)
	trucks[id] = {
		id = id, cab = cab, dimension = Truck.DIMENSION + id, battery = 100, health = { dish = 100, mast = 100 }, knocks = {}, seats = {},
		state = { id = id, up = false, lights = false, blue = false, door = false, jammer = false, drone = true, page = 1, broken = {} },
	}
	return trucks[id]
end

function Truck.sync(truck)
	if isElement(truck.trailer) then
		setElementData(truck.trailer, "command:truck", truck.state)
	end
end

function Truck.change(truck, key, value)
	if truck.state[key] ~= value then
		truck.state[key] = value
		Truck.sync(truck)
	end
end

-- The truck that somebody is in, or nil
function Truck.getOf(player)
	return Truck.isInside(player) and trucks[getElementDimension(player) - Truck.DIMENSION] or nil
end

function Truck.getPeople(truck, except)
	local list = {}
	for _, player in ipairs(getElementsByType("player")) do
		if player ~= except and getElementDimension(player) == truck.dimension and getElementInterior(player) == Truck.INTERIOR then
			table.insert(list, player)
		end
	end
	return list
end

-- Everybody in the room, also who watches a camera from its desk
function Truck.getAudience(truck)
	local list, isIn = {}, {}
	for _, player in ipairs(Truck.getPeople(truck)) do
		table.insert(list, player)
		isIn[player] = true
	end
	for _, player in pairs(truck.seats) do
		if isElement(player) and not isIn[player] then
			table.insert(list, player)
		end
	end
	return list
end

function Truck.getNear(player, reach)
	local x, y, z = getElementPosition(player)
	local nearest, distance
	for _, truck in pairs(trucks) do
		if isElement(truck.trailer) and getElementDimension(truck.trailer) == getElementDimension(player) and getElementInterior(truck.trailer) == getElementInterior(player) then
			local away = getDistanceBetweenPoints3D(x, y, z, getElementPosition(truck.trailer))
			if away < (distance or reach) then
				nearest, distance = truck, away
			end
		end
	end
	return nearest
end

---- What the clients ask for

-- run(player, truck, ...): the truck is the one that the player is in. With isOutside it is the one next to them.
function Truck.on(name, run, isOutside)
	handlers[name] = { run = run, isOutside = isOutside }
end

addEvent("truck:ask", true)
addEventHandler("truck:ask", resourceRoot, function(name, ...)
	local player, handler = client, handlers[name]
	if not player or not handler or getElementData(player, "loggedin") ~= 1 or isPedDead(player) then
		return
	end
	local truck
	if handler.isOutside then
		truck = Truck.getNear(player, handler.isOutside)
	else
		truck = Truck.getSeat(player) or Truck.getOf(player)
	end
	if truck then
		handler.run(player, truck, ...)
	end
end)

---- The door

local function warp(player, interior, dimension, x, y, z, rotation)
	setElementFrozen(player, true)
	setElementInterior(player, interior)
	setElementDimension(player, dimension)
	setCameraInterior(player, interior)
	setElementPosition(player, x, y, z)
	setElementRotation(player, 0, 0, rotation, "default", true)
	setTimer(function()
		if isElement(player) then
			setElementFrozen(player, false)
		end
	end, LOAD_TIME, 1)
end

local function isHandcuffed(player)
	return tonumber(getElementData(player, "restrain")) == 1
end

-- An officer takes along who is in handcuffs next to them
local function getEscorted(officer)
	local list = {}
	local x, y, z = getElementPosition(officer)
	for _, player in ipairs(getElementsByType("player")) do
		if player ~= officer and isHandcuffed(player) and not getPedOccupiedVehicle(player) and not isPedDead(player)
			and getElementDimension(player) == getElementDimension(officer) and getElementInterior(player) == getElementInterior(officer)
			and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < ESCORT_REACH then
			table.insert(list, player)
		end
	end
	return list
end

local function goIn(player, truck)
	local x, y, z = Truck.toRoom(unpack(Truck.INSIDE))
	warp(player, Truck.INTERIOR, truck.dimension, x, y, z, 90)
	truck.knocks[player] = nil
end

local function goOut(player, truck)
	local x, y, z = Truck.getDoor(truck.trailer)
	local _, _, rotation = getElementRotation(truck.trailer)
	warp(player, getElementInterior(truck.trailer), getElementDimension(truck.trailer), x, y, z + 0.1, (rotation - 90) % 360)
end

local function isDoorBlocked(player, truck)
	if Truck.getSpeed(truck.trailer) > Truck.DOOR_SPEED then
		Truck.tell(player, "The truck drives too fast to get in or out.", true)
		return true
	end
end

local function isAtDoor(player, truck, reach)
	local x, y, z = Truck.getDoor(truck.trailer)
	return getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < (reach or DOOR_REACH) and not getPedOccupiedVehicle(player)
end

local function getName(player)
	return exports.global:getPlayerName(player)
end

local function findOfficers(truck)
	local list = {}
	for _, player in ipairs(Truck.getAudience(truck)) do
		if Truck.isOfficer(player) then
			table.insert(list, player)
		end
	end
	return list
end

Truck.on("enter", function(player, truck)
	if not isAtDoor(player, truck) or isHandcuffed(player) or isDoorBlocked(player, truck) then
		return
	elseif not Truck.isOfficer(player) then
		local now = getTickCount()
		if now - (truck.knocks[player] or -5000) < 5000 then
			return
		end
		local officers = findOfficers(truck)
		if #officers == 0 then
			return Truck.tell(player, "You knock, but nobody opens. Only LSPD members on duty can go in alone.")
		end
		truck.knocks[player] = now
		exports.global:sendLocalMeAction(player, "knocks on the door of the command truck.")
		triggerClientEvent(officers, "truck:knock", resourceRoot, getName(player))
		return Truck.tell(player, "You knock on the door. Please wait until somebody lets you in.")
	end
	local escorted = getEscorted(player)
	goIn(player, truck)
	for _, prisoner in ipairs(escorted) do
		goIn(prisoner, truck)
		Truck.tell(prisoner, getName(player) .. " takes you into the command truck.")
	end
end, 14)

Truck.on("letIn", function(player, truck)
	if not Truck.isOfficer(player) then
		return
	end
	local now, count = getTickCount(), 0
	for guest, since in pairs(truck.knocks) do
		if isElement(guest) and now - since < Truck.KNOCK_TIME * 1000 and not Truck.isInside(guest) and isAtDoor(guest, truck, 7) and not isDoorBlocked(player, truck) then
			goIn(guest, truck)
			Truck.tell(guest, getName(player) .. " lets you in.")
			count = count + 1
		end
	end
	truck.knocks = {}
	if count == 0 then
		Truck.tell(player, "Nobody waits at the door anymore.")
	end
end)

Truck.on("leave", function(player, truck)
	if Truck.getSeat(player) or isDoorBlocked(player, truck) then
		return
	elseif isHandcuffed(player) then
		return Truck.tell(player, "You can't open the door with handcuffs on.", true)
	end
	local escorted = Truck.isOfficer(player) and getEscorted(player) or {}
	goOut(player, truck)
	for _, prisoner in ipairs(escorted) do
		goOut(prisoner, truck)
	end
end)

Truck.on("interviewDoor", function(player, truck)
	if Truck.isOfficer(player) then
		Truck.change(truck, "door", not truck.state.door)
	else
		Truck.tell(player, "The door is locked. Only the LSPD can open it.")
	end
end)

---- Folding out and in

local function freezeTruck(truck, isFrozen)
	if isElement(truck.trailer) then
		setElementFrozen(truck.trailer, isFrozen)
	end
	if isFrozen then
		truck.tractor = getVehicleTowingVehicle(truck.trailer) or nil
	end
	if isElement(truck.tractor) then
		setElementFrozen(truck.tractor, isFrozen)
	end
	if not isFrozen then
		truck.tractor = nil
	end
end

-- Without a player something else moved the truck, or it stops now
function Truck.packUp(truck, player)
	if not truck.state.up then
		return
	end
	truck.state.up, truck.state.lights = false, false
	Truck.stopJammer(truck)
	Truck.stopTracker(truck)
	Truck.removeBarriers(truck)
	Truck.landDrone(truck)
	Truck.sync(truck)
	truck.movingUntil = getTickCount() + (player and Truck.SET_UP_TIME or 0)
	if player then
		setTimer(function()
			if not truck.state.up then
				freezeTruck(truck, false)
			end
		end, Truck.SET_UP_TIME, 1)
	else
		freezeTruck(truck, false)
	end
end

local function getSetUpProblem(truck)
	local trailer = truck.trailer
	local tiltX, tiltY = getElementRotation(trailer)
	tiltX, tiltY = math.min(tiltX, 360 - tiltX), math.min(tiltY, 360 - tiltY)
	if getElementInterior(trailer) ~= 0 or getElementDimension(trailer) ~= 0 then
		return "The truck has to be outside."
	elseif Truck.getSpeed(trailer) > 1.5 then
		return "Stop the truck first."
	elseif tiltX > Truck.MAX_TILT or tiltY > Truck.MAX_TILT then
		return "The ground is not flat enough here."
	elseif isElementInWater(trailer) then
		return "Not in the water."
	end
end

function Truck.setUp(player, truck, isBlocked)
	if truck.movingUntil and getTickCount() < truck.movingUntil then
		return Truck.tell(player, "Please wait, everything still moves.")
	elseif truck.state.up then
		Truck.packUp(truck, player)
		Truck.log(player, "PACKED UP " .. truck.id)
		return Truck.tell(player, "Everything folds in. The truck can drive again in " .. Truck.SET_UP_TIME / 1000 .. " seconds.")
	end
	local problem = getSetUpProblem(truck) or isBlocked == true and "There is not enough space next to the trailer: 3 metres on its left and 4 metres on its right."
	if problem then
		return Truck.tell(player, problem, true)
	end
	freezeTruck(truck, true)
	truck.x, truck.y, truck.z = getElementPosition(truck.trailer)
	truck.movingUntil = getTickCount() + Truck.SET_UP_TIME
	Truck.change(truck, "up", true)
	Truck.log(player, "SET UP " .. truck.id .. " AT " .. getZoneName(truck.x, truck.y, truck.z))
	for _, person in ipairs(Truck.getAudience(truck)) do
		Truck.tell(person, "The command truck folds out. It is ready in " .. Truck.SET_UP_TIME / 1000 .. " seconds.")
	end
	if not Truck.isInside(player) then
		Truck.tell(player, "The command truck folds out. It is ready in " .. Truck.SET_UP_TIME / 1000 .. " seconds.")
	end
end

function Truck.isReady(truck)
	return truck.state.up and getTickCount() >= (truck.movingUntil or 0)
end

Truck.on("setUp", function(player, truck, isBlocked)
	if Truck.isOfficer(player) then
		Truck.setUp(player, truck, isBlocked)
	end
end)

-- The same from outside, with /truck
Truck.on("setUpOutside", function(player, truck, isBlocked)
	if Truck.isOfficer(player) then
		Truck.setUp(player, truck, isBlocked)
	end
end, 16)

Truck.on("switch", function(player, truck, name)
	if not Truck.isOfficer(player) then
		return
	elseif name == "blue" then
		Truck.change(truck, "blue", not truck.state.blue)
	elseif name == "lights" then
		if not Truck.isReady(truck) then
			return Truck.tell(player, "The floodlights only work when the truck is set up.", true)
		end
		Truck.change(truck, "lights", not truck.state.lights)
	end
end)

-- Somebody unhooks the trailer: the tractor may leave
addEventHandler("onTrailerDetach", root, function(tractor)
	for _, truck in pairs(trucks) do
		if truck.trailer == source and truck.tractor == tractor then
			setElementFrozen(tractor, false)
			truck.tractor = nil
		end
	end
end)

---- Making one

local function query(text, ...)
	local handle = dbQuery(exports.mysql:getConn("mta"), text, ...)
	local rows, code, reason = dbPoll(handle, TIMEOUT)
	if not rows then
		outputDebugString(("[Command truck] The database said: %s (%s)"):format(tostring(reason), tostring(code)), 1)
	end
	return rows
end

local function createVehicleOf(player, model, x, y, z, rotation, colors, plate)
	local rows = query("SELECT " .. exports.mysql:getSmallestID("vehicles") .. " AS `id`")
	local id = rows and (rows[1] and tonumber(rows[1].id) or 1)
	local color = toJSON(colors)
	local isDone = id and query("INSERT INTO `vehicles` SET `id` = ?, `model` = ?, `x` = ?, `y` = ?, `z` = ?, `rotx` = 0, `roty` = 0, `rotz` = ?, `currx` = ?, `curry` = ?, `currz` = ?, "
		.. "`currrx` = 0, `currry` = 0, `currrz` = ?, `interior` = 0, `currinterior` = 0, `dimension` = 0, `currdimension` = 0, `color1` = ?, `color2` = ?, `color3` = ?, `color4` = ?, "
		.. "`faction` = ?, `owner` = -1, `plate` = ?, `locked` = 0, `handbrake` = 0, `fuel` = ?, `variant1` = 255, `variant2` = 255, "
		.. "`description1` = '', `description2` = '', `description3` = '', `description4` = '', `description5` = '', `creationDate` = NOW(), `createdBy` = ?, `vehicle_shop_id` = 0",
		id, model, x, y, z, rotation, x, y, z, rotation, color, color, color, color, Truck.FACTION, plate, exports.vehicle_fuel:getMaxFuel(model) or 100,
		tonumber(getElementData(player, "account:id")) or -1)
	if not isDone then
		return
	end
	exports["item-system"]:deleteAll(3, id)
	exports.vehicle:reloadVehicle(id)
	exports.vehicle_manager:addVehicleLogs(id, "made with /makecommandtruck", player)
	return id
end

addCommandHandler("makecommandtruck", function(player)
	if not exports.integration:isPlayerLeadScripter(player) then
		return
	elseif getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 or getPedOccupiedVehicle(player) then
		return Truck.tell(player, "Stand outside, on foot, on a flat and empty place.", true)
	end
	local x, y, z = getElementPosition(player)
	local _, _, rotation = getElementRotation(player)
	local angle = math.rad(rotation)
	local frontX, frontY = -math.sin(angle), math.cos(angle)
	local plate = "LSPD " .. math.random(100, 999)
	-- The trailer stands in front of the player, and the Linerunner in front of the trailer.
	local trailer = createVehicleOf(player, Truck.TRAILER, x + frontX * 8, y + frontY * 8, z + 0.6, rotation, { 29, 39, 56 }, plate)
	local tractor = trailer and createVehicleOf(player, Truck.TRACTOR, x + frontX * 17.5, y + frontY * 17.5, z + 0.6, rotation, { 20, 28, 42 }, plate)
	if not tractor then
		return Truck.tell(player, "The database did not accept it. Look at the server console.", true)
	end
	Truck.add(trailer, tractor)
	saveIDs()
	Truck.log(player, "MADE TRAILER " .. trailer .. " AND TRACTOR " .. tractor)
	Truck.tell(player, ("The command truck stands in front of you. Linerunner: vehicle %d, trailer: vehicle %d. Both belong to the LSPD."):format(tractor, trailer))
	Truck.tell(player, "Drive the Linerunner backwards to the trailer to hook it on. Use /park in both of them where they should always stand.")
end)

---- Keeping it together

local function checkTruck(truck)
	local trailer = exports.pool:getElement("vehicle", truck.id)
	trailer = isElement(trailer) and getElementModel(trailer) == Truck.TRAILER and trailer or nil
	if trailer ~= truck.trailer then
		if truck.state.up then -- the vehicle was loaded again, everything on it is gone
			truck.trailer = nil
			Truck.packUp(truck)
		end
		truck.trailer = trailer
		Truck.sync(truck)
	end
	local cab = truck.cab and exports.pool:getElement("vehicle", truck.cab)
	if isElement(cab) and getElementModel(cab) == Truck.TRACTOR and not getElementData(cab, "command:cab") then
		setElementData(cab, "command:cab", true) -- the clients put the names and the blue lights on it
	end
	if not trailer then
		return
	end
	if not isVehicleDamageProof(trailer) then
		setVehicleDamageProof(trailer, true)
	end
	if truck.state.up then
		local x, y, z = getElementPosition(trailer)
		if getDistanceBetweenPoints3D(x, y, z, truck.x, truck.y, truck.z) > MOVED then
			Truck.packUp(truck)
		elseif not isElementFrozen(trailer) then
			setElementFrozen(trailer, true)
		end
	end
end

local function check()
	for _, truck in pairs(trucks) do
		checkTruck(truck)
	end
	-- Somebody whose truck doesn't exist anymore would fall through nothing.
	for _, player in ipairs(getElementsByType("player")) do
		if Truck.isInside(player) and getElementData(player, "loggedin") == 1 then
			local truck = Truck.getOf(player)
			if not truck or not isElement(truck.trailer) then
				local x, y, z, rotation = unpack(STATION)
				warp(player, 0, 0, x, y, z, rotation)
				Truck.tell(player, "The command truck is gone, so you are at the police station.")
			end
		end
	end
end

addEventHandler("onVehicleRespawn", root, function()
	for _, truck in pairs(trucks) do
		if truck.trailer == source then
			Truck.packUp(truck)
		end
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	loadIDs()
	check()
	setTimer(check, CHECK_INTERVAL, 0)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, truck in pairs(trucks) do
		if truck.state.up then
			freezeTruck(truck, false)
		end
		if isElement(truck.trailer) then
			removeElementData(truck.trailer, "command:truck")
			removeElementData(truck.trailer, "command:eye")
		end
	end
end)
