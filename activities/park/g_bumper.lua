--[[
	The bumper cars of Bumper Bay. A player's own game moves the car that this player drives, the server moves all others. Both use
	the rules in here. Positions are metres from the middle of the hall; an angle of 0 looks north and grows to the left.
]]

Bumper = {
	CARS = 10,
	X = 448.25, Y = -2074.5,
	FLOOR = 0.14, -- above the deck
	cars = {}, -- [number] = { x, y, angle, speedX, speedY, spin }
}

local HALF_X, HALF_Y = 8.6, 7.4 -- of the floor inside the rubber wall
local RADIUS, OFFSET = 0.78, 0.3 -- a car is two circles, one in the front and one in the back
local FORWARD, BACKWARD = 5.8, 3 -- metres per second
local POWER, ROLLING = 5, 2.2 -- how fast it gets faster, and slower without power
local GRIP = 4.5 -- how fast it stops sliding sideways
local TURNING, TURNING_DELAY = 2.6, 6
local WALL_BOUNCE, CAR_BOUNCE = 0.55, 0.65
local LEAST_KICK = 0.9
local SPINNING = 0.8 -- how much a hit at the side turns a car

-- Before the first ride the cars stand along three walls. Later they stay where the last ride ended.
local START = {
	{ -6.75, -6.1, 0 }, { -4.05, -6.1, 0 }, { -1.35, -6.1, 0 }, { 1.35, -6.1, 0 }, { 4.05, -6.1, 0 }, { 6.75, -6.1, 0 },
	{ 7.3, -1.6, 90 }, { 7.3, 1.9, 90 }, { -7.3, -1.6, 270 }, { -7.3, 1.9, 270 },
}
for number, place in ipairs(START) do
	Bumper.cars[number] = { place[1], place[2], math.rad(place[3]), 0, 0, 0 }
end

function Bumper.getPlace(number)
	local car = Bumper.cars[number]
	return Park.getUpright(Bumper.X + car[1], Bumper.Y + car[2], Park.DECK + Bumper.FLOOR, car[3])
end

-- Beside the car. When there is a wall, on the other side of it.
function Bumper.getExit(number, isLeft)
	local place = Bumper.getPlace(number)
	local side = isLeft and -1.4 or 1.4
	local x, y, z = Park.toWorld(place, side, -0.2, 1)
	if math.abs(x - Bumper.X) > HALF_X - 0.4 or math.abs(y - Bumper.Y) > HALF_Y - 0.4 then
		x, y, z = Park.toWorld(place, -side, isLeft and -0.7 or 0.3, 1)
	end
	x = Bumper.X + math.max(0.4 - HALF_X, math.min(HALF_X - 0.4, x - Bumper.X))
	y = Bumper.Y + math.max(0.4 - HALF_Y, math.min(HALF_Y - 0.4, y - Bumper.Y))
	return x, y, z, math.deg(Bumper.cars[number][3])
end

---- Driving

-- gas and wheel are between -1 and 1, wheel 1 is to the right
function Bumper.drive(car, gas, wheel, seconds)
	local frontX, frontY = -math.sin(car[3]), math.cos(car[3])
	local rightX, rightY = frontY, -frontX
	local forward = car[4] * frontX + car[5] * frontY
	local sideways = (car[4] * rightX + car[5] * rightY) * math.exp(-GRIP * seconds)
	local target = gas > 0 and FORWARD * gas or BACKWARD * gas
	local change = (gas ~= 0 and POWER or ROLLING) * seconds
	forward = forward + math.max(-change, math.min(change, target - forward))
	local turning = -wheel * TURNING * (0.3 + 0.7 * math.min(1, math.abs(forward) / 2)) * (forward < -0.3 and -1 or 1)
	car[6] = car[6] + (turning - car[6]) * (1 - math.exp(-TURNING_DELAY * seconds))
	car[4], car[5] = frontX * forward + rightX * sideways, frontY * forward + rightY * sideways
	car[1], car[2], car[3] = car[1] + car[4] * seconds, car[2] + car[5] * seconds, car[3] + car[6] * seconds
end

-- A push along (normalX, normalY) at a point that is (armX, armY) away from the middle of the car
function Bumper.push(car, normalX, normalY, strength, armX, armY)
	car[4], car[5] = car[4] + normalX * strength, car[5] + normalY * strength
	car[6] = car[6] + (armX * normalY - armY * normalX) * strength * SPINNING
end

