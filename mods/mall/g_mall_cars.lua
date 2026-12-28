--[[
	Premium Cars, store 7: the showroom, the VIP garage, and what a customer can choose for a new car.

	Which cars it sells is in the vehicle library (/vehlib): those that are sold at "Premium Cars". The leaders of the mall
	choose them with /mallcars. A design is what the customer has chosen:
	{ color1, color2, lights = numbers of the lists below, parts = { [slot] = upgrade }, hasTint, plate, tuning = { [category] = level } }
]]

Mall.CAR_STORE = 7
Mall.CAR_SHOP = 7 -- its number in g_shops.lua of the carshop-system

Mall.SHOWROOM = {
	seller = { "Victor Langley", 240, 1181.54, -1440.21, 15.796, 90 },
	lift = { 1182.16, -1446.48, 15.796, 90 },
	-- Where the cars stand: x, y, z of the floor, rotation, color. The first one is the turning platform.
	places = {
		{ 1166.58, -1440.08, 14.996, 115, 1, name = "Turning platform" },
		{ 1161.98, -1434.68, 14.846, 68, 6, name = "Front left" },
		{ 1161.98, -1445.48, 14.846, 112, 2, name = "Front right" },
		{ 1170.98, -1434.68, 14.846, 60, 14, name = "Back left" },
		{ 1170.98, -1445.48, 14.846, 120, 4, name = "Back right" },
	},
	lamps = { { 1166.53, -1436.05, 18.15 }, { 1166.53, -1444.11, 18.15 }, { 1177.68, -1440.08, 18.15 } },
}

-- The VIP garage is far above the city. Everybody has their own: the same room, but in another dimension.
Mall.GARAGE = {
	x = 1200, y = -1450, z = 700, width = 22, depth = 26, interior = 2,
	lift = { 11, 24.4, 1, 180 }, -- metres from the corner, like the places
	places = { { 11, 15 }, { 4.6, 15 }, { 17.4, 15 } },
	placeRotation = 180,
	door = { 11, 5.4 }, -- the middle of it, and how close a car has to come
	lamps = { { 4.6, 14, 3.6 }, { 11, 14, 3.6 }, { 17.4, 14, 3.6 }, { 11, 5, 3.6 } },
	-- The street on the east side of the mall
	exits = { { 1193.7, -1440 }, { 1193.7, -1449 }, { 1193.7, -1458 }, { 1193.7, -1467 }, { 1193.7, -1476 } },
	exitHeight = 13.3, exitRotation = 180,
}

Mall.MIN_CAR_PRICE, Mall.MAX_CAR_PRICE, Mall.MAX_CAR_STOCK = 1000, 1000000000, 1000
Mall.TEST_DRIVE_PRICE, Mall.TEST_DRIVE_TIME = 250, 180 -- $, seconds
Mall.TINT_PRICE, Mall.LIGHTS_PRICE = 3500, 1500
Mall.PLATE_PRICE = 5000 -- as much as the 100 GCs that it costs elsewhere
Mall.PLATE_LENGTH = 8

Mall.WHEEL_SLOT = 12
Mall.CAR_PARTS = { -- slot of the game, name, price
	{ 14, "Front bumper", 4000 }, { 15, "Rear bumper", 4000 }, { 3, "Side skirts", 2500 }, { 2, "Spoiler", 3000 }, { 0, "Hood", 1000 },
	{ 1, "Vents", 800 }, { 7, "Roof", 1200 }, { 13, "Exhaust", 1500 }, { 6, "Lights", 800 }, { 4, "Front bullbar", 2000 },
	{ 5, "Rear bullbar", 2000 }, { 16, "Extra", 1500 },
}
Mall.WHEEL_PRICE = 2500
Mall.WHEELS = {
	[1025] = "Offroad", [1073] = "Shadow", [1074] = "Mega", [1075] = "Rimshine", [1076] = "Wires", [1077] = "Classic", [1078] = "Twist",
	[1079] = "Cutter", [1080] = "Switch", [1081] = "Grove", [1082] = "Import", [1083] = "Dollar", [1084] = "Trance", [1085] = "Atomic",
	[1096] = "Ahab", [1097] = "Virtual", [1098] = "Access",
}

