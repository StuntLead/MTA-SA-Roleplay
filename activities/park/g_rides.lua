--[[
	All rides of the park: names, prices, seats, and how they move. A movement depends only on the time since the start, and on a
	random number that the server sends, so everybody sees the same. The Ferris wheel never stops and has its own rules.

	getSeat(seat, time, variation)  the place that the seat belongs to, and where in it somebody sits: right, front, up
	getExit(seat)                   where somebody stands after the ride: x, y, z, rotation
	isAt(x, y, z)                   somebody who is here can reach the seats
	isDangerous(x, y, z), gate      nobody may stand here while the ride moves; they are brought to the gate
]]

local DECK = Park.DECK
local STANDING = 1 -- from the floor to the middle of somebody who stands there

-- One ride. boarding = people can sit down, closing = the bars go down, riding, opening = the bars go up.
local function getTimes(riding, closing, opening)
	return {
		boarding = 25000, -- since the first one sat down
		full = 6000, -- when all seats are taken
		worker = 90000, -- a worker decides when it starts, but nobody waits longer than this
		closing = closing or 3500, riding = riding, opening = opening or 2500,
	}
end

local function isInBox(x, y, z, x1, x2, y1, y2, z1)
	return x >= x1 and x <= x2 and y >= y1 and y <= y2 and z >= z1 and z <= z1 + 4
end

local function ease(t)
	t = math.max(0, math.min(1, t))
	return t * t * (3 - 2 * t)
end

-- How somebody sits: the animation, the eyes and the place for the camera that looks at the face (seen from the seat: right, front, up)
Park.POSES = {
	car = { animation = { "ped", "car_sitp" }, eyes = { 0, -0.05, 0.72 }, camera = { 0, 1.5, 1.1 }, face = { 0, -0.15, 0.55 } },
	drive = { animation = { "ped", "car_sit" }, eyes = { 0, -0.05, 0.72 }, camera = { 0, 1.7, 1.25 }, face = { 0, -0.15, 0.5 } },
	sit = { animation = { "int_office", "off_sit_idle_loop" }, eyes = { 0, 0.16, 0.36 }, camera = { 0, 1.15, 0.85 }, face = { 0, 0, 0.2 } },
	horse = { animation = { "biked", "biked_ride" }, eyes = { 0, 0.26, 0.76 }, camera = { -1.1, 1.5, 1.1 }, face = { 0, 0, 0.45 } },
}

function Park.getPose(ride, seat)
	return Park.POSES[ride.pose == "drive" and seat % 2 == 0 and "car" or ride.pose]
end

Park.RIDE_ORDER = { "coaster", "tower", "bumper", "ship", "carousel", "wheel" }
Park.RIDES = {}

---- Neon Serpent, the roller coaster

Park.RIDES.coaster = {
	name = "Neon Serpent", kind = "Roller coaster", price = 400, wage = 60,
	seats = Park.CARS * 2, -- 1 and 2 are in the first car: left, right
	pose = "car", reach = 2.9,
	times = getTimes(Track.DURATION),
	desk = { 318.45, -2061.3, 9.9 },
	operator = { "Gus Hartley", 217, 0, "Gus" },
	welcome = "Welcome aboard the Neon Serpent! We start in 25 seconds.", start = "Hands and feet inside, please. Have fun!",
	goodbye = "Welcome back! The way out is down the stairs behind me.",
	getSeat = function(seat, time)
		return Park.getCar(Park.getDistance(time), math.ceil(seat / 2)), seat % 2 == 1 and -Park.SEAT[1] or Park.SEAT[1], Park.SEAT[2], Park.SEAT[3]
	end,
	getExit = function(seat)
		return 318.6 + (seat % 2) * 0.9, Park.getCar(Track.PARKED, math.ceil(seat / 2))[2], 9.9, 270
	end,
	isAt = function(x, y, z)
		return isInBox(x, y, z, 316.9, 322.8, -2062.2, -2039.4, 8.8)
	end,
}

---- Starlight Carousel: 12 horses outside, 8 dolphins inside. It turns a whole number of times, so everybody gets off where they got on.

local CAROUSEL = { x = 423.5, y = -2027.5, horses = 12, dolphins = 8, turns = 7, wave = 0.24, waves = 3, time = 75000, faster = 8000, slower = 10000 }
Park.CAROUSEL = CAROUSEL

function CAROUSEL.getAngle(time)
	time = math.max(0, math.min(CAROUSEL.time, time))
	local total = CAROUSEL.turns * 2 * math.pi
	local speed = total / (CAROUSEL.time - (CAROUSEL.faster + CAROUSEL.slower) / 2)
	if time < CAROUSEL.faster then
		return speed * time * time / (2 * CAROUSEL.faster)
	elseif time < CAROUSEL.time - CAROUSEL.slower then
		return speed * (time - CAROUSEL.faster / 2)
	end
	return total - speed * (CAROUSEL.time - time) ^ 2 / (2 * CAROUSEL.slower)
