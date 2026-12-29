--[[
	Number plates for vehicle models that have none, which is often so with Modloader vehicles. The staff place them once in
	/vehlib (c_plate_tool.lua), and then every vehicle of this model shows its own number there (c_plates.lua).

	The places of a model are { isModded, rear, front }. isModded says whether it was the Modloader vehicle that they were
	placed on, because they don't fit on the vehicle of the game that some players see instead.
	A place is { x, y, z, lean, turn, width, shape, part }: metres from the middle of the vehicle, and degrees.
]]

VehiclePlates = {}

VehiclePlates.SIDES = { "rear", "front" }

-- Pixels of the picture, and where the letters are in it: left, top, width, height and the most that one letter takes
VehiclePlates.SHAPES = {
	normal = { file = "plate.png", width = 512, height = 256, letters = { 24, 80, 464, 150, 58 } },
	long = { file = "plate_long.png", width = 512, height = 112, letters = { 60, 12, 436, 92, 54 } },
}

VehiclePlates.PARTS = { body = true, boot = true, bumper = true }

VehiclePlates.LIMITS = {
	x = { -4, 4 }, y = { -12, 12 }, z = { -6, 6 }, lean = { -90, 90 }, turn = { -90, 90 }, width = { 0.15, 1.2 },
}

local function cleanPlace(place)
	if type(place) ~= "table" or not VehiclePlates.SHAPES[place.shape or ""] or not VehiclePlates.PARTS[place.part or ""] then
		return
	end
	local result = { shape = place.shape, part = place.part }
	for key, limits in pairs(VehiclePlates.LIMITS) do
		local value = place[key]
		if type(value) ~= "number" or not (value >= limits[1] and value <= limits[2]) then
			return
		end
		result[key] = math.floor(value * 10000 + 0.5) / 10000
	end
	return result
end

-- Returns the same places with nothing else in them, or nothing if there is something wrong. No rear and no front is right.
function VehiclePlates.clean(places)
	if type(places) ~= "table" then
		return
	end
	local result = { isModded = places.isModded == true }
	for _, side in ipairs(VehiclePlates.SIDES) do
		if places[side] then
			result[side] = cleanPlace(places[side])
			if not result[side] then
				return
			end
		end
	end
	return result
end
