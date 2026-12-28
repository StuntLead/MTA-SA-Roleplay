--[[
	The bumper cars on the server. A car with a player at the wheel is moved by the game of that player, which tells the server where
	it is ten times in a second. All other cars are moved here: some of them have a driver of the park, so there is always enough
	to bump into, and the rest can be pushed around.
]]

local TICK, SEND_INTERVAL = 50, 100
local DRIVING, MIN_BOTS = 6, 2 -- so many cars drive in total, and at least so many of them with drivers of the park
local LISTEN_DISTANCE = 90
local SKINS = { 7, 12, 14, 19, 21, 23, 29, 41, 56, 60, 69, 93, 101, 170, 185, 192, 193, 226, 233, 250 }

local bots = {} -- [car] = { skin, target, thinkAt, slowSince, reverseUntil, reverseWheel }
local lastHits = {} -- [car * 100 + other car] = time
local listeners, listenersAt = {}, 0
local timer, lastTick, lastSend

local function isPowered(state)
	return state.phase == "riding"
end

local function getRiders(state)
	local riders = {}
	for seat, rider in pairs(state.riders) do
		riders[seat] = rider.player
	end
	return riders
end

-- Is this hit new? The two cars push each other only once in a short time.
local function isNewHit(car, other)
	local key, now = car * 100 + other, getTickCount()
	if lastHits[key] and now - lastHits[key] < Bumper.HIT_PAUSE then
		return false
	end
	lastHits[key] = now
	return true
end

---- The drivers of the park