end

-- Where the seat is when nothing turns: angle, distance to the middle
local function getAnimal(seat)
	if seat <= CAROUSEL.horses then
		return 2 * math.pi * seat / CAROUSEL.horses, 5.15
	end
	return 2 * math.pi * (seat - CAROUSEL.horses - 0.5) / CAROUSEL.dolphins, 3.2
end

Park.RIDES.carousel = {
	name = "Starlight Carousel", kind = "Carousel", price = 150, wage = 25, seats = CAROUSEL.horses + CAROUSEL.dolphins,
	pose = "horse", reach = 2.6,
	times = getTimes(CAROUSEL.time, 2000, 1500),
	desk = { 416.65, -2030.7, DECK + STANDING },
	operator = { "Rosie Bell", 194, 90, "Rosie" },
	welcome = "Pick your favourite animal! We start in 25 seconds.", start = "Hold on tight to the pole. Here we go!",
	goodbye = "That was lovely! The way out is over there in the south.",
	getSeat = function(seat, time)
		local angle, distance = getAnimal(seat)
		local turned = CAROUSEL.getAngle(time)
		local height = CAROUSEL.wave * math.sin(seat * 2.4 + CAROUSEL.waves * turned)
		angle = angle + turned
		return Park.getUpright(CAROUSEL.x + distance * math.cos(angle), CAROUSEL.y + distance * math.sin(angle), DECK + 1.42 + height, angle), 0, 0, 0
	end,
	getExit = function(seat)
		local angle = getAnimal(seat)
		return CAROUSEL.x + 7.3 * math.cos(angle), CAROUSEL.y + 7.3 * math.sin(angle), DECK + STANDING, math.deg(angle) - 90
	end,
	isAt = function(x, y, z)
		return (x - CAROUSEL.x) ^ 2 + (y - CAROUSEL.y) ^ 2 < 8.9 ^ 2 and z > DECK and z < DECK + 4
	end,
	isDangerous = function(x, y, z)
		return (x - CAROUSEL.x) ^ 2 + (y - CAROUSEL.y) ^ 2 < 6.4 ^ 2 and z > DECK and z < DECK + 5
	end,
	gate = { CAROUSEL.x - 10.4, CAROUSEL.y, DECK + STANDING, 270 },
}

---- Sky Drop, the drop tower. How long it waits at the top is a surprise.

local TOWER = { x = 450.25, y = -2028.75, seatsOnSide = 3, seatGap = 0.86, seatDistance = 1.9, seatHeight = 1.48, variations = 5 }
Park.TOWER = TOWER
local GRAVITY = 9.8

-- Steps of the ride: { how long in seconds, function(seconds since the start of the step) that returns the height }
local function climb(from, to, length)
	return { length, function(t) return from + (to - from) * ease(t / length) end }
end

local function wait(height, length)
	return { length, function() return height end }
end

local function fall(from, brake, to)
	local falling = math.sqrt(2 * (from - brake) / GRAVITY)
	local speed = GRAVITY * falling
	local slowness = speed * speed / (2 * (brake - to))
	return { falling, function(t) return from - GRAVITY * t * t / 2 end },
		{ speed / slowness, function(t) return brake - speed * t + slowness * t * t / 2 end }
end

local plans = {}
for variation = 1, TOWER.variations do
	local fall1, brake1 = fall(54, 19, 5)
	local fall2, brake2 = fall(36, 15, 4)
	local plan = {
		climb(0, 54, 19), wait(54, 0.7 + variation * 0.9), fall1, brake1, wait(5, 1.8),
		climb(5, 36, 9), wait(36, 0.4 + variation * 2 % 3 * 0.7), fall2, brake2, wait(4, 1.2), climb(4, 0, 3.5),
	}
	plan.length = 0
	for _, step in ipairs(plan) do
		plan.length = plan.length + step[1]
	end
	plans[variation] = plan
end

function TOWER.getHeight(time, variation)
	local plan = plans[variation or 1] or plans[1]
	local seconds = math.max(0, time) / 1000
	for _, step in ipairs(plan) do
		if seconds < step[1] then
			return step[2](seconds)
		end
		seconds = seconds - step[1]
	end
	return 0
end

-- The place of one side of the gondola (1 to 4), it looks away from the tower
function TOWER.getSide(side, time, variation)
	return Park.getUpright(TOWER.x, TOWER.y, DECK + TOWER.getHeight(time, variation), math.pi / 2 * (side - 1))
end

