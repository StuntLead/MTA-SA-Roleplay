--[[
	Vehicle tuning: the parts that the shop sells, what they do, and how fast an engine may go.

	Every engine has a speed limit. It can go about 20% faster than that, because the game does so by itself, but then it
	overheats (s_overheat.lua). A car without an engine from the shop has its own Max Speed as the limit.
]]

VehicleTuning = {}

-- Where players upgrade their vehicle, and how many milliseconds they have to wait there until the window opens.
VehicleTuning.SHOP = { x = 624.7939, y = -22.5674, z = 1002.0313, interior = 1, dimension = 7, radius = 2.5, wait = 2500 }

--[[
	cost is in GameCoins. The effects of the parts:
	speed: the speed limit of the engine in km/h. A part never makes a car slower than it was.
	power: multiplies the acceleration.
	braking: multiplies the braking power.
	grip: multiplies the grip of the tyres.
	hold: how much of the grip that a spinning, locked or sliding wheel loses is kept. 0.4 keeps 40% of it.

	On most cars the wheels already spin or lock, and then only more grip makes the car accelerate or stop faster. That
	is why the engines, turbos and brakes have some of it too. The numbers come from calculating the 0 to 100 time and
	the braking distance of all cars with the formulas of the game.
]]
VehicleTuning.CATEGORIES = {
	{
		key = "engine", name = "Engine", stock = "Stock", info = "A higher speed limit before the engine overheats.",
		parts = {
			{ name = "V6", cost = 100, speed = 120 },
			{ name = "V8", cost = 150, speed = 160, grip = 1.03, hold = 0.3 },
			{ name = "V12", cost = 200, speed = 220, grip = 1.08, hold = 0.5 },
		},
	},
	{
		key = "turbo", name = "Turbo", stock = "None", info = "Faster from 0 to 100 km/h.",
		parts = {
			{ name = "Turbo", cost = 150, power = 1.15, grip = 1.08, hold = 0.5 },
			{ name = "Twin Turbo", cost = 200, power = 1.3, grip = 1.12, hold = 0.7 },
			{ name = "Turbo Charger", cost = 250, power = 1.5, grip = 1.16, hold = 0.85 },
		},
	},
	{
		key = "brakes", name = "Brakes", stock = "Stock", info = "A shorter distance to stop.",
		parts = {
			{ name = "EBC", cost = 50, braking = 1.2, grip = 1.03, hold = 0.2 },
			{ name = "Wilwood", cost = 80, braking = 1.4, grip = 1.06, hold = 0.4 },
			{ name = "Brembo", cost = 100, braking = 1.7, grip = 1.1, hold = 0.6 },
		},
	},
	{
		key = "tires", name = "Tires", stock = "Stock", info = "More grip on the road, also in corners.",
		parts = {
			{ name = "Kumho", cost = 60, grip = 1.06, hold = 0.15 },
			{ name = "Yokohama", cost = 120, grip = 1.12, hold = 0.3 },
			{ name = "Toyo", cost = 150, grip = 1.18, hold = 0.45 },
		},
	},
}

-- Engine and turbo together never give more grip than this. Cars roll over in corners when they have too much.
local MAX_LAUNCH_GRIP = 1.16

-- The handling values that the parts change.
VehicleTuning.HANDLING = { "maxVelocity", "dragCoeff", "engineAcceleration", "brakeDeceleration", "tractionMultiplier", "tractionLoss" }

-- Bikes accelerate and brake so hard already that the full effect would throw the rider off.
local WEAKER_TYPES = { Bike = 0.5, Quad = 0.5 }
local TUNABLE_TYPES = { Automobile = true, Bike = true, Quad = true, ["Monster Truck"] = true }

-- Boats, aircraft, trains, trailers and bicycles have no engine that can be upgraded or overheat.
function VehicleTuning.isTunable(vehicle)
	return TUNABLE_TYPES[getVehicleType(vehicle)] == true
end

function VehicleTuning.getCategory(key)
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		if category.key == key then
			return category
		end
	end
end

-- Exported, for the design of a new car at Premium Cars. vehicle can also be a model.
function getTuningParts()
	return VehicleTuning.CATEGORIES
end

function canVehicleBeTuned(vehicle)
	return VehicleTuning.isTunable(vehicle)
end

-- Whether there is anything on it that isn't stock.
function VehicleTuning.hasParts(installed)
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		if category.parts[installed[category.key]] then
			return true
		end
	end
	return false
end

-- The speed in km/h where the air resistance becomes too strong for this acceleration. The game stops there, even if
-- Max Speed is higher.
local function getDragSpeed(handling)
	return 180 * math.sqrt(math.max(0, handling.engineAcceleration) / 7.5 / math.max(0.01, handling.dragCoeff))
end

-- The speed limit of the engine in km/h, for a table with handling values.
function VehicleTuning.getLimit(handling)
	return math.floor(math.min(handling.maxVelocity, getDragSpeed(handling)) + 0.5)
end

-- In km/h, the same as the speedometer.
function VehicleTuning.getSpeed(vehicle)
	local x, y, z = getElementVelocity(vehicle)
	return math.sqrt(x * x + y * y + z * z) * 180
end

-- The handling values with the installed parts. installed holds the level of each category, 0 or nothing is stock.
function VehicleTuning.calculate(handling, installed, vehicleType)
	local strength = WEAKER_TYPES[vehicleType] or 1
	local speed = math.min(handling.maxVelocity, getDragSpeed(handling))
	local power, braking, loss = 1, 1, 1
	local grip = {}

	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		local part = category.parts[installed[category.key]]
		if part then
			speed = math.max(speed, part.speed or 0)
			power = power * (1 + ((part.power or 1) - 1) * strength)
			braking = braking * (1 + ((part.braking or 1) - 1) * strength)
			grip[category.key] = 1 + ((part.grip or 1) - 1) * strength
			loss = loss * (1 - (part.hold or 0) * strength)
		end
	end

	-- The grip of the brakes doesn't come on top of the one of the engine and turbo, only the higher one counts.
	local launchGrip = math.min(MAX_LAUNCH_GRIP, (grip.engine or 1) * (grip.turbo or 1))
	local totalGrip = (grip.tires or 1) * math.max(launchGrip, grip.brakes or 1)

	local result = {
		maxVelocity = speed,
		engineAcceleration = handling.engineAcceleration * power,
		brakeDeceleration = handling.brakeDeceleration * braking,
		tractionMultiplier = handling.tractionMultiplier * totalGrip,
		tractionLoss = handling.tractionLoss < 1 and 1 - (1 - handling.tractionLoss) * loss or handling.tractionLoss,
		dragCoeff = handling.dragCoeff,
	}
	-- Less air resistance, but only as much as this speed needs.
	if getDragSpeed(result) < speed * 1.01 then
		result.dragCoeff = result.engineAcceleration / 7.5 * (180 / (speed * 1.01)) ^ 2
	end
	return result
end
