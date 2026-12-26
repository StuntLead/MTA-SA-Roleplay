-- Self-driving taxi: moves the car on the computer of one player nearby, see s_tesla_car.lua. The game's own physics keep
-- it on the ground and let its wheels roll, this file only gives it the right speed and direction in every frame.

local FOLLOW_GAP = 2.5 -- metres to a car with somebody in it
local STATIC_GAP = 6 -- metres to everything else, so that there is room to go around it
local PED_GAP = 3
local MARGIN = 0.35 -- metres that have to be free on both sides
local OBSTACLE_BRAKING = 3 -- m/s²
local EMERGENCY_BRAKING = 8
local SCAN_TIME, REPORT_TIME = 100, 300
local HONK_TIME, AROUND_TIME, PASS_TIME = 5000, 9000, 40000 -- how long something is in the way until it does that
local TOLL_BARRIER, TOLL_TIME = 968, 3000 -- the car doesn't have to pay, it goes through after a short stop
local AROUND_SPEED = 4 -- m/s
local WIDEST_SHIFT = 6 -- metres

local drive -- the drive this player may move or is moving
local passing = {}

local function getAngle(from, to)
	return (to - from + 180) % 360 - 180
end

local function getGround(x, y, z)
	local isHit, _, _, hitZ = processLineOfSight(x, y, z + 2.5, x, y, z - 6, true, false, false, true, false, false, false, false, drive.vehicle)
	return isHit and hitZ or nil
end

-- How far to the side of the line the car drives, to get around something
local function getShift(s)
	local shift = drive.shift
	if not shift or s <= shift.from or s >= shift.to then
		return 0, 0
	end
	local part, length, sign = 1, 1, 0
	if s < shift.full then
		length, sign = shift.full - shift.from, 1
		part = (s - shift.from) / length
	elseif s > shift.hold then
		length, sign = shift.to - shift.hold, -1
		part = (shift.to - s) / length
	end
	return shift.side * part * part * (3 - 2 * part), sign * shift.side * 6 * part * (1 - part) / length
end

local function placeOnLine(s, speed)
	local point = TeslaRoute.getPoint(drive.route, s)
	local side = getShift(s)
	local x, y = point.x + point.dirY * side, point.y - point.dirX * side
	local ground = getGround(x, y, point.z)
	if ground then
		setElementPosition(drive.vehicle, x, y, ground + getElementDistanceFromCentreOfMassToBaseOfModel(drive.vehicle) + 0.05)
	else
		setElementPosition(drive.vehicle, x, y, point.z + 0.8)
	end
	setElementRotation(drive.vehicle, math.deg(math.atan(point.slope)), 0, TeslaRoute.getHeading(point.dirX, point.dirY))
	setElementVelocity(drive.vehicle, point.dirX * speed / 50, point.dirY * speed / 50, point.slope * speed / 50)
	setElementAngularVelocity(drive.vehicle, 0, 0, 0)
	drive.s, drive.speed = s, speed
	drive.checkS, drive.checkTime = s, getTickCount()
end

-- What is on the road

-- Adds something to the list, if it's near the line: where it starts and ends, and how far it reaches to both sides
local function addObstacle(list, element, points, speedX, speedY, isDriven, gap)
	local route, s = drive.route, drive.s
	local front, back, low, high = math.huge, -math.huge, math.huge, -math.huge
	for _, point in ipairs(points) do
		local along, side = TeslaRoute.locate(route, point[1], point[2], s - 12, s + 70)
		if not along then
			return
		end
		front, back = math.min(front, along), math.max(back, along)
		low, high = math.min(low, side), math.max(high, side)
	end
	if back <= s - 11 or front >= math.min(s + 68, route.length - 0.1) or low > 12 or high < -12 then
		return
	end
	local direction = TeslaRoute.getPoint(route, front)
	list[#list + 1] = { element = element, front = front, back = back, low = low, high = high, isDriven = isDriven, gap = gap,
		speed = speedX * direction.dirX + speedY * direction.dirY }