local function getTowerSeat(seat)
	return math.ceil(seat / TOWER.seatsOnSide), ((seat - 1) % TOWER.seatsOnSide - 1) * TOWER.seatGap
end

local towerTimes = getTimes()
towerTimes.riding = function(variation)
	return math.floor(plans[variation].length * 1000)
end

Park.RIDES.tower = {
	name = "Sky Drop", kind = "Drop tower", price = 300, wage = 45, seats = 4 * TOWER.seatsOnSide,
	pose = "sit", reach = 3, variations = TOWER.variations, times = towerTimes,
	desk = { 445.6, -2025.35, DECK + STANDING },
	operator = { "Lena Ortiz", 172, 90, "Lena" },
	welcome = "Welcome to the Sky Drop! 54 metres up and very fast down. We start in 25 seconds.", start = "Heads back, feet free. Don't look down!",
	goodbye = "Still alive? Great! The way out is in the south.",
	getSeat = function(seat, time, variation)
		local side, right = getTowerSeat(seat)
		return TOWER.getSide(side, time, variation), right, TOWER.seatDistance, TOWER.seatHeight
	end,
	getExit = function(seat)
		local side, right = getTowerSeat(seat)
		local x, y = Park.toWorld(TOWER.getSide(side, 0), right, 4.1, 0)
		return x, y, DECK + STANDING, (side - 1) * 90
	end,
	isAt = function(x, y, z)
		return isInBox(x, y, z, TOWER.x - 6.6, TOWER.x + 6.6, TOWER.y - 6.4, TOWER.y + 6.4, DECK)
	end,
	isDangerous = function(x, y, z)
		return isInBox(x, y, z, TOWER.x - 3.2, TOWER.x + 3.2, TOWER.y - 3.2, TOWER.y + 3.2, DECK)
	end,
	gate = { TOWER.x - 8.2, TOWER.y, DECK + STANDING, 270 },
}

---- Salty Kraken, the pirate ship. It swings around an axle; both halves of the people on it look at each other.

local SHIP = {
	x = 421.5, y = -2074.75, axle = DECK + 12.2, time = 64000, swing = 6400, angle = math.rad(72), faster = 26000, slower = 20000,
	rows = { { 1.35, -10.72 }, { 2.55, -10.5 }, { 3.75, -10.22 } }, -- of one half: from the middle, height of the floor
	seatGap = 0.7, seatHeight = 0.95,
}
Park.SHIP = SHIP

function SHIP.getAngle(time)
	if time <= 0 or time >= SHIP.time then
		return 0
	end
	return SHIP.angle * ease(time / SHIP.faster) * ease((SHIP.time - time) / SHIP.slower) * math.sin(2 * math.pi * time / SHIP.swing)
end

-- half: 1 sits in the north and looks south, -1 the other way round
function SHIP.getPlace(half, time)
	local angle = SHIP.getAngle(time)
	local cosine, sine = math.cos(angle), math.sin(angle)
	return { SHIP.x, SHIP.y, SHIP.axle, -half, 0, 0, 0, -half * cosine, -half * sine, 0, -sine, cosine }
end

local function getShipSeat(seat)
	local half = seat <= 9 and 1 or -1
	local row = math.ceil(((seat - 1) % 9 + 1) / 3)
	return half, row, ((seat - 1) % 3 - 1) * SHIP.seatGap
end

Park.RIDES.ship = {
	name = "Salty Kraken", kind = "Pirate ship", price = 250, wage = 40, seats = 18,
	pose = "sit", reach = 4.3, times = getTimes(SHIP.time),
	desk = { SHIP.x + 4.05, SHIP.y - 2.75, DECK + 1.05 + STANDING },
	operator = { "Captain Barnaby Reed", 61, 270, "Captain Reed" },
	welcome = "Ahoy! Come aboard, the Kraken sails in 25 seconds!", start = "Hold on to your hats, a storm is coming!",
	goodbye = "Land in sight! Mind the stairs, sailors.",
	getSeat = function(seat, time)
		local half, row, right = getShipSeat(seat)
		return SHIP.getPlace(half, time), right, -SHIP.rows[row][1], SHIP.rows[row][2] + SHIP.seatHeight
	end,
	getExit = function(seat)
		local half, row, right = getShipSeat(seat)
		return SHIP.x + 2.9 + (right / SHIP.seatGap + 1) * 0.55, SHIP.y + half * math.min(3.1, SHIP.rows[row][1]), DECK + 1.05 + STANDING, 270
	end,
	isAt = function(x, y, z)
		return isInBox(x, y, z, SHIP.x + 1.7, SHIP.x + 5.7, SHIP.y - 3.8, SHIP.y + 3.8, DECK + 1.6)
	end,
	isDangerous = function(x, y, z)
		return isInBox(x, y, z, SHIP.x - 1.8, SHIP.x + 1.8, SHIP.y - 9.3, SHIP.y + 9.3, DECK)
	end,
	gate = { SHIP.x + 10.2, SHIP.y, DECK + STANDING, 90 },
}

