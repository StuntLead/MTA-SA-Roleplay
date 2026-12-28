-- Shared by everything about fires: the places in the fire station, the equipment, and how strong the water is.

Station = {
	ALARM_BUTTON = { x = 1243.3, y = -1260.6, z = 13.6 },
	DISPATCH = { x = 1240, y = -1259.9, z = 13.6 },
	RECEPTION = { x = 1234.7, y = -1257.8, z = 13.6 },
	POLE = { x = 1244.2, y = -1251.4, top = 17, bottom = 13.6 },
	TRAINING = { x = 1275.2, y = -1235.9, z = 13.6 }, -- beside the door of the tower
	SPEAKER = { x = 1250, y = -1250, z = 17 },
	SIREN = { x = 1245.7, y = -1260.2, z = 26 }, -- on the hose tower
	LIGHTS = {
		{ 1252.3, -1244, 18.7 }, { 1258.3, -1244, 18.7 }, { 1264.3, -1244, 18.7 }, -- garage
		{ 1231.5, -1258.4, 15.5 }, { 1242, -1258.4, 15.5 }, { 1238, -1253.8, 15.5 }, { 1235.8, -1247.7, 15.5 }, { 1243.7, -1246.5, 15.5 },
		{ 1233, -1258, 18.9 }, { 1235.8, -1247.7, 18.9 }, { 1243.7, -1254, 18.9 }, -- first floor
		{ 1258.3, -1257.6, 19.4 }, -- above the doors, seen from the street
	},
}

FireGear = {
	TRUCKS = { [407] = { rear = -4.7, side = 1.7 }, [544] = { rear = -8.5, side = 1.7 } }, -- the hose is at the back, the ladder on both sides
	TRUCK_RADIUS = 2.4,
	HYDRANT_RADIUS = 1.8,
	-- What /duty gives: a skin with a fire suit, the items Gas Mask (26) and Fire Axe, and the weapon Fire Extinguisher.
	SUIT_SKINS = { [277] = true, [278] = true, [279] = true },
	AXE_ITEM = 277,
	EXTINGUISHER = 42,
	HOSE_LENGTH = { truck = 45, hydrant = 35 },
	HOSES_PER_TRUCK = 2,
}

-- How strong the water is, and how far from a player it can put out something.
WATER = {
	truck = { strength = 1, range = 75 },
	hose = { strength = 0.75, range = 45 },
	extinguisher = { strength = 0.4, range = 9 },
}

local function getPlaceOnTruck(truck, side, forward)
	local matrix = getElementMatrix(truck)
	return matrix[4][1] + side * matrix[1][1] + forward * matrix[2][1],
		matrix[4][2] + side * matrix[1][2] + forward * matrix[2][2],
		matrix[4][3] + side * matrix[1][3] + forward * matrix[2][3]
end

-- Where the hose comes out of a truck, or nil when it isn't a fire truck.
function FireGear.getHosePlace(truck)
	local layout = FireGear.TRUCKS[getElementModel(truck)]
	if layout then
		return getPlaceOnTruck(truck, 0, layout.rear)
	end
end

-- The closest fire truck with its hose or its ladder in reach: truck, "hose" or "ladder", and where that is.
function FireGear.findTruck(player)
	if getElementInterior(player) ~= 0 then
		return nil
	end
	local x, y, z = getElementPosition(player)
	local best, truck, what, foundX, foundY, foundZ
	for _, vehicle in ipairs(getElementsWithinRange(x, y, z, 12, "vehicle", 0, getElementDimension(player))) do
		local layout = FireGear.TRUCKS[getElementModel(vehicle)]
		if layout and not isVehicleBlown(vehicle) then
			for index, place in ipairs({ { 0, layout.rear }, { layout.side, layout.rear / 2 }, { -layout.side, layout.rear / 2 } }) do
				local placeX, placeY, placeZ = getPlaceOnTruck(vehicle, place[1], place[2])
				local distance = getDistanceBetweenPoints3D(x, y, z, placeX, placeY, placeZ)
				if distance <= FireGear.TRUCK_RADIUS and (not best or distance < best) then
					best, truck, what, foundX, foundY, foundZ = distance, vehicle, index == 1 and "hose" or "ladder", placeX, placeY, placeZ
				end
			end
		end
	end
	return truck, what, foundX, foundY, foundZ
end

function FireGear.findHydrant(player)
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return nil
	end
	local x, y, z = getElementPosition(player)
	for index, hydrant in ipairs(HYDRANTS) do
		if math.abs(hydrant[1] - x) < 3 and math.abs(hydrant[2] - y) < 3
			and getDistanceBetweenPoints3D(x, y, z, hydrant[1], hydrant[2], hydrant[3] + 0.5) <= FireGear.HYDRANT_RADIUS then
			return index
		end
	end
end

-- The practice fires. Each place of a fire is x, y, z, and the direction away from the wall or the floor.
TRAININGS = {
	{ name = "Tower, ground floor", { 1277.6, -1237, 12.7, 0, 0, 1 }, { 1279.4, -1236.8, 12.7, 0, 0, 1 }, { 1281, -1236.4, 12.7, 0, 0, 1 }, { 1281.9, -1235.6, 14, -1, 0, 0 }, { 1281, -1234.6, 12.7, 0, 0, 1 }, { 1277.4, -1238.1, 14, 0, 1, 0 } },
	{ name = "Tower, first floor", { 1277.4, -1236, 15.7, 0, 0, 1 }, { 1279, -1235.4, 15.7, 0, 0, 1 }, { 1280.8, -1235.6, 15.7, 0, 0, 1 }, { 1281.9, -1235.4, 17, -1, 0, 0 }, { 1276.5, -1234.6, 17, 1, 0, 0 }, { 1281, -1234.4, 15.7, 0, 0, 1 } },
	{ name = "Tower, second floor", { 1277.4, -1235.6, 18.7, 0, 0, 1 }, { 1279.2, -1235.2, 18.7, 0, 0, 1 }, { 1280.9, -1234.6, 18.7, 0, 0, 1 }, { 1281.9, -1234.6, 20, -1, 0, 0 }, { 1276.5, -1235.6, 20, 1, 0, 0 } },
	{ name = "Car wreck", { 1273.6, -1241.6, 13.2, 0, 0, 1 }, { 1274.6, -1242.8, 12.7, 0, 0, 1 }, { 1272.5, -1240.4, 12.7, 0, 0, 1 }, { 1272.6, -1242.9, 12.7, 0, 0, 1 }, { 1274.7, -1240.4, 12.7, 0, 0, 1 } },
	{ name = "Both car wrecks", { 1273.6, -1241.6, 13.2, 0, 0, 1 }, { 1274.6, -1242.8, 12.7, 0, 0, 1 }, { 1272.5, -1240.4, 12.7, 0, 0, 1 }, { 1272.6, -1242.9, 12.7, 0, 0, 1 },
		{ 1271.4, -1251.6, 13.2, 0, 0, 1 }, { 1272.4, -1252.8, 12.7, 0, 0, 1 }, { 1270.4, -1250.4, 12.7, 0, 0, 1 }, { 1270.3, -1252.8, 12.7, 0, 0, 1 }, separate = 4 },
}