Mall.CAR_COLORS = {
	{ 12, 12, 14 }, { 245, 245, 245 }, { 58, 60, 64 }, { 176, 180, 186 }, { 118, 122, 128 }, { 170, 18, 28 }, { 220, 40, 34 }, { 94, 14, 26 },
	{ 232, 92, 20 }, { 246, 146, 26 }, { 250, 200, 30 }, { 240, 232, 100 }, { 150, 200, 40 }, { 24, 60, 150 }, { 30, 120, 220 }, { 110, 190, 235 },
	{ 20, 32, 66 }, { 10, 88, 96 }, { 38, 176, 170 }, { 20, 74, 48 }, { 30, 140, 72 }, { 84, 96, 60 }, { 90, 40, 130 }, { 150, 90, 200 },
	{ 226, 70, 140 }, { 245, 170, 195 }, { 196, 150, 70 }, { 166, 110, 80 }, { 92, 58, 38 }, { 214, 196, 164 }, { 236, 226, 206 }, { 142, 152, 168 },
}
Mall.LIGHT_COLORS = { -- the first one is on every new car
	{ 255, 255, 255 }, { 255, 224, 150 }, { 255, 170, 40 }, { 120, 190, 255 }, { 50, 90, 255 }, { 170, 80, 255 }, { 255, 90, 190 }, { 90, 255, 120 }, { 255, 50, 40 },
}

function Mall.getCars() -- { id, model, name, price, tax, year, stock, hasParts, place }
	return getElementData(resourceRoot, "mall:cars") or {}
end

function Mall.getCar(id)
	for _, car in ipairs(Mall.getCars()) do
		if car.id == id then
			return car
		end
	end
end

local tuning
function Mall.getTuning() -- the parts of the tuning shop, see g_tuning.lua of the vehicle_manager
	tuning = tuning or exports.vehicle_manager:getTuningParts()
	return tuning or {}
end

function Mall.createDesign()
	return { color1 = 1, color2 = 1, lights = 1, parts = {}, hasTint = false, plate = false, tuning = {} }
end

function Mall.getPartPrice(slot)
	if slot == Mall.WHEEL_SLOT then
		return Mall.WHEEL_PRICE
	end
	for _, part in ipairs(Mall.CAR_PARTS) do
		if part[1] == slot then
			return part[3]
		end
	end
end

-- Returns the price in $ of the car with everything on it, and the GCs for the tuning of the engine
function Mall.getDesignPrice(car, design)
	local price, credits = car.price, 0
	for slot in pairs(design.parts) do
		price = price + Mall.getPartPrice(slot)
	end
	price = price + (design.hasTint and Mall.TINT_PRICE or 0) + (design.lights ~= 1 and Mall.LIGHTS_PRICE or 0) + (design.plate and Mall.PLATE_PRICE or 0)
	for _, category in ipairs(Mall.getTuning()) do
		local part = category.parts[design.tuning[category.key]]
		credits = credits + (part and part.cost or 0)
	end
	return price, credits
end

-- 2 to 8 letters and digits, with spaces between them
function Mall.isPlate(text)
	return type(text) == "string" and #text >= 2 and #text <= Mall.PLATE_LENGTH and text:find("^[A-Z0-9][A-Z0-9 ]*[A-Z0-9]$") ~= nil
end

-- For both sides: the look of a design on a vehicle, without the tint and the engine
function Mall.applyDesign(vehicle, design)
	local color1, color2, lights = Mall.CAR_COLORS[design.color1], Mall.CAR_COLORS[design.color2], Mall.LIGHT_COLORS[design.lights]
	setVehicleColor(vehicle, color1[1], color1[2], color1[3], color2[1], color2[2], color2[3])
	setVehicleHeadLightColor(vehicle, lights[1], lights[2], lights[3])
	for slot = 0, 16 do
		local old, new = getVehicleUpgradeOnSlot(vehicle, slot) or 0, design.parts[slot] or 0
		if old ~= new then
			if old ~= 0 then
				removeVehicleUpgrade(vehicle, old)
			end
			if new ~= 0 then
				addVehicleUpgrade(vehicle, new)
			end
		end
	end
end

function Mall.getGarageDimension(player)
	return 40000 + (tonumber(getElementData(player, "dbid")) or 0) % 14000
end

function Mall.isInGarage(element)
	return getElementInterior(element) == Mall.GARAGE.interior and getElementDimension(element) >= 40000 and getElementDimension(element) < 54000
end

function Mall.getGaragePosition(x, y, height)
	return Mall.GARAGE.x + x, Mall.GARAGE.y + y, Mall.GARAGE.z + (height or 0)
end