---- Bumper Bay: 10 cars for two people each. How they drive is in g_bumper.lua.

Park.RIDES.bumper = {
	name = "Bumper Bay", kind = "Bumper cars", price = 250, wage = 40, seats = Bumper.CARS * 2, -- 1 and 2 are in the first car: left, right
	pose = "drive", reach = 2.3, times = getTimes(90000, 2000, 3000),
	desk = { Bumper.X + 3.6, Bumper.Y + 9.75, DECK + Bumper.FLOOR + STANDING },
	operator = { "Hank Morrow", 171, 180, "Hank" },
	welcome = "Pick a car, any car! The power goes on in 25 seconds.", start = "Power is on! Bump whoever you like!",
	goodbye = "Time is up! Leave the cars where they are and come out here.",
	getSeat = function(seat)
		return Bumper.getPlace(math.ceil(seat / 2)), seat % 2 == 1 and -0.3 or 0.3, -0.28, 0.62
	end,
	getExit = function(seat)
		return Bumper.getExit(math.ceil(seat / 2), seat % 2 == 1)
	end,
	isAt = function(x, y, z)
		return isInBox(x, y, z, Bumper.X - 10.4, Bumper.X + 10.4, Bumper.Y - 10, Bumper.Y + 10, DECK)
	end,
	isDangerous = function(x, y, z)
		return Bumper.isInside(x, y) and z > DECK and z < DECK + 4
	end,
	gate = { Bumper.X, Bumper.Y + 9, DECK + Bumper.FLOOR + STANDING, 180 },
}

---- Sunset Wheel, the Ferris wheel. It always turns: people get into the cabin at the bottom and get out after one round.

local WHEEL = {
	x = 389.8, y = -2028.5, z = DECK + 18.15, radius = 14.5, cabins = 12, inCabin = 4, round = 110000,
	window = math.rad(14), -- so far from the bottom people can get in and out
	pause = 15000, -- a worker can stop the wheel for this long
}
Park.WHEEL = WHEEL

-- The angle of a cabin from the bottom, between -pi and pi, when the wheel has turned this far
function WHEEL.getCabinAngle(cabin, turned)
	return (2 * math.pi * (cabin - 1) / WHEEL.cabins + turned + math.pi) % (2 * math.pi) - math.pi
end

function WHEEL.getCabin(cabin, turned)
	local angle = 2 * math.pi * (cabin - 1) / WHEEL.cabins + turned
	return Park.getUpright(WHEEL.x, WHEEL.y + WHEEL.radius * math.sin(angle), WHEEL.z - WHEEL.radius * math.cos(angle), 0)
end

local PLATFORM = DECK + 1.05

Park.RIDES.wheel = {
	name = "Sunset Wheel", kind = "Ferris wheel", price = 100, wage = 15, seats = WHEEL.cabins * WHEEL.inCabin,
	pose = "sit", reach = 4.2,
	desk = { WHEEL.x - 3.95, WHEEL.y + 3.3, PLATFORM + STANDING },
	operator = { "Walt Jensen", 189, 90, "Walt" },
	goodbye = "Beautiful up there, isn't it? Watch your step.",
	-- 1 and 2 look north, 3 and 4 look south
	getSeat = function(seat, turned)
		local cabin, slot = math.ceil(seat / WHEEL.inCabin), (seat - 1) % WHEEL.inCabin + 1
		local place = WHEEL.getCabin(cabin, turned)
		if slot > 2 then
			place[4], place[8] = -1, -1
		end
		return place, slot % 2 == 1 and -0.42 or 0.42, -0.66, -1.5
	end,
	getExit = function(seat)
		return WHEEL.x - 2.7 - (seat - 1) % 2 * 0.9, WHEEL.y + (((seat - 1) % WHEEL.inCabin) < 2 and -0.7 or 0.7), PLATFORM + STANDING, 90
	end,
	isAt = function(x, y, z)
		return isInBox(x, y, z, WHEEL.x - 5.5, WHEEL.x - 1.6, WHEEL.y - 4.4, WHEEL.y + 4.4, PLATFORM)
	end,
	isDangerous = function(x, y, z)
		return isInBox(x, y, z, WHEEL.x - 1.65, WHEEL.x + 1.65, WHEEL.y - 7.9, WHEEL.y + 7.9, DECK)
	end,
	gate = { WHEEL.x - 3.4, WHEEL.y, PLATFORM + STANDING, 270 },
}

for id, ride in pairs(Park.RIDES) do
	ride.id = id
end
