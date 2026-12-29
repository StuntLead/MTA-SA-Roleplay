-- Shared by the hospital and the fire station: where everything is, and who works there.

LSES = {
	FIRE_FACTION = 2, -- the Los Santos Emergency Services
	FACTIONS = { 2, 164 }, -- LSES and All Saints, both work in the hospital
	MEDIC_TYPE = 4, -- the type of factions with medics
}

function LSES.isStaff(player)
	for _, faction in ipairs(LSES.FACTIONS) do
		if exports.factions:isPlayerInFaction(player, faction) then
			return true
		end
	end
	return false
end

function LSES.isMedic(player)
	return LSES.isStaff(player) or exports.factions:isInFactionType(player, LSES.MEDIC_TYPE)
end

function LSES.isFirefighter(player)
	return exports.factions:isPlayerInFaction(player, LSES.FIRE_FACTION)
end

-- The two buildings only exist after /setuplses.
function LSES.isBuilt()
	return getElementData(resourceRoot, "lses:built") == true
end

function LSES.isWithin(player, x, y, z, distance, interior, dimension)
	return getElementInterior(player) == (interior or 0) and getElementDimension(player) == (dimension or 0)
		and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) <= distance
end

Hospital = {
	INTERIOR = 3,
	DIMENSION = 19,

	-- the corners of each room: x from, x to, y from, y to, and the floor
	ROOMS = {
		{ id = "lobby", name = "Reception", 1152, 1164, -1380, -1365.1, 1010 },
		{ id = "pharmacy", name = "Pharmacy", 1152, 1164, -1364.9, -1359, 1010 },
		{ id = "emergency", name = "Emergency room", 1137, 1151.8, -1386, -1374.8, 1010 },
		{ id = "xray", name = "X-ray room", 1129, 1136.8, -1381.8, -1374.8, 1010 },
		{ id = "lab", name = "Laboratory", 1120, 1128.8, -1381.8, -1374.8, 1010 },
		{ id = "or1", name = "Operating room 1", 1120, 1128.8, -1371.2, -1363.8, 1010 },
		{ id = "or2", name = "Operating room 2", 1129, 1137.8, -1371.2, -1363.8, 1010 },
		{ id = "room1", name = "Patient room 1", 1120, 1125.6, -1381.8, -1374.8, 1020 },
		{ id = "room2", name = "Patient room 2", 1125.8, 1131.4, -1381.8, -1374.8, 1020 },
		{ id = "room3", name = "Patient room 3", 1131.6, 1137.2, -1381.8, -1374.8, 1020 },
		{ id = "room4", name = "Patient room 4", 1137.4, 1143, -1381.8, -1374.8, 1020 },
		{ id = "room5", name = "Patient room 5", 1143.2, 1148.8, -1381.8, -1374.8, 1020 },
		{ id = "room6", name = "Patient room 6", 1120, 1125.6, -1371.2, -1364.2, 1020 },
		{ id = "icu", name = "Intensive care", 1149, 1164, -1381.8, -1374.8, 1020 },
	},

	-- Where somebody lies. footX and footY point from the head to the foot of the bed.
	BEDS = {
		{ room = "emergency", x = 1138.3, y = -1383.2, z = 1011.55, rotation = 180, footX = 1, footY = 0 },
		{ room = "emergency", x = 1150.5, y = -1383.2, z = 1011.55, rotation = 0, footX = -1, footY = 0 },
		{ room = "emergency", x = 1138.3, y = -1379.4, z = 1011.55, rotation = 180, footX = 1, footY = 0 },
		{ room = "emergency", x = 1150.5, y = -1379.4, z = 1011.55, rotation = 0, footX = -1, footY = 0 },
		{ room = "xray", x = 1131.4, y = -1379.4, z = 1011.55, rotation = 180, footX = 1, footY = 0 },
		{ room = "or1", x = 1124.4, y = -1367.4, z = 1011.55, rotation = 90, footX = 0, footY = -1 },
		{ room = "or2", x = 1133.4, y = -1367.4, z = 1011.55, rotation = 90, footX = 0, footY = -1 },
		{ room = "room1", x = 1121.5, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room1", x = 1124.1, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room2", x = 1127.3, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room2", x = 1129.9, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room3", x = 1133.1, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room3", x = 1135.7, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room4", x = 1138.9, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room4", x = 1141.5, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room5", x = 1144.7, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room5", x = 1147.3, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "room6", x = 1121.5, y = -1365.45, z = 1021.55, rotation = 90, footX = 0, footY = -1 },
		{ room = "room6", x = 1124.1, y = -1365.45, z = 1021.55, rotation = 90, footX = 0, footY = -1 },
		{ room = "icu", x = 1150.6, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "icu", x = 1154.2, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "icu", x = 1160, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "icu", x = 1162.9, y = -1380.55, z = 1021.55, rotation = 270, footX = 0, footY = 1 },
		{ room = "morgue", x = 1144.6, y = -1367.7, z = 1001.88, rotation = 90, footX = 0, footY = -1 },
		{ room = "morgue", x = 1148, y = -1367.7, z = 1001.88, rotation = 90, footX = 0, footY = -1 },
	},

	-- The computers with the files of the patients.
	COMPUTERS = {
		{ 1143.9, -1379.4, 1011.1 }, -- emergency room
		{ 1156.9, -1372, 1011.2 }, -- reception
		{ 1158.2, -1370.6, 1021.1 }, -- nurses on the first floor
		{ 1142.8, -1367.3, 1021 }, -- the office of the chief doctor
	},

	-- The heart monitors: the middle of the screen, the side it faces, and the number of its bed.
	SCREENS = {
		{ 1137.405, -1382.420, 1011.435, "E", 1 },
		{ 1151.395, -1382.420, 1011.435, "W", 2 },
		{ 1137.405, -1378.620, 1011.435, "E", 3 },
		{ 1151.395, -1378.620, 1011.435, "W", 4 },
		{ 1125.180, -1366.505, 1011.435, "S", 6 },
		{ 1134.180, -1366.505, 1011.435, "S", 7 },
		{ 1120.720, -1381.445, 1021.435, "N", 8 },
		{ 1124.880, -1381.445, 1021.435, "N", 9 },
		{ 1126.520, -1381.445, 1021.435, "N", 10 },
		{ 1130.680, -1381.445, 1021.435, "N", 11 },
		{ 1132.320, -1381.445, 1021.435, "N", 12 },
		{ 1136.480, -1381.445, 1021.435, "N", 13 },
		{ 1138.120, -1381.445, 1021.435, "N", 14 },
		{ 1142.280, -1381.445, 1021.435, "N", 15 },
		{ 1143.920, -1381.445, 1021.435, "N", 16 },
		{ 1148.080, -1381.445, 1021.435, "N", 17 },
		{ 1122.280, -1364.555, 1021.435, "S", 18 },
		{ 1123.320, -1364.555, 1021.435, "S", 19 },
		{ 1149.820, -1381.445, 1021.435, "N", 20 },
		{ 1153.420, -1381.445, 1021.435, "N", 21 },
		{ 1159.220, -1381.445, 1021.435, "N", 22 },
		{ 1163.680, -1381.445, 1021.435, "N", 23 },
	},
}

function Hospital.isInside(element)
	return getElementInterior(element) == Hospital.INTERIOR and getElementDimension(element) == Hospital.DIMENSION
end

-- The room somebody is in: its id and its name. Nothing in the corridors.
function Hospital.getRoom(element)
	if Hospital.isInside(element) then
		return Hospital.getRoomAt(getElementPosition(element))
	end
end

function Hospital.getRoomAt(x, y, z)
	for _, room in ipairs(Hospital.ROOMS) do
		if x >= room[1] and x <= room[2] and y >= room[3] and y <= room[4] and z >= room[5] and z <= room[5] + 3.4 then
			return room.id, room.name
		end
	end
end

function Hospital.isPatientRoom(id)
	return id ~= nil and (id == "icu" or id:sub(1, 4) == "room")
end

function Hospital.isOperatingRoom(id)
	return id == "or1" or id == "or2"
end
