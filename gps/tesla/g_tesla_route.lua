-- Self-driving taxi: the line the car follows, and how fast it may drive on it.
-- The server and the player who moves the car use the same code, so they can take over from each other at any time.

TeslaRoute = {}

TESLA_VEHICLE_ID = 37
TESLA_PRICE = 1500 -- for the first kilometre
TESLA_KM_PRICE = 500 -- for each kilometre after that, also if it's only partly driven

-- Where people can go: the spot in front of the building, the car stops on the road next to it.
TESLA_DESTINATIONS = {
	{ name = "Pershing Square", x = 1487.1309, y = -1726.5537, z = 13.5469 },
	{ name = "Unity Station", x = 1815.6592, y = -1867.6729, z = 13.5704 },
}

-- The price of a ride, and its length rounded the way the app shows it
function TeslaRoute.getPrice(metres)
	metres = math.floor(metres / 100 + 0.5) * 100
	return TESLA_PRICE + TESLA_KM_PRICE * math.max(0, math.ceil(metres / 1000) - 1), metres
end

local STEP = 2 -- metres between two points of the line
local CURVE_FORCE = 2.2 -- m/s², how hard the car takes a curve
local BRAKING = 2.2 -- m/s², normal braking
local HARD_BRAKING = 4 -- m/s², what it does for a light that just turned yellow
local ACCELERATION = 2.2 -- m/s²
local UNDER_LIMIT = 2 / 3.6 -- m/s that it stays below the speed limit
local LIGHT_DISTANCE = 4.5 -- metres between the middle of the car and the line at a traffic light
local LIGHT_SPEED = 78 / 3.6 -- m/s at a traffic light, so that it can always stop when it turns yellow
local SIGNAL_DISTANCE = 35 -- metres before a turn at which it starts to signal

local sqrt, min, max, abs, floor = math.sqrt, math.min, math.max, math.abs, math.floor

function TeslaRoute.getAngleBetween(fromX, fromY, toX, toY) -- degrees, positive to the left
	return math.deg(math.atan2(fromX * toY - fromY * toX, fromX * toX + fromY * toY))
end

function TeslaRoute.getHeading(dirX, dirY) -- as a vehicle's Z rotation
	return math.deg(math.atan2(-dirX, dirY)) % 360
end

-- Rounds off corners that are too tight for a car. They come from junctions with little space between the roads.
local function roundCorners(route)
	for _ = 1, 40 do
		local isDone = true
		for index = 3, route.count - 2 do
			local x1, y1 = route.x[index] - route.x[index - 1], route.y[index] - route.y[index - 1]
			local x2, y2 = route.x[index + 1] - route.x[index], route.y[index + 1] - route.y[index]
			if abs(TeslaRoute.getAngleBetween(x1, y1, x2, y2)) > 11 * max(1, sqrt(x1 * x1 + y1 * y1)) then
				isDone = false
				for near = index - 1, index + 1 do
					route.x[near] = route.x[near] / 2 + (route.x[near - 1] + route.x[near + 1]) / 4
					route.y[near] = route.y[near] / 2 + (route.y[near - 1] + route.y[near + 1]) / 4
				end
			end
		end
		if isDone then
			return
		end
	end
end

