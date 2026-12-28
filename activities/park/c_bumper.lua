--[[
	The bumper cars on the screen. The car that the local player drives is moved here, with the rules of g_bumper.lua, so it reacts at
	once. The server tells ten times in a second where all other cars are, and they are moved smoothly to that place.
]]

local SEND_INTERVAL = 100
local MAX_STEP = 0.03 -- seconds
local FOLLOWING = 12 -- how fast another car goes to the place that the server told
local MAX_AGE = 0.3 -- seconds: a car goes on straight for so long when no news come
local FILES = { "ride_bumper_car_1", "ride_bumper_car_2", "ride_bumper_car_3", "ride_bumper_car_4", "ride_bumper_car_5" }
local CONTROLS = {
	gas = { "forwards", "accelerate" }, back = { "backwards", "brake_reverse" }, left = { "left", "vehicle_left" }, right = { "right", "vehicle_right" },
}
local ARROWS = { gas = "arrow_u", back = "arrow_d", left = "arrow_l", right = "arrow_r" }
local CEILING = Park.DECK + 4.05
local BUMP_PAUSE = 180

local objects = {}
local news, newsTick = {}, 0 -- the last places from the server
local drivers = {} -- of the park: [seat] = ped
local ownCar -- the number of the car that the local player drives
local lastHits, hits = {}, {}
local lastFrame, lastSend = 0, 0
local lastBumps = {}

local function isHeld(name)
	if isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() or isCursorShowing() then
		return false
	elseif getKeyState(ARROWS[name]) then
		return true
	end
	for _, control in ipairs(CONTROLS[name]) do
		for key in pairs(getBoundKeys(control) or {}) do
			if getKeyState(key) then
				return true
			end
		end
	end
	return false
end

-- A sound, and sparks at the top of the pole
local function bump(number, strength)
	local now = getTickCount()
	if strength < 0.7 or now - (lastBumps[number] or 0) < BUMP_PAUSE then
		return
	end
	lastBumps[number] = now
	local place = Bumper.getPlace(number)
	RideView.playOnce("bump", place[1], place[2], place[3] + 0.5, math.min(1, 0.25 + strength * 0.14), 0.9 + math.random() * 0.25)
	local x, y = Park.toWorld(place, 0, -0.93, 4)
	fxAddSparks(x, y, CEILING, 0, 0, -1, 1, math.min(12, math.floor(2 + strength * 2)))
end

local function isNewHit(other)
	if lastHits[other] and getTickCount() - lastHits[other] < Bumper.HIT_PAUSE then
		return false
	end
	lastHits[other] = getTickCount()
	return true
end

---- Moving

local function moveOwnCar(view, seconds)
	local car, gas, wheel = Bumper.cars[ownCar], 0, 0
	if view.state.phase == "riding" then
		gas = (isHeld("gas") and 1 or 0) - (isHeld("back") and 1 or 0)
		wheel = (isHeld("right") and 1 or 0) - (isHeld("left") and 1 or 0)
	end
	while seconds > 0 do
		Bumper.drive(car, gas, wheel, math.min(seconds, MAX_STEP))
		seconds = seconds - MAX_STEP
		for other, place in ipairs(Bumper.cars) do
			local hit = other ~= ownCar and Bumper.hitCar(car, place)
			if hit and isNewHit(other) then
				Bumper.push(car, hit[2], hit[3], hit[1], hit[4], hit[5])
				table.insert(hits, { other, -hit[2], -hit[3], hit[1], hit[6], hit[7] })
				bump(ownCar, hit[8])
			end
		end
		bump(ownCar, Bumper.hitWalls(car))
	end
	Bumper.limit(car)
	if getTickCount() - lastSend >= SEND_INTERVAL then
		lastSend = getTickCount()
		triggerServerEvent("park:drive", resourceRoot, Bumper.pack({ car }), hits)
		hits = {}
	end
end

local function moveOtherCars(seconds)
	local age = math.min(MAX_AGE, (getTickCount() - newsTick) / 1000)
	local share = 1 - math.exp(-FOLLOWING * seconds)
	for number, car in ipairs(Bumper.cars) do
		local new = news[number]
		if number ~= ownCar and new then
			local difference = (new[3] + new[6] * age - car[3] + math.pi) % (2 * math.pi) - math.pi
			car[1], car[2] = car[1] + (new[1] + new[4] * age - car[1]) * share, car[2] + (new[2] + new[5] * age - car[2]) * share
			car[3] = car[3] + difference * share
			car[4], car[5], car[6] = new[4], new[5], new[6]
		end
	end
end

addEvent("park:cars", true)
addEventHandler("park:cars", resourceRoot, function(text)
	local cars = Bumper.unpack(text, Bumper.CARS)
	if not cars then
		return
	end
	for number, car in ipairs(cars) do -- a car that changes its speed at once has bumped into something
		local old = news[number]
		if old and number ~= ownCar then
			bump(number, math.max(0, getDistanceBetweenPoints2D(car[4], car[5], old[4], old[5]) - 0.8))
		end
	end
	news, newsTick = cars, getTickCount()
end)

