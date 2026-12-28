-- The Santa Maria Fun Pier: what the server and the players' games both need to know.

Park = {}

Park.GOVERNMENT = 3 -- this faction gets the money and pays the people who work here
Park.TICKET_ITEM = 279
Park.PASS_ITEM = 280
Park.PASS_HOURS = 24
Park.PASS_PRICE = 1500

-- The rides themselves with their prices and wages are in g_rides.lua.

-- A worker gets money for every rider, but somebody with a day pass counts only a few times in an hour.
Park.PAID_PASS_RIDES = 3

Park.DECK = 6.84 -- height of the wooden floor
Park.CENTER = { 385, -2045 }
Park.COUNTER = { 353.9, -2016.25, 7.84 }
Park.DESK_DISTANCE = 4.5 -- a worker who goes further away from the desk gives the ride back

---- The train

Park.CARS = 6
Park.CAR_LENGTH = 2.25
Park.SEAT = { 0.35, -0.24, 0.66 } -- in the car: right (or left), front, up
Park.WHEELS = 0.68 -- from the middle of a car to its wheels
Park.BAR = { 0, 0.55, 0.50 } -- the bar over the legs turns around this place

---- Where the train is

local function getPoint(distance)
	local points, position = Track.POINTS, distance / Track.STEP
	local count, index = #points, math.floor(position)
	local t = position - index
	local a, b, c, d = points[(index - 1) % count + 1], points[index % count + 1], points[(index + 1) % count + 1], points[(index + 2) % count + 1]
	return a, b, c, d, t
end

local function curve(a, b, c, d, t)
	return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
end

local function getPosition(distance)
	local a, b, c, d, t = getPoint(distance)
	return curve(a[1], b[1], c[1], d[1], t), curve(a[2], b[2], c[2], d[2], t), curve(a[3], b[3], c[3], d[3], t)
end

-- How far the first car is after this time (ms) of a ride
function Park.getDistance(time)
	local position = math.max(0, math.min(Track.DURATION, time)) / 100
	local index = math.floor(position)
	local list = Track.DISTANCES
	local b = list[index + 1]
	local c = list[index + 2] or b
	local a, d = list[index] or b, list[index + 3] or c
	return Track.PARKED + math.max(b, math.min(c, curve(a, b, c, d, position - index)))
end

-- The place of a car (1 is the first): position, right, front, up
function Park.getCar(distance, car)
	distance = distance - (car - 1) * Park.CAR_LENGTH
	local x1, y1, z1 = getPosition(distance + Park.WHEELS)
	local x2, y2, z2 = getPosition(distance - Park.WHEELS)
	local frontX, frontY, frontZ = x1 - x2, y1 - y2, z1 - z2
	local length = math.sqrt(frontX * frontX + frontY * frontY + frontZ * frontZ)
	frontX, frontY, frontZ = frontX / length, frontY / length, frontZ / length
	local _, b, c, _, t = getPoint(distance)
	local upX, upY, upZ = b[4] + (c[4] - b[4]) * t, b[5] + (c[5] - b[5]) * t, b[6] + (c[6] - b[6]) * t
	-- right = front x up, and up again so that all three stand straight on each other
	local rightX, rightY, rightZ = frontY * upZ - frontZ * upY, frontZ * upX - frontX * upZ, frontX * upY - frontY * upX
	length = math.sqrt(rightX * rightX + rightY * rightY + rightZ * rightZ)
	rightX, rightY, rightZ = rightX / length, rightY / length, rightZ / length
	upX, upY, upZ = rightY * frontZ - rightZ * frontY, rightZ * frontX - rightX * frontZ, rightX * frontY - rightY * frontX
	return { (x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2, rightX, rightY, rightZ, frontX, frontY, frontZ, upX, upY, upZ }
end

---- Places: position, right, front, up. A seat or an object is somewhere in such a place.

-- From inside the place to the world
function Park.toWorld(place, right, front, up)
	return place[1] + place[4] * right + place[7] * front + place[10] * up,
		place[2] + place[5] * right + place[8] * front + place[11] * up,
		place[3] + place[6] * right + place[9] * front + place[12] * up
end

-- A place that stands upright and is turned around the vertical axis (radians, 0 looks north)
function Park.getUpright(x, y, z, angle)
	local cosine, sine = math.cos(angle), math.sin(angle)
	return { x, y, z, cosine, sine, 0, -sine, cosine, 0, 0, 0, 1 }
end
