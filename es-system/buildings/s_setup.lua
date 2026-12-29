--[[
	/setuplses: builds the All Saints General Hospital and the fire station. It turns on their maps, places the gates and
	elevators, puts the front door of the hospital on the new entrance and parks the vehicles.

	The file FLAG remembers that the buildings are there. Without it nobody sees them.
]]

local FLAG = "buildings/built.txt"
local MAPS = {
	{ "All Saints Hospital interior", "editor/maps/hospital_interior.json" },
	{ "All Saints Hospital exterior", "editor/maps/hospital_exterior.json" },
	{ "LSFD Fire Station", "editor/maps/fire_station.json" },
}
local RESOURCES = { "map_manager", "map_load", "gate-manager", "interior_system", "elevator-system", "vehicle", "vehicle_load" }

local FRONT_DOOR = { 1172.9, -1324.96, 15.39, 270 } -- x, y, z, rotation
local WAY_OUT = { 1162.9, -1373, 1011, 90 } -- the same, on the inside

local INSIDE, INSIDE_DIMENSION = Hospital.INTERIOR, Hospital.DIMENSION

local function floor(number, name, x, y, z, isOutside)
	return { floor = number, name = name, x = x, y = y, z = z, interior = isOutside and 0 or INSIDE, dimension = isOutside and 0 or INSIDE_DIMENSION }
end

local LIFTS = {
	{ "Hospital elevator", {
		floor("-1", "Parking and morgue", 1135.2, -1370.6, 1001),
		floor("0", "Reception and emergency", 1148, -1370.4, 1011),
		floor("1", "Patient rooms and staff", 1148, -1370.4, 1021),
		floor("2", "Roof and helipad", 1161.5, -1329.3, 31.5, true),
	} },
	{ "Hospital elevator 2", {
		floor("-1", "Parking and morgue", 1137.8, -1370.6, 1001),
		floor("0", "Reception and emergency", 1150.6, -1370.4, 1011),
		floor("1", "Patient rooms and staff", 1150.6, -1370.4, 1021),
	} },
	{ "Fire station elevator", {
		floor("0", "Garage and reception", 1230.1, -1253.8, 13.6, true),
		floor("1", "Living rooms and gym", 1230.1, -1253.8, 17, true),
	} },
}

local function outside(x, y, z, rotation)
	return { x = x, y = y, z = z, rotation = rotation, interior = 0, dimension = 0 }
end

local function inside(x, y, z, rotation)
	return { x = x, y = y, z = z, rotation = rotation, interior = INSIDE, dimension = INSIDE_DIMENSION }
end

local ELEVATORS = {
	{ name = "The ambulance entrance", from = outside(1171.3, -1308.55, 14, 270), to = inside(1144, -1384.8, 1011, 0) },
	{ name = "The door to the garden", from = outside(1173.2, -1361.4, 14.24, 270), to = inside(1121, -1373, 1011, 270) },
	{ name = "The way to the basement parking", from = outside(1141.6, -1330, 13.6, 90), to = inside(1123, -1383, 1001, 270), isForVehicles = true },
}

local RED, WHITE = { 132, 4, 16 }, { 245, 245, 245 }
local VEHICLES = {
	-- name, model, x, y, z, rotation, first and second color
	{ "Ambulance", 416, 1183.3, -1309.1, 13.68, 180, WHITE, RED },
	{ "Ambulance", 416, 1183.3, -1316.7, 13.68, 180, WHITE, RED },
	{ "Ambulance", 416, 1153.25, -1378.3, 1001.1, 180, WHITE, RED, isInside = true },
	{ "Fire truck", 407, 1252.3, -1251, 13.8, 180, RED, WHITE },
	{ "Fire truck", 407, 1258.3, -1251, 13.8, 180, RED, WHITE },
	{ "Ladder truck", 544, 1264.3, -1251.1, 13.8, 180, RED, WHITE },
	{ "Command car", 489, 1252.3, -1241.2, 13.72, 180, RED, WHITE },
	{ "Rescue helicopter", 563, 1161.4, -1311, 32.6, 0, RED, WHITE },
}
local PARKING_DISTANCE = 4 -- metres, a place isn't used twice

local function answer(player, isDone, message)
	if isElement(player) then
		outputChatBox(message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
	end
end

local function setBuilt()
	if not fileExists(FLAG) then
		local file = fileCreate(FLAG)
		if file then
			fileWrite(file, "The hospital and the fire station were built with /setuplses.")
			fileClose(file)
		end
	end
	setElementData(resourceRoot, "lses:built", true)
	createPeople()
end

addEventHandler("onResourceStart", resourceRoot, function()
	if fileExists(FLAG) then
		setBuilt()
	end
end)

local function readGates()
	local file = fileOpen("buildings/gates.json", true)
	if not file then
		return nil
	end
	local list = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	return list
end

local function moveFrontDoor(player)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		local property = rows and rows[1]
		if not property or tonumber(property.interior) ~= INSIDE then
			answer(player, false, "The front door wasn't moved, because property #" .. INSIDE_DIMENSION .. " isn't the interior of the hospital.")
			return
		end
		local door, out = FRONT_DOOR, WAY_OUT
		dbExec(exports.mysql:getConn("mta"), "UPDATE interiors SET x = ?, y = ?, z = ?, angle = ?, interiorwithin = 0, dimensionwithin = 0, interiorx = ?, interiory = ?, interiorz = ?, angleexit = ?, locked = 0 WHERE id = ?",
			door[1], door[2], door[3], door[4], out[1], out[2], out[3], out[4], INSIDE_DIMENSION)
		exports.interior_system:realReloadInterior(INSIDE_DIMENSION)
		answer(player, true, "The front door of property #" .. INSIDE_DIMENSION .. " (" .. tostring(property.name) .. ") is at the new entrance, and unlocked.")
	end, exports.mysql:getConn("mta"), "SELECT name, interior FROM interiors WHERE id = ?", INSIDE_DIMENSION)
