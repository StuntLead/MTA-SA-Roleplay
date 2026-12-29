--[[
	The welcome for a member on a VIP stand: the stairs drive to the aircraft, the red carpet rolls out to the terminal and
	searchlights shine. The server says when it starts and ends.
]]

AirportArrival = {}

local STAIRS_TIME, STAIRS_BACK = 7000, 9000
local STAIRS_WAY = 7 -- the last metres go straight to the door
local CARPET_SPEED, CARPET_BACK = 4, 9 -- metres in a second
local CARPET_END = { -31, -79.2 }
local ROLL_SIZE = 1.5
local REST = { { -55, -77.2, 90 }, { -6, -77.2, 270 } } -- where the stairs stand: u, v, rotation
-- By model: how far left and in front of the middle the door is, and how much lower than the stairs
local DOORS = { [519] = { -1.25, 4.5, -0.5 } }
local SIDE = 2.4 -- where the carpet begins at aircraft without stairs
local LIGHTS = { { -52, -80, 33 }, { -10, -80, 33 } } -- on the roof
local LIGHT_WIDTH = 7

local shows = {} -- by stand

local function ease(value)
	value = math.max(0, math.min(value, 1))
	return value * value * (3 - 2 * value)
end

local function mix(from, to, share)
	return from + (to - from) * share
end

local function mixAngle(from, to, share)
	return from + ((to - from + 180) % 360 - 180) * share
end

-- Where the stairs and the carpet have to go for an aircraft, in the system of the airport
local function getTargets(vehicle)
	local u, v = VipAirport.getPlace(vehicle)
	local _, _, rotation = getElementRotation(vehicle)
	rotation = rotation - VipAirport.ANGLE
	local cos, sin = math.cos(math.rad(rotation)), math.sin(math.rad(rotation))
	local function getPoint(right, front)
		return { u + right * cos - front * sin, v + right * sin + front * cos }
	end
	local door = DOORS[getElementModel(vehicle)]
	if not door then
		return nil, getPoint(-SIDE, 0.5)
	end
	local stairs = getPoint(door[1] - 2.5, door[2])
	local before = getPoint(door[1] - 2.5 - STAIRS_WAY, door[2])
	stairs[3], before[3], stairs[4] = rotation - 90, rotation - 90, door[3]
	return { before, stairs }, getPoint(door[1] - 2.5 - 2.7, door[2])
end

local function placeStairs(show, u, v, z, rotation)
	local x, y = VipAirport.toWorld(u, v)
	setElementPosition(show.stairs, x, y, z, false)
	setElementRotation(show.stairs, 0, 0, rotation + VipAirport.ANGLE)
end

local function moveStairs(show, passed)
	local way, rest = show.way, show.rest
	local first, last = way[1], way[2]
	local share = passed * 1.4
	if share < 1 then
		local part = ease(share)
		placeStairs(show, mix(rest[1], first[1], part), mix(rest[2], first[2], part), VipAirport.GROUND, mixAngle(rest[3], first[3], part))
	else
		local part = ease((share - 1) / 0.4)
		placeStairs(show, mix(first[1], last[1], part), mix(first[2], last[2], part), VipAirport.GROUND + last[4] * part, last[3])
	end
end

local function clearCarpet(show)
	for _, piece in ipairs(show.pieces) do
		destroyElement(piece)
	end
	show.pieces = {}
	if show.roll then
		destroyElement(show.roll)
		show.roll = nil
	end
end

-- length: how many metres of it lie on the ground
local function setCarpet(show, length)
	local from, model = show.from, AirportLand.models.va_carpet
	local count = math.ceil(length)
	while #show.pieces < count do
		local index = #show.pieces
		local along = math.min(index, math.max(show.length - 1, 0))
		local piece = AirportLand.place(model, from[1] + show.dirU * along, from[2] + show.dirV * along, VipAirport.GROUND + 0.004 * (index % 2), show.angle)
		if not piece then
			break
		end
		setElementCollisionsEnabled(piece, false)
		table.insert(show.pieces, piece)
	end
	while #show.pieces > count do
		destroyElement(table.remove(show.pieces))
	end
	local isRolling = length > 0 and length < show.length
	if isRolling and not show.roll then
		show.roll = AirportLand.place(AirportLand.models.va_roll, from[1], from[2], VipAirport.GROUND, show.angle)
		if show.roll then
			setElementCollisionsEnabled(show.roll, false)
		end
	elseif not isRolling and show.roll then
		destroyElement(show.roll)
		show.roll = nil
	end
	if show.roll then
		local x, y = VipAirport.toWorld(from[1] + show.dirU * count, from[2] + show.dirV * count)
		setElementPosition(show.roll, x, y, VipAirport.GROUND, false)
		setObjectScale(show.roll, mix(ROLL_SIZE, 0.4, length / show.length))
	end