local function wrap(angle)
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function think(number, bot, riders)
	local now, car = getTickCount(), Bumper.cars[number]
	local speed = math.sqrt(car[4] * car[4] + car[5] * car[5])
	if bot.reverseUntil and now < bot.reverseUntil then
		return -1, bot.reverseWheel
	end
	if now >= bot.thinkAt then -- a new victim: mostly one with somebody inside
		bot.thinkAt = now + math.random(2500, 6000)
		local victims = {}
		for other = 1, Bumper.CARS do
			if other ~= number and (bots[other] or Bumper.getDriver(other, riders)) then
				table.insert(victims, other)
			end
		end
		bot.target = victims[math.random(math.max(1, #victims))]
	end
	if speed > 0.5 then
		bot.slowSince = now
	elseif now - bot.slowSince > 700 then -- stuck at a wall or another car
		bot.reverseUntil, bot.reverseWheel = now + math.random(600, 1300), math.random(0, 1) * 2 - 1
		bot.slowSince, bot.thinkAt = now + 1500, now + 700
	end
	local target = bot.target and Bumper.cars[bot.target]
	if not target then
		return 0.7, 0
	end
	local difference = wrap(math.atan2(-(target[1] - car[1]), target[2] - car[2]) - car[3])
	return math.abs(difference) > 1.6 and 0.55 or 0.95, math.max(-1, math.min(1, -difference * 1.6))
end

---- Moving

local function tick()
	local state, now = Rides.states.bumper, getTickCount()
	local seconds = math.min(0.15, (now - lastTick) / 1000)
	lastTick = now
	local riders = getRiders(state)
	local before = {}
	for number, car in ipairs(Bumper.cars) do
		before[number] = { unpack(car) }
	end
	for number, car in ipairs(Bumper.cars) do
		if not Bumper.getDriver(number, riders) then
			local gas, wheel = 0, 0
			if bots[number] and isPowered(state) then
				gas, wheel = think(number, bots[number], riders)
			end
			Bumper.drive(car, gas, wheel, seconds)
			for other, place in ipairs(before) do
				local hit = other ~= number and Bumper.hitCar(car, place)
				if hit and isNewHit(number, other) then
					Bumper.push(car, hit[2], hit[3], hit[1], hit[4], hit[5])
					local driver = Bumper.getDriver(other, riders)
					if driver then
						triggerClientEvent(driver, "park:hit", resourceRoot, number, -hit[2], -hit[3], hit[1], hit[6], hit[7])
					end
				end
			end
			Bumper.hitWalls(car)
			Bumper.limit(car)
		end
	end
	if now - listenersAt > 1500 then
		listeners, listenersAt = {}, now
		for _, player in ipairs(getElementsByType("player")) do
			if Park.isNear(player, Bumper.X, Bumper.Y, Park.DECK, LISTEN_DISTANCE) then
				table.insert(listeners, player)
			end
		end
	end
	if now - lastSend >= SEND_INTERVAL and #listeners > 0 then
		lastSend = now
		local here = {}
		for _, player in ipairs(listeners) do
			if isElement(player) then
				table.insert(here, player)
			end
		end
		listeners = here
		if #here > 0 then
			triggerClientEvent(here, "park:cars", resourceRoot, Bumper.pack(Bumper.cars))
		end
	end
end

-- From the driver of a car: where it is, and the cars that it hit
addEvent("park:drive", true)
addEventHandler("park:drive", resourceRoot, function(text, hits)
	local state, player = Rides.states.bumper, client
	if not player or state.phase ~= "riding" and state.phase ~= "opening" then
		return
	end
	local riders, number = getRiders(state)
	for car = 1, Bumper.CARS do
		if Bumper.getDriver(car, riders) == player then
			number = car
		end
	end
	local new = number and Bumper.unpack(text, 1)
	if not new then
		return
	end
	Bumper.limit(new[1])
	Bumper.cars[number] = new[1]
	for index = 1, type(hits) == "table" and math.min(3, #hits) or 0 do
		local hit = hits[index]
		local other, x, y, strength, armX, armY = nil
		if type(hit) == "table" then
			other, x, y, strength, armX, armY = tonumber(hit[1]), tonumber(hit[2]), tonumber(hit[3]), tonumber(hit[4]), tonumber(hit[5]), tonumber(hit[6])
		end
		local car = armY and other ~= number and Bumper.cars[other]
		local length = car and math.sqrt(x * x + y * y) or 0
		if length > 0.5 and length < 1.5 and strength > 0 and math.abs(armX) < 0.5 and math.abs(armY) < 0.5
			and getDistanceBetweenPoints2D(car[1], car[2], new[1][1], new[1][2]) < 4 and isNewHit(other, number) then
			strength = math.min(9, strength)
			local driver = Bumper.getDriver(other, riders)
			if driver then
				triggerClientEvent(driver, "park:hit", resourceRoot, number, x, y, strength, armX, armY)
			else
				Bumper.push(car, x, y, strength, armX, armY)
			end
		end
	end
end)

Rides.setHandler("bumper", {
	getExtra = function(state)
		local skins = {}
		for number, bot in pairs(bots) do
			skins[number] = bot.skin
		end
		return { cars = Bumper.pack(Bumper.cars), bots = skins }
	end,
	onClose = function(state)
		local riders, free = getRiders(state), {}
		bots = {}
		for number = 1, Bumper.CARS do
			if not Bumper.getDriver(number, riders) then
				table.insert(free, math.random(#free + 1), number)
			end
		end
		for index = 1, math.min(#free, math.max(MIN_BOTS, DRIVING - (Bumper.CARS - #free))) do
			bots[free[index]] = { skin = SKINS[math.random(#SKINS)], thinkAt = 0, slowSince = getTickCount() + 3000 }
		end
	end,
	onStart = function()
		lastTick, lastSend, listenersAt, lastHits = getTickCount(), 0, 0, {}
		if isTimer(timer) then
			killTimer(timer)
		end
		timer = setTimer(tick, TICK, 0)
	end,
	onEnd = function()
		if isTimer(timer) then
			killTimer(timer)
		end
		bots = {}
		for _, car in ipairs(Bumper.cars) do
			car[4], car[5], car[6] = 0, 0, 0
		end
	end,
})