-- knots: the places the car has to go through, { x, y, z, dirX, dirY, limit, light }.
-- limit is the speed limit in km/h from there to the next one, light the kind of traffic light it may have to wait for.
function TeslaRoute.build(knots)
	local route = { x = {}, y = {}, z = {}, s = {}, v = {}, t = {}, lights = {}, signals = {}, count = 0 }
	local limits = {}

	local function add(x, y, z, limit)
		local count = route.count + 1
		route.x[count], route.y[count], route.z[count], limits[count] = x, y, z, limit
		route.count = count
	end

	local knotAt = {}
	add(knots[1][1], knots[1][2], knots[1][3], knots[1][6])
	knotAt[1] = 1
	for index = 2, #knots do
		local from, to = knots[index - 1], knots[index]
		local distance = sqrt((to[1] - from[1]) ^ 2 + (to[2] - from[2]) ^ 2)
		if distance > 0.1 then
			-- a curve that leaves the first place and reaches the second one in the right direction, round in junctions
			local turn = abs(TeslaRoute.getAngleBetween(from[4], from[5], to[4], to[5]))
			local pull = distance * (0.333 + 0.057 * min(turn / 90, 2))
			local x1, y1 = from[1] + from[4] * pull, from[2] + from[5] * pull
			local x2, y2 = to[1] - to[4] * pull, to[2] - to[5] * pull
			local steps = max(1, floor(distance / STEP + 0.5))
			for step = 1, steps do
				local b = step / steps
				local a = 1 - b
				local p0, p1, p2, p3 = a * a * a, 3 * a * a * b, 3 * a * b * b, b * b * b
				add(p0 * from[1] + p1 * x1 + p2 * x2 + p3 * to[1], p0 * from[2] + p1 * y1 + p2 * y2 + p3 * to[2],
					from[3] + (to[3] - from[3]) * b, from[6])
			end
		end
		knotAt[index] = route.count
	end

	roundCorners(route)
	route.s[1] = 0
	for index = 2, route.count do
		route.s[index] = route.s[index - 1] + sqrt((route.x[index] - route.x[index - 1]) ^ 2 + (route.y[index] - route.y[index - 1]) ^ 2)
	end
	route.length = route.s[route.count]

	for index = 2, #knots do
		local from, to = knots[index - 1], knots[index]
		local start, stop = route.s[knotAt[index - 1]], route.s[knotAt[index]]
		if to[7] and to[7] > 0 then
			table.insert(route.lights, { s = stop - LIGHT_DISTANCE, kind = to[7] })
		end
		local turn = TeslaRoute.getAngleBetween(from[4], from[5], to[4], to[5])
		if abs(turn) > 35 and stop - start < 60 then
			table.insert(route.signals, { from = start - SIGNAL_DISTANCE, to = stop, side = turn > 0 and "left" or "right" })
		end
	end
	-- as fast as the limit and the curves allow
	local count = route.count
	for index = 1, count do
		local speed = max(limits[index] / 3.6 - UNDER_LIMIT, 1)
		if limits[index - 1] then
			speed = min(speed, max(limits[index - 1] / 3.6 - UNDER_LIMIT, 1))
		end
		local before, after = max(1, index - 2), min(count, index + 2)
		if after - before >= 2 then
			local x1, y1 = route.x[index] - route.x[before], route.y[index] - route.y[before]
			local x2, y2 = route.x[after] - route.x[index], route.y[after] - route.y[index]
			if x1 * x1 + y1 * y1 > 0.01 and x2 * x2 + y2 * y2 > 0.01 then
				local bend = math.rad(abs(TeslaRoute.getAngleBetween(x1, y1, x2, y2))) / max(1, (route.s[after] - route.s[before]) / 2)
				if bend > 0.0005 then
					speed = min(speed, max(sqrt(CURVE_FORCE / bend), 2))
				end
			end
		end
		route.v[index] = speed
	end

	for _, light in ipairs(route.lights) do
		local index = TeslaRoute.find(route, light.s)
		route.v[index] = min(route.v[index], LIGHT_SPEED)
	end

	-- slow down in time for what comes next
	route.v[count] = 0
	for index = count - 1, 1, -1 do
		route.v[index] = min(route.v[index], sqrt(route.v[index + 1] ^ 2 + 2 * BRAKING * (route.s[index + 1] - route.s[index])))
	end

	-- how long it takes, for the app
	local speed = 0
	route.t[1] = 0
	for index = 2, count do
		local distance = route.s[index] - route.s[index - 1]
		local reached = min(route.v[index], sqrt(speed * speed + 2 * ACCELERATION * distance))
		route.t[index] = route.t[index - 1] + distance / max((speed + reached) / 2, 0.5)
		speed = reached
	end
	return route
end

-- The point of the line before a distance
function TeslaRoute.find(route, s)
	local low, high = 1, route.count
	while high - low > 1 do
		local middle = floor((low + high) / 2)
		if route.s[middle] <= s then
			low = middle
		else
			high = middle
		end
	end
	return low
end