end

-- VEHICLES

local function getPlate()
	return string.char(math.random(65, 90)) .. string.char(math.random(65, 90)) .. math.random(0, 9) .. " " .. math.random(1000, 9999)
end

local function addVehicle(id, vehicle, player)
	local name, model, x, y, z, rotation, first, second = unpack(vehicle)
	local interior, dimension = vehicle.isInside and INSIDE or 0, vehicle.isInside and INSIDE_DIMENSION or 0
	local connection = exports.mysql:getConn("mta")
	dbQuery(function(query)
		if dbPoll(query, 0) then
			exports.vehicle:reloadVehicle(id)
			dbExec(connection, "INSERT INTO `vehicle_logs` (`vehID`, `action`, `actor`) VALUES (?, ?, ?)", id,
				"Made with /setuplses: " .. name, isElement(player) and getElementData(player, "account:id") or 0)
		else
			answer(player, false, "The " .. name:lower() .. " couldn't be saved.")
		end
	end, connection, "INSERT INTO vehicles SET id = ?, model = ?, x = ?, y = ?, z = ?, rotx = 0, roty = 0, rotz = ?, color1 = ?, color2 = ?, color3 = ?, color4 = ?, "
		.. "faction = ?, owner = -1, plate = ?, currx = ?, curry = ?, currz = ?, currrx = 0, currry = 0, currrz = ?, locked = 1, handbrake = 1, "
		.. "interior = ?, currinterior = ?, dimension = ?, currdimension = ?, tintedwindows = 0, variant1 = 255, variant2 = 255, creationDate = NOW(), createdBy = ?",
		id, model, x, y, z, rotation, toJSON(first), toJSON(second), toJSON(first), toJSON(second), LSES.FIRE_FACTION, getPlate(), x, y, z, rotation,
		interior, interior, dimension, dimension, isElement(player) and getElementData(player, "account:id") or 0)
end

local function addVehicles(player)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			answer(player, false, "The vehicles couldn't be placed, because the database didn't answer.")
			return
		end
		local isTaken = {}
		for _, row in ipairs(rows) do
			isTaken[tonumber(row.id)] = true
		end
		local id, added, there = 0, 0, 0
		for _, vehicle in ipairs(VEHICLES) do
			local isThere = false
			for _, row in ipairs(rows) do
				isThere = isThere or (tonumber(row.faction) == LSES.FIRE_FACTION and tonumber(row.deleted) == 0 and tonumber(row.model) == vehicle[2]
					and getDistanceBetweenPoints3D(row.x, row.y, row.z, vehicle[3], vehicle[4], vehicle[5]) <= PARKING_DISTANCE)
			end
			if isThere then
				there = there + 1
			else
				repeat
					id = id + 1
				until not isTaken[id]
				addVehicle(id, vehicle, player)
				added = added + 1
			end
		end
		answer(player, true, added .. " vehicles of LSES are parked" .. (there > 0 and ", " .. there .. " were there already" or "") .. ".")
	end, exports.mysql:getConn("mta"), "SELECT id, model, faction, deleted, x, y, z FROM vehicles")
end

addCommandHandler("setuplses", function(player, commandName, option)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	for _, name in ipairs(RESOURCES) do
		local resource = getResourceFromName(name)
		if not resource or getResourceState(resource) ~= "running" then
			answer(player, false, "The hospital can't be built, because the resource " .. name .. " isn't running.")
			return
		end
	end
	if option ~= "reset" and LSES.isBuilt() then
		outputChatBox("The hospital and the fire station are there already. /" .. commandName
			.. " reset builds them again. Your own changes to their maps and gates are lost then.", player, 255, 194, 14)
		return
	end
	local gates = readGates()
	if not gates then
		answer(player, false, "The file with the gates couldn't be read.")
		return
	end

	outputChatBox("Building the hospital and the fire station...", player, 255, 194, 14)
	setBuilt()
	for _, map in ipairs(MAPS) do
		exports.map_manager:placeReadyMap(player, map[1], map[2])
	end
	exports["gate-manager"]:importGates({ "Hospital: ", "Fire Station: " }, gates, player)
	for _, lift in ipairs(LIFTS) do
		exports["elevator-system"]:importLift(lift[1], lift[2], player)
	end
	exports["elevator-system"]:importElevators(ELEVATORS, player)
	moveFrontDoor(player)
	addVehicles(player)
	exports.logs:dbLog(player, 4, player, "Built the hospital and the fire station" .. (option == "reset" and " again" or ""))
end, false, false)