end

local function clearLights(show)
	for _, light in ipairs(show.lights) do
		destroyElement(light)
	end
	show.lights = {}
end

local function start(show, arrival)
	clearCarpet(show)
	local way, from = getTargets(arrival.vehicle)
	local differenceU, differenceV = CARPET_END[1] - from[1], CARPET_END[2] - from[2]
	show.id, show.vehicle, show.way, show.from = arrival.id, arrival.vehicle, way, from
	show.length = math.max(1, math.sqrt(differenceU ^ 2 + differenceV ^ 2))
	show.dirU, show.dirV = differenceU / show.length, differenceV / show.length
	show.angle = math.deg(math.atan2(show.dirV, show.dirU)) - 90
	show.startTick, show.endTick = getTickCount(), nil
	setElementCollisionsEnabled(show.stairs, false)
	if way then
		VipAirport.playSound("gate", show.rest[1], show.rest[2], VipAirport.GROUND + 1, 45, 0.5)
	end
end

local function stop(show)
	show.endTick, show.id = getTickCount(), nil
	setElementCollisionsEnabled(show.stairs, false)
	clearLights(show)
end

local function update()
	local arrivals = VipAirport.getArrivals()
	for index, show in ipairs(shows) do
		local arrival = VipAirport.isNearby() and arrivals[index] or nil
		if arrival and isElement(arrival.vehicle) and show.id ~= arrival.id then
			start(show, arrival)
		elseif not arrival and show.id then
			stop(show)
		end
	end
end

local function animateLights(show, tick)
	if VipAirport.getNight() < 0.3 or not isElement(show.vehicle) then
		return clearLights(show)
	end
	local x, y, z = getElementPosition(show.vehicle)
	for index, light in ipairs(LIGHTS) do
		local angle = tick / 1500 + index * math.pi
		local toX, toY, toZ = x + math.cos(angle) * 4, y + math.sin(angle * 1.3) * 4, z - 1
		if not show.lights[index] then
			local fromX, fromY = VipAirport.toWorld(light[1], light[2])
			show.lights[index] = createSearchLight(fromX, fromY, light[3], toX, toY, toZ, 0.3, LIGHT_WIDTH, true)
		else
			setSearchLightEndPosition(show.lights[index], toX, toY, toZ)
		end
	end
end

local function animate(show, tick)
	if show.id then
		local passed = tick - show.startTick
		local carpetStart = 0
		if show.way then
			local isThere = passed >= STAIRS_TIME
			if not show.areStairsThere then
				moveStairs(show, math.min(passed / STAIRS_TIME, 1))
			end
			if isThere and not show.areStairsThere then
				show.areStairsThere = true
				setElementCollisionsEnabled(show.stairs, true)
			end
			carpetStart = STAIRS_TIME
		end
		show.carpet = math.max(0, math.min((passed - carpetStart) / 1000 * CARPET_SPEED, show.length))
		setCarpet(show, show.carpet)
		animateLights(show, tick)
	elseif show.endTick then
		local passed = tick - show.endTick
		local left = math.max(0, (show.carpet or 0) - passed / 1000 * CARPET_BACK)
		setCarpet(show, left)
		if show.way then
			moveStairs(show, math.max(0, 1 - passed / STAIRS_BACK))
		end
		if left == 0 and passed >= STAIRS_BACK then
			clearCarpet(show)
			placeStairs(show, show.rest[1], show.rest[2], VipAirport.GROUND, show.rest[3])
			setElementCollisionsEnabled(show.stairs, true)
			show.endTick, show.way, show.carpet = nil, nil, 0
		end
	end
	if not show.id then
		show.areStairsThere = false
	end
end

function AirportArrival.start()
	if not AirportLand.models.va_stairs or not AirportLand.models.va_carpet or not AirportLand.models.va_roll then
		return
	end
	for index, rest in ipairs(REST) do
		local stairs = AirportLand.place(AirportLand.models.va_stairs, rest[1], rest[2], VipAirport.GROUND, rest[3])
		if stairs then
			shows[index] = { stairs = stairs, rest = rest, pieces = {}, lights = {} }
		end
	end
	update()
	addEventHandler("onClientPreRender", root, function()
		if VipAirport.isNearby() then
			local tick = getTickCount()
			for _, show in ipairs(shows) do
				animate(show, tick)
			end
		end
	end)
end

VipAirport.onChange(function(key)
	if shows[1] and (key == "airport:arrivals" or key == "near") then
		update()
	end
end)