-- Place, direction, highest speed and slope at a distance
function TeslaRoute.getPoint(route, s)
	local index = TeslaRoute.find(route, s)
	local after = min(index + 1, route.count)
	local length = route.s[after] - route.s[index]
	local part = length > 0 and max(0, min(1, (s - route.s[index]) / length)) or 0
	local x, y, z = route.x[index], route.y[index], route.z[index]
	local dirX, dirY, slope = 0, 1, 0
	if length > 0 then
		dirX, dirY = (route.x[after] - x) / length, (route.y[after] - y) / length
		slope = (route.z[after] - z) / length
	end
	-- the direction turns smoothly from one piece to the next
	local other = part > 0.5 and after or index - 1
	if other >= 1 and other < route.count then
		local nextLength = route.s[other + 1] - route.s[other]
		if nextLength > 0 then
			local share = abs(part - 0.5)
			dirX = dirX * (1 - share) + (route.x[other + 1] - route.x[other]) / nextLength * share
			dirY = dirY * (1 - share) + (route.y[other + 1] - route.y[other]) / nextLength * share
			local size = sqrt(dirX * dirX + dirY * dirY)
			if size > 0 then
				dirX, dirY = dirX / size, dirY / size
			end
		end
	end
	local speed = sqrt(route.v[index] ^ 2 + (route.v[after] ^ 2 - route.v[index] ^ 2) * part)
	return { x = x + (route.x[after] - x) * part, y = y + (route.y[after] - y) * part, z = z + (route.z[after] - z) * part,
		dirX = dirX, dirY = dirY, speed = speed, slope = slope }
end

-- Where a place is along the line: the distance, and how far to the right of it. Only looks between two distances.
function TeslaRoute.locate(route, x, y, from, to)
	local best, bestS, bestSide
	for index = TeslaRoute.find(route, max(from, 0)), route.count - 1 do
		if route.s[index] > to then
			break
		end
		local x1, y1 = route.x[index], route.y[index]
		local length = route.s[index + 1] - route.s[index]
		if length > 0 then
			local dirX, dirY = (route.x[index + 1] - x1) / length, (route.y[index + 1] - y1) / length
			local along = max(0, min(length, (x - x1) * dirX + (y - y1) * dirY))
			local offX, offY = x - x1 - dirX * along, y - y1 - dirY * along
			local distance = offX * offX + offY * offY
			if not best or distance < best then
				best, bestS = distance, route.s[index] + along
				bestSide = (x - x1) * dirY - (y - y1) * dirX
			end
		end
	end
	if not best then
		return nil
	end
	return bestS, (bestSide < 0 and -1 or 1) * sqrt(best)
end

function TeslaRoute.getTimeLeft(route, s) -- seconds
	local lights = 0
	for _, light in ipairs(route.lights) do
		if light.s > s then
			lights = lights + 1
		end
	end
	return max(0, route.t[route.count] - route.t[TeslaRoute.find(route, s)]) + lights * 6
end

function TeslaRoute.getSignal(route, s)
	for _, signal in ipairs(route.signals) do
		if s >= signal.from and s <= signal.to then
			return signal.side
		end
	end
	return nil
end

-- kind 1 is the light for north and south, 2 the one for east and west
local GREEN = { [1] = { [0] = true, [5] = true, [8] = true, [9] = true }, [2] = { [3] = true, [5] = true, [7] = true, [9] = true } }
local YELLOW = { [1] = { [1] = true, [6] = true, [7] = true }, [2] = { [4] = true, [6] = true, [8] = true } }

local function getStoppingSpeed(distance)
	return distance < 0.6 and 0 or sqrt(2 * BRAKING * (distance - 0.3))
end

-- The highest speed at a distance along the line, with traffic lights and a place to stop at. The second value tells
-- how far away the light is that it has to wait for.
function TeslaRoute.getSpeed(route, s, speed, lightState, stopAt)
	local allowed = TeslaRoute.getPoint(route, s).speed
	local left = route.length - s
	if left < 0.6 then
		allowed = 0
	elseif allowed < 0.6 then
		allowed = 0.6 -- so that it gets to the end
	end

	local waitingFor
	for _, light in ipairs(route.lights) do
		local distance = light.s - s
		if distance > 120 then
			break
		elseif distance > -0.5 and not GREEN[light.kind][lightState] then
			local needed = speed * speed / (2 * max(distance, 0.1))
			if not (YELLOW[light.kind][lightState] and needed > HARD_BRAKING) then
				allowed = min(allowed, getStoppingSpeed(distance))
				waitingFor = waitingFor or distance
			end
		end
	end
	if stopAt then
		allowed = min(allowed, getStoppingSpeed(stopAt - s))
	end
	return allowed, waitingFor
end

-- The speed after some time, without jerks
function TeslaRoute.changeSpeed(speed, wanted, seconds, braking)
	if speed < wanted then
		return min(wanted, speed + ACCELERATION * seconds)
	end
	return max(wanted, speed - (braking or HARD_BRAKING) * seconds)
end

-- Where the car can stop from a speed
function TeslaRoute.getStopPlace(route, s, speed)
	return min(route.length, s + speed * speed / (2 * BRAKING) + speed * 0.5 + 0.5)
end