-- Keeps the car between the walls. Returns how hard it hit one.
function Bumper.hitWalls(car)
	local hardest = 0
	for _, side in ipairs({ OFFSET, -OFFSET }) do
		local armX, armY = -math.sin(car[3]) * side, math.cos(car[3]) * side
		for axis, half in ipairs({ HALF_X, HALF_Y }) do
			local position = car[axis] + (axis == 1 and armX or armY)
			local tooFar = math.abs(position) - (half - RADIUS)
			if tooFar > 0 then
				local away = position > 0 and -1 or 1
				local speed = -car[axis + 3] * away
				car[axis] = car[axis] + tooFar * away
				if speed > 0 then
					Bumper.push(car, axis == 1 and away or 0, axis == 2 and away or 0, speed * (1 + WALL_BOUNCE), armX, armY)
					hardest = math.max(hardest, speed)
				end
			end
		end
	end
	return hardest
end

-- Keeps the car out of another one. Returns nothing if they don't touch or don't come closer, or else the hit:
-- { strength, x, y (the direction of the push for this car), armX, armY, the arm of the other car (x, y), speed }
function Bumper.hitCar(car, other)
	local distanceX, distanceY = car[1] - other[1], car[2] - other[2]
	if distanceX * distanceX + distanceY * distanceY > (2 * (RADIUS + OFFSET)) ^ 2 then
		return
	end
	local deepest, normalX, normalY, armX, armY, otherArmX, otherArmY = 0
	for _, side in ipairs({ OFFSET, -OFFSET }) do
		local x, y = -math.sin(car[3]) * side, math.cos(car[3]) * side
		for _, otherSide in ipairs({ OFFSET, -OFFSET }) do
			local otherX, otherY = -math.sin(other[3]) * otherSide, math.cos(other[3]) * otherSide
			local gapX, gapY = distanceX + x - otherX, distanceY + y - otherY
			local gap = math.sqrt(gapX * gapX + gapY * gapY)
			if 2 * RADIUS - gap > deepest then
				deepest, armX, armY, otherArmX, otherArmY = 2 * RADIUS - gap, x, y, otherX, otherY
				if gap > 0.01 then
					normalX, normalY = gapX / gap, gapY / gap
				else
					normalX, normalY = 1, 0
				end
			end
		end
	end
	if deepest <= 0 then
		return
	end
	car[1], car[2] = car[1] + normalX * deepest * 0.6, car[2] + normalY * deepest * 0.6
	local speed = (other[4] - car[4]) * normalX + (other[5] - car[5]) * normalY
	if speed <= 0.05 then
		return
	end
	return { math.max(LEAST_KICK, speed * (1 + CAR_BOUNCE) / 2), normalX, normalY, armX, armY, otherArmX, otherArmY, speed }
end

-- The same two cars push each other only once in this time (ms), also when both games notice the same hit.
Bumper.HIT_PAUSE = 350

---- Sending: two characters for every number

function Bumper.pack(cars)
	local text = {}
	for _, car in ipairs(cars) do
		for index = 1, 6 do
			local value = car[index]
			if index == 3 then
				value = (value + math.pi) % (2 * math.pi) - math.pi
			end
			local number = math.max(0, math.min(65535, math.floor(value * 1000 + 32768.5)))
			table.insert(text, string.char(math.floor(number / 256), number % 256))
		end
	end
	return table.concat(text)
end

-- Returns the cars, or nothing if it isn't text for this many cars
function Bumper.unpack(text, count)
	if type(text) ~= "string" or #text ~= count * 12 then
		return
	end
	local cars = {}
	for number = 1, count do
		cars[number] = {}
		for index = 1, 6 do
			local high, low = text:byte((number - 1) * 12 + index * 2 - 1, (number - 1) * 12 + index * 2)
			cars[number][index] = (high * 256 + low - 32768) / 1000
		end
	end
	return cars
end

-- Nobody can drive through a wall or faster than a car goes, whatever a game says.
function Bumper.limit(car)
	car[1] = math.max(-HALF_X, math.min(HALF_X, car[1]))
	car[2] = math.max(-HALF_Y, math.min(HALF_Y, car[2]))
	for index = 4, 6 do
		car[index] = math.max(-9, math.min(9, car[index]))
	end
end

function Bumper.isInside(x, y)
	return math.abs(x - Bumper.X) < HALF_X and math.abs(y - Bumper.Y) < HALF_Y
end

-- Who drives: the one on the left, or on the right when nobody sits there
function Bumper.getDriver(number, riders)
	return riders[number * 2 - 1] or riders[number * 2]
end