-- Another car hit the own one, and its game or the server noticed it first
addEvent("park:hit", true)
addEventHandler("park:hit", resourceRoot, function(other, x, y, strength, armX, armY)
	if ownCar and isNewHit(other) then
		Bumper.push(Bumper.cars[ownCar], x, y, strength, armX, armY)
		bump(ownCar, strength)
	end
end)

---- The view

local function removeDrivers()
	for _, ped in pairs(drivers) do
		if isElement(ped) then
			destroyElement(ped)
		end
	end
	drivers = {}
end

local function createDrivers(bots)
	removeDrivers()
	for number, skin in pairs(bots) do
		local place = Bumper.getPlace(number)
		local ped = createPed(skin, place[1], place[2], place[3] + 1)
		if ped then
			local animation = Park.POSES.drive.animation
			setElementCollisionsEnabled(ped, false)
			setElementFrozen(ped, true)
			setPedAnimation(ped, animation[1], animation[2], -1, true, false, false, false)
			setElementData(ped, "park:person", true, false)
			drivers[number * 2 - 1] = ped
		end
	end
end

RideView.add("bumper", {
	center = { Bumper.X, Bumper.Y, Park.DECK + 2 },

	load = function()
		local loaded = {}
		for number = 1, Bumper.CARS do
			objects[number] = RideView.createObject(FILES[(number - 1) % #FILES + 1], Bumper.getPlace(number), loaded)
			if not objects[number] then
				return false
			end
		end
	end,

	onState = function(view, isNewPhase)
		local state = view.state
		local isMoving = state.phase == "riding" or state.phase == "opening"
		local cars = Bumper.unpack(state.extra.cars, Bumper.CARS)
		ownCar = nil
		for number = 1, Bumper.CARS do
			if isMoving and Bumper.getDriver(number, state.riders) == localPlayer then
				ownCar = number
			end
		end
		if not isMoving or isNewPhase and view.lastPhase ~= "riding" then -- or else they go there smoothly
			for number, car in ipairs(cars) do
				Bumper.cars[number] = car
			end
		end
		view.lastPhase = state.phase
		news, newsTick, view.isPlaced = Bumper.unpack(state.extra.cars, Bumper.CARS), getTickCount(), false
		if isNewPhase and state.phase == "riding" then
			lastHits, hits = {}, {}
		end
		if not isNewPhase then
			return
		elseif state.phase == "closing" or isMoving and not next(drivers) then
			createDrivers(state.extra.bots)
		elseif not isMoving then
			removeDrivers()
		end
	end,

	getExtraRiders = function()
		return drivers
	end,

	onFrame = function(view)
		local seconds = math.min(0.25, (getTickCount() - lastFrame) / 1000)
		lastFrame = getTickCount()
		if view.state.phase == "riding" or view.state.phase == "opening" then
			if ownCar then
				moveOwnCar(view, seconds)
			end
			moveOtherCars(seconds)
		end
	end,

	place = function()
		for number, object in ipairs(objects) do
			RideView.placeObject(object, Bumper.getPlace(number))
		end
	end,

	getSpeed = function(_, seat)
		local car = Bumper.cars[math.ceil(seat / 2)]
		return math.sqrt(car[4] * car[4] + car[5] * car[5])
	end,

	getOutside = function(_, seat)
		local number = math.ceil(seat / 2)
		local x, y, z = Park.toWorld(Bumper.getPlace(number), 0, 0.6, 1)
		return x, y, z, 4.4, -Bumper.cars[number][3]
	end,

	-- under the roof and between the walls
	limitCamera = function(x, y, z)
		return math.max(Bumper.X - 10, math.min(Bumper.X + 10, x)), math.max(Bumper.Y - 9.7, math.min(Bumper.Y + 9.7, y)), math.max(Park.DECK + 0.6, math.min(Park.DECK + 3.9, z))
	end,

	isDriver = function(seat)
		return ownCar == math.ceil(seat / 2)
	end,

	help = function(_, seat)
		return ownCar == math.ceil(seat / 2) and "W A S D  drive      V  change the view" or "Hold SPACE  hands up      V  change the view"
	end,

	getStatus = function(view)
		return view.state.phase == "riding" and view.ends and math.max(0, math.ceil((view.ends - getTickCount()) / 1000)) .. " s" or nil
	end,

	loops = {
		{ name = "hum", distance = 45, near = 6, get = function()
			local fast = 0
			for _, car in ipairs(Bumper.cars) do
				fast = fast + math.min(6, math.sqrt(car[4] * car[4] + car[5] * car[5]))
			end
			return 0.12 + fast * 0.012, 0.9 + fast * 0.008, Bumper.X, Bumper.Y, Park.DECK + 1.5
		end },
	},

	lights = {
		{ 11, 255, 110, 210, get = function() return Bumper.X - 5, Bumper.Y, Park.DECK + 3.4 end },
		{ 11, 110, 200, 255, get = function() return Bumper.X + 5, Bumper.Y, Park.DECK + 3.4 end },
	},
})

addEventHandler("onClientResourceStop", resourceRoot, removeDrivers)