end

local function getCorners(element, x, y)
	local x1, y1, _, x2, y2 = getElementBoundingBox(element)
	if not x1 then
		x1, y1, x2, y2 = -1, -2.4, 1, 2.4
	end
	local _, _, heading = getElementRotation(element)
	local cos, sin = math.cos(math.rad(heading)), math.sin(math.rad(heading))
	local corners = {}
	for _, corner in ipairs({ { x1, y1 }, { x1, y2 }, { x2, y1 }, { x2, y2 }, { (x1 + x2) / 2, (y1 + y2) / 2 } }) do
		corners[#corners + 1] = { x + corner[1] * cos - corner[2] * sin, y + corner[1] * sin + corner[2] * cos }
	end
	return corners
end

local function move(points, x, y)
	local moved = {}
	for index, point in ipairs(points) do
		moved[index] = { point[1] + x, point[2] + y }
	end
	return moved
end

-- Something that crosses the road counts where it will be, too
local function addMoving(list, element, points, speedX, speedY, isDriven, gap)
	addObstacle(list, element, points, speedX, speedY, isDriven, gap)
	local speed = math.sqrt(speedX * speedX + speedY * speedY)
	if speed > 0.5 then
		local point = TeslaRoute.getPoint(drive.route, drive.s)
		local across = math.abs(speedX * point.dirY - speedY * point.dirX) / speed
		if across > 0.5 then
			for _, seconds in ipairs({ 0.7, 1.4 }) do
				addObstacle(list, element, move(points, speedX * seconds, speedY * seconds), 0, 0, isDriven, gap)
			end
		end
	end
end

-- Gates of the gate-manager. With people inside, the car doesn't go through them: they could get into places they aren't
-- allowed in. The empty car does.

local function isGate(element)
	return getElementType(element) == "object" and getElementData(element, "gate") and true or false
end

local function isClosedGate(gate)
	local closed = isElement(gate) and getElementData(gate, "gate:closed")
	if type(closed) ~= "table" or not tonumber(closed[1]) then
		return false
	end
	local x, y, z = getElementPosition(gate)
	return getDistanceBetweenPoints3D(x, y, z, closed[1], closed[2], closed[3]) < 0.3
end

local function hasPassengers()
	return next(getVehicleOccupants(drive.vehicle) or {}) ~= nil
end

local function findClosedGate()
	local x, y, z = getElementPosition(drive.vehicle)
	for _, object in ipairs(getElementsWithinRange(x, y, z, 15, "object")) do
		if isGate(object) and getElementDimension(object) == 0 and isClosedGate(object) then
			return object
		end
	end
	return nil
end

-- Barriers, road blocks and other objects placed by scripts. The world itself never blocks a road.
local function findObject(list)
	local route, vehicle = drive.route, drive.vehicle
	local _, _, carZ = getElementPosition(vehicle)
	local here = TeslaRoute.getPoint(route, drive.s)
	local last
	for distance = 0, 30, 5 do
		local s = math.min(drive.s + distance, route.length)
		local point = TeslaRoute.getPoint(route, s)
		local side = getShift(s)
		local x, y, z = point.x + point.dirY * side, point.y - point.dirX * side, carZ + point.z - here.z + 0.2
		if last then
			for _, offset in ipairs({ -0.8, 0.8 }) do
				local isHit, hitX, hitY, _, element, _, _, normalZ = processLineOfSight(last[1] + point.dirY * offset, last[2] - point.dirX * offset, last[3],
					x + point.dirY * offset, y - point.dirX * offset, z, false, false, false, true, false, false, false, false, vehicle)
				if isHit and isElement(element) and math.abs(normalZ or 0) < 0.5 and not passing[element] and not getElementAttachedTo(element) then
					addObstacle(list, element, { { hitX - point.dirY * 2, hitY + point.dirX * 2 }, { hitX + point.dirY * 2, hitY - point.dirX * 2 },
						{ hitX + point.dirX, hitY + point.dirY } }, 0, 0, false, STATIC_GAP)
					return
				end
			end
		end
		last = { x, y, z }
	end
end

local function scan()
	local list, vehicle = {}, drive.vehicle
	local x, y, z = getElementPosition(vehicle)
	for _, other in ipairs(getElementsWithinRange(x, y, z, 80, "vehicle")) do
		if other ~= vehicle and not passing[other] and getElementDimension(other) == 0 and isElementStreamedIn(other) then
			local otherX, otherY, otherZ = getElementPosition(other)
			if math.abs(otherZ - z) < 5 + getDistanceBetweenPoints2D(x, y, otherX, otherY) * 0.15 then
				local speedX, speedY = getElementVelocity(other)
				local isDriven = getVehicleOccupant(other, 0) and true or false
				addMoving(list, other, getCorners(other, otherX, otherY), speedX * 50, speedY * 50, isDriven, isDriven and FOLLOW_GAP or STATIC_GAP)
			end
		end
	end
	for _, kind in ipairs({ "player", "ped" }) do
		for _, ped in ipairs(getElementsWithinRange(x, y, z, 50, kind)) do
			if not isPedInVehicle(ped) and not passing[ped] and getElementDimension(ped) == 0 and isElementStreamedIn(ped) then
				local pedX, pedY, pedZ = getElementPosition(ped)
				if math.abs(pedZ - z) < 4 + getDistanceBetweenPoints2D(x, y, pedX, pedY) * 0.15 then
					local speedX, speedY = getElementVelocity(ped)
					addMoving(list, ped, { { pedX - 0.4, pedY - 0.4 }, { pedX + 0.4, pedY + 0.4 }, { pedX - 0.4, pedY + 0.4 }, { pedX + 0.4, pedY - 0.4 } },
						speedX * 50, speedY * 50, false, PED_GAP)
				end
			end
		end
	end
	findObject(list)
	if drive.gate and isClosedGate(drive.gate) and hasPassengers() then
		-- it got stuck there, so the gate is right in front of it
		local front = drive.s + drive.halfLength + 0.5
		list[#list + 1] = { element = drive.gate, front = front, back = front + 1, low = -5, high = 5, isDriven = false, gap = STATIC_GAP, speed = 0 }
	else
		drive.gate = nil
	end
	drive.obstacles = list
end

-- The highest speed with what is in the way, and what that is
local function getObstacleSpeed()
	local allowed, reason, reasonGap = math.huge, nil, nil
	for _, obstacle in ipairs(drive.obstacles) do
		local side = getShift(obstacle.front)
		if (obstacle.front + obstacle.back) / 2 > drive.s + drive.halfLength * 0.8
			and obstacle.high > side - drive.halfWidth - MARGIN and obstacle.low < side + drive.halfWidth + MARGIN then
			local gap = obstacle.front - drive.s - drive.halfLength - obstacle.gap
			local speed = math.max(0, obstacle.speed)
			local possible = gap > 0 and math.sqrt(speed * speed + 2 * OBSTACLE_BRAKING * gap) or speed * 0.8
			if possible < 0.4 then
				possible = 0
			end
			if possible < allowed then
				allowed, reason, reasonGap = possible, obstacle, gap + obstacle.gap
			end
		end
	end
	return allowed, reason, reasonGap
end

-- Getting past something that doesn't move

local function isFree(side, from, to)
	for _, obstacle in ipairs(drive.obstacles) do
		local isAhead = obstacle.back > from and obstacle.front < to
		local isComing = obstacle.speed < -1 and obstacle.front > from and obstacle.front < to + 45
		if (isAhead or isComing) and obstacle.high > side - drive.halfWidth - MARGIN and obstacle.low < side + drive.halfWidth + MARGIN then
			return false
		end
	end

	-- no walls, trees or fences
	local route = drive.route
	local _, _, carZ = getElementPosition(drive.vehicle)
	local here = TeslaRoute.getPoint(route, drive.s)
	for _, offset in ipairs({ -drive.halfWidth, 0, drive.halfWidth }) do
		local last
		for s = drive.s, math.min(to, route.length), 2.5 do
			local point = TeslaRoute.getPoint(route, s)
			local out = (s > from and side or side * math.max(0, (s - drive.s) / math.max(from - drive.s, 0.1))) + offset
			local current = { point.x + point.dirY * out, point.y - point.dirX * out, carZ + point.z - here.z + 0.3 }
			if last then
				local isHit, _, _, _, _, _, _, normalZ = processLineOfSight(last[1], last[2], last[3], current[1], current[2], current[3],
					true, false, false, true, false, false, false, false, drive.vehicle)
				if isHit and math.abs(normalZ or 0) < 0.5 then
					return false
				end
			end
			last = current
		end
	end
	return true
end

local function goAround(obstacle, gap)
	local room = drive.halfWidth + MARGIN + 0.25
	local from, to = obstacle.front - 1, obstacle.back + drive.halfLength + 2
	for _, side in ipairs({ obstacle.low - room, obstacle.high + room }) do
		if math.abs(side) <= WIDEST_SHIFT and isFree(side, from, to) then
			drive.shift = { side = side, from = drive.s, full = drive.s + math.max(gap, 3), hold = to, to = to + 10 }
			return true
		end
	end
	return false
end

local function isBehindFree()
	for _, obstacle in ipairs(drive.obstacles) do
		if obstacle.back > drive.s - 9 and obstacle.front < drive.s and obstacle.high > -1.5 and obstacle.low < 1.5 then
			return false
		end
	end
	return drive.s > 6
end

local function handleBlocked(now, obstacle, gap, waitingFor)
	local isWaiting = obstacle and drive.speed < 0.3 and math.abs(obstacle.speed) < 0.5
		and not (waitingFor and obstacle.isDriven) -- in line at a red light
	if not isWaiting then
		if not drive.backTo and (drive.speed > 1 or not obstacle) then
			drive.blockedSince = nil
		end
		return
	end
	drive.blockedSince = drive.blockedSince or now
	local time = now - drive.blockedSince
	local isToll = getElementType(obstacle.element) == "object" and getElementModel(obstacle.element) == TOLL_BARRIER
	if isGate(obstacle.element) then
		if hasPassengers() then
			if time > 1500 and now - (drive.gateNews or 0) > 3000 then
				drive.gateNews = now
				triggerServerEvent("tesla:gate", resourceRoot)
			end
			return
		end
		isToll = true
	end
	if isToll and time > TOLL_TIME and now - (drive.passed or 0) > 5000 then
		drive.passed = now
		triggerServerEvent("tesla:pass", resourceRoot, obstacle.element)
		return
	end
	if time > HONK_TIME and now - (drive.honked or 0) > 6000 then
		drive.honked = now
		triggerServerEvent("tesla:honk", resourceRoot)
	end
	if time > AROUND_TIME and not drive.shift and now - (drive.tried or 0) > 1000 then
		drive.tried = now
		if gap < 4.5 and isBehindFree() then
			drive.backTo = drive.s - (6 - gap)
		else
			goAround(obstacle, gap)
		end
	end
	if time > PASS_TIME and now - (drive.passed or 0) > 5000 then
		drive.passed = now
		drive.shift = nil
		triggerServerEvent("tesla:pass", resourceRoot, obstacle.element)
	end
end

-- Driving

local function isUpsideDown()
	local matrix = getElementMatrix(drive.vehicle)
	return matrix and matrix[3][3] < 0.3
end

local function update(milliseconds)
	if not drive.isActive then
		return
	end
	local vehicle = drive.vehicle
	if not isElement(vehicle) or not isElementStreamedIn(vehicle) then
		return -- the server takes over when it hears nothing
	end
	local now = getTickCount()
	local seconds = math.min(milliseconds / 1000, 0.1)
	local route = drive.route

	-- where it really is
	local x, y, z = getElementPosition(vehicle)
	local s, side = TeslaRoute.locate(route, x, y, drive.s - 8, drive.s + 12)
	if not s then
		return
	end
	local isOff = math.abs(side) > 10 or isUpsideDown()
	drive.offSince = isOff and (drive.offSince or now) or nil
	if drive.offSince and now - drive.offSince > 2000 then
		drive.offSince = nil
		placeOnLine(drive.s, 0)
		return
	end
	drive.s = s
	local point = TeslaRoute.getPoint(route, s)
	local speedX, speedY, speedZ = getElementVelocity(vehicle)
	local realSpeed = (speedX * point.dirX + speedY * point.dirY) * 50
	drive.speed = math.min(drive.speed, math.max(0, realSpeed) + 2)

	-- how fast it may go
	if now - (drive.scanned or 0) >= SCAN_TIME then
		drive.scanned = now
		scan()
	end
	local wanted, waitingFor = TeslaRoute.getSpeed(route, s, drive.speed, getTrafficLightState(), drive.stopAt)
	local possible, obstacle, gap = getObstacleSpeed()
	local braking = possible < wanted and EMERGENCY_BRAKING or nil
	wanted = math.min(wanted, possible)
	if drive.shift then
		wanted = math.min(wanted, AROUND_SPEED)
		if s > drive.shift.to then
			drive.shift, drive.blockedSince = nil, nil
		end
	end
	handleBlocked(now, obstacle, gap, waitingFor)

	local speed
	if drive.backTo then
		speed = -1.5
		drive.speed = 0
		drive.checkS, drive.checkTime = s, now
		if s <= drive.backTo or not isBehindFree() then
			drive.backTo, drive.tried = nil, 0
			speed = 0
			if obstacle then
				goAround(obstacle, math.max(gap, 3))
			end
		end
	else
		drive.speed = TeslaRoute.changeSpeed(drive.speed, wanted, seconds, braking)
		speed = drive.speed
	end

	-- stuck on something it can't see: go on behind it
	if drive.speed < 0.8 or math.abs(s - drive.checkS) > 1 then
		drive.checkS, drive.checkTime = s, now
	elseif now - drive.checkTime > 4000 then
		drive.gate = hasPassengers() and findClosedGate() or nil
		if drive.gate then
			drive.checkS, drive.checkTime = s, now
			drive.scanned = 0
			return
		end
		placeOnLine(math.min(s + 5, route.length), 0)
		return
	end

	-- along the line, and back to it if it's next to it
	local wantedSide, bend = getShift(s)
	local sideways = 0
	if math.abs(speed) > 0.2 then
		local limit = math.abs(speed) * 0.35 + 0.3
		sideways = speed * bend + math.max(-limit, math.min(limit, (wantedSide - side) * 2))
	end
	local moveX = point.dirX * speed + point.dirY * sideways
	local moveY = point.dirY * speed - point.dirX * sideways
	setElementVelocity(vehicle, moveX / 50, moveY / 50, speedZ)

	local _, _, heading = getElementRotation(vehicle)
	local turnX, turnY = getElementAngularVelocity(vehicle)
	local turn = 0
	if math.abs(speed) > 0.2 then
		local ahead = TeslaRoute.getPoint(route, math.min(s + math.max(1, speed * 0.15), route.length))
		local aimX, aimY = ahead.dirX, ahead.dirY
		if speed > 0.5 then
			aimX, aimY = aimX + point.dirY * sideways / speed, aimY - point.dirX * sideways / speed
		end
		local limit = math.max(0.3, math.abs(speed) / 3)
		turn = math.max(-limit, math.min(limit, math.rad(getAngle(heading, TeslaRoute.getHeading(aimX, aimY))) * 5))
	end
	setElementAngularVelocity(vehicle, turnX, turnY, turn / 50)

	if now - (drive.reported or 0) >= REPORT_TIME then
		drive.reported = now
		triggerServerEvent("tesla:report", resourceRoot, drive.leg, s, math.abs(speed))
	end
end

local function stopDriving()
	if drive then
		removeEventHandler("onClientPreRender", root, update)
		if isTimer(drive.timer) then
			killTimer(drive.timer)
		end
		drive = nil
	end
end

-- Can this player move the car? Its place has to be loaded, and it can't be inside another car: the server doesn't see
-- what is in the way.
local function checkReady()
	local vehicle = drive.vehicle
	if drive.isActive or not isElement(vehicle) or not isElementStreamedIn(vehicle) then
		return
	end
	local x, y, z = getElementPosition(vehicle)
	if not getGround(x, y, z) then
		return
	end
	if getDistanceBetweenPoints2D(x, y, drive.route.x[1], drive.route.y[1]) > 4 then
		for _, other in ipairs(getElementsWithinRange(x, y, z, 5, "vehicle")) do
			if other ~= vehicle and getElementDimension(other) == 0 then
				return
			end
		end
	end
	triggerServerEvent("tesla:ready", resourceRoot, drive.leg)
end

addEvent("tesla:offer", true)
addEventHandler("tesla:offer", resourceRoot, function(leg, vehicle, knots)
	if drive and drive.leg == leg then
		return
	end
	stopDriving()
	if not isElement(vehicle) then
		return
	end
	drive = { leg = leg, vehicle = vehicle, route = TeslaRoute.build(knots), s = 0, speed = 0, obstacles = {} }
	drive.timer = setTimer(checkReady, 250, 0)
	addEventHandler("onClientPreRender", root, update)
end)

addEvent("tesla:go", true)
addEventHandler("tesla:go", resourceRoot, function(leg, s, speed, stopAt, isFromServer)
	if not drive or drive.leg ~= leg or not isElement(drive.vehicle) then
		return
	end
	drive.isActive = true
	drive.stopAt = stopAt
	drive.s, drive.speed = s, speed
	drive.checkS, drive.checkTime = s, getTickCount()
	local x1, y1, _, x2, y2 = getElementBoundingBox(drive.vehicle)
	drive.halfWidth = x1 and math.max(0.8, math.min(1.5, (x2 - x1) / 2)) or 1.1
	drive.halfLength = y1 and math.max(1.5, math.min(4, (y2 - y1) / 2)) or 2.4
	if isFromServer then
		placeOnLine(s, speed)
	end
end)

addEvent("tesla:stop", true)
addEventHandler("tesla:stop", resourceRoot, function(leg, stopAt)
	if drive and drive.leg == leg then
		drive.stopAt = stopAt
	end
end)

addEvent("tesla:release", true)
addEventHandler("tesla:release", resourceRoot, function(leg)
	if drive and drive.leg == leg then
		stopDriving()
	end
end)

-- For everybody nearby

addEvent("tesla:horn", true)
addEventHandler("tesla:horn", resourceRoot, function(vehicle)
	if isElement(vehicle) then
		local x, y, z = getElementPosition(vehicle)
		local sound = playSound3D("tesla/horn.wav", x, y, z)
		if sound then
			setSoundMaxDistance(sound, 70)
			attachElements(sound, vehicle)
		end
	end
end)

addEvent("tesla:passing", true)
addEventHandler("tesla:passing", resourceRoot, function(vehicle, obstacle)
	if isElement(vehicle) and isElement(obstacle) and not passing[obstacle] then
		passing[obstacle] = true
		setElementCollidableWith(vehicle, obstacle, false)
		setTimer(function()
			passing[obstacle] = nil
			if isElement(vehicle) and isElement(obstacle) then
				setElementCollidableWith(vehicle, obstacle, true)
			end
		end, 12000, 1)
	end
end)
