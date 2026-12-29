--[[
	The valet at the entrance: he parks the car of a guest and brings it back.

	The car hangs on an invisible object that moves along the way, so everybody sees it drive with the valet at the wheel.
]]

local SPEED, SLOW_SPEED = 9, 3.5 -- metres in a second
local TURN = 5 -- how early a corner starts
local CARRIER = 1337 -- any small object
local FREE_DISTANCE = 2.4 -- to the next vehicle on a parking place
local LEAVE_TIME = 60 * 60000 -- after that the valet forgets a car
local AISLE = -92.5
local WAY_IN = { { -56, -121 }, { -119, -121 }, { -124.5, -116.5 }, { -128, -108 }, { -128, AISLE } }
local WAY_OUT = { { -132.2, AISLE }, { -132.2, -108 }, { -137.2, -117.5 }, { -132, -124.6 }, { -122, -125 }, { -58, -125 }, { -50, -118 }, { -40, -117.2 } }
local LAYBY = { -33, -117.2 }

local drive -- { vehicle, carrier, timer } while he drives. One car after the other
local parked = {} -- [vehicle] = { owner = character ID, tick }

---- Driving

local function getHeading(from, to)
	return math.deg(math.atan2(to[2] - from[2], to[1] - from[1])) - 90
end

-- Cuts the corners: returns a list of { u, v, heading at the end, speed }
local function makeWay(points)
	local way = {}
	for index = 2, #points do
		local from, to, after = points[index - 1], points[index], points[index + 1]
		local heading = getHeading(from, to)
		local length = getDistanceBetweenPoints2D(from[1], from[2], to[1], to[2])
		local cut = after and math.min(TURN, length / 2 - 0.1, getDistanceBetweenPoints2D(to[1], to[2], after[1], after[2]) / 2 - 0.1) or 0
		local share = (length - cut) / length
		table.insert(way, { from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share, heading, SPEED })
		if after then
			local nextLength = getDistanceBetweenPoints2D(to[1], to[2], after[1], after[2])
			local nextShare = cut / nextLength
			table.insert(way, { to[1] + (after[1] - to[1]) * nextShare, to[2] + (after[2] - to[2]) * nextShare, getHeading(to, after), SPEED * 0.6 })
		end
	end
	return way
end

local function stopDrive()
	if not drive then
		return
	end
	if isTimer(drive.timer) then
		killTimer(drive.timer)
	end
	local ped = VipAirport.people.valet
	removePedFromVehicle(ped)
	local x, y = VipAirport.toWorld(VipAirport.PEOPLE.valet[3], VipAirport.PEOPLE.valet[4])
	setElementPosition(ped, x, y, VipAirport.PEOPLE.valet[5])
	setElementRotation(ped, 0, 0, (VipAirport.PEOPLE.valet[6] + VipAirport.ANGLE) % 360)
	setElementFrozen(ped, true)
	if isElement(drive.vehicle) then
		local carX, carY, carZ = getElementPosition(drive.vehicle)
		local _, _, rotation = getElementRotation(drive.vehicle)
		detachElements(drive.vehicle)
		setElementPosition(drive.vehicle, carX, carY, carZ)
		setElementRotation(drive.vehicle, 0, 0, rotation)
		setElementFrozen(drive.vehicle, true)
		exports.anticheat:setEld(drive.vehicle, "handbrake", 1)
		setVehicleEngineState(drive.vehicle, false)
	end
	if isElement(drive.carrier) then
		destroyElement(drive.carrier)
	end
	drive = nil
end

local function step(index)
	local point = drive.way[index]
	if not isElement(drive.vehicle) or not isElement(drive.carrier) or not point then
		local finish, vehicle = drive.finish, drive.vehicle
		stopDrive()
		if point == nil and isElement(vehicle) then
			finish(vehicle)
		end
		return
	end
	local x, y, z = getElementPosition(drive.carrier)
	local targetX, targetY = VipAirport.toWorld(point[1], point[2])
	local time = math.max(100, getDistanceBetweenPoints2D(x, y, targetX, targetY) / point[4] * 1000)
	local turn = (point[3] - drive.heading + 180) % 360 - 180
	drive.heading = point[3]
	moveObject(drive.carrier, time, targetX, targetY, z, 0, 0, turn)
	drive.timer = setTimer(step, time, 1, index + 1)
end

-- way: as makeWay() returns it. finish(vehicle) is called at the end
local function startDrive(vehicle, way, finish)
	local x, y, z = getElementPosition(vehicle)
	local _, _, rotation = getElementRotation(vehicle)
	local carrier = createObject(CARRIER, x, y, z, 0, 0, rotation)
	setElementAlpha(carrier, 0)
	setElementCollisionsEnabled(carrier, false)
	setElementFrozen(vehicle, false)
	attachElements(vehicle, carrier)
	local ped = VipAirport.people.valet
	setElementFrozen(ped, false)
	warpPedIntoVehicle(ped, vehicle)
	drive = { vehicle = vehicle, carrier = carrier, way = way, finish = finish, heading = rotation - VipAirport.ANGLE }
	step(1)
end

---- Parking places

local function isSlotFree(slot)
	for _, vehicle in ipairs(VipAirport.getVehiclesAt(slot[1], slot[2], 8)) do
		local u, v = VipAirport.getPlace(vehicle)
		if getDistanceBetweenPoints2D(u, v, slot[1], slot[2]) < FREE_DISTANCE then
			return false
		end
	end
	return true
end

local function findSlot()
	for index = #VipAirport.PARKING, 1, -1 do -- the ones close to the entrance are for people who park themselves
		if isSlotFree(VipAirport.PARKING[index]) then
			return VipAirport.PARKING[index]
		end
	end
end

local function hasKey(player, vehicle)
	local id = tonumber(getElementData(vehicle, "dbid")) or 0
	return id > 0 and (exports.global:hasItem(player, 3, id) or getElementData(vehicle, "owner") == VipAirport.getCharacter(player) and exports.global:hasItem(vehicle, 3, id))
end

local function isCar(vehicle)
	local kind = getVehicleType(vehicle)
	return (kind == "Automobile" or kind == "Bike" or kind == "Quad") and not next(getVehicleOccupants(vehicle) or {}) and not getVehicleTowedByVehicle(vehicle)
		and not getElementAttachedTo(vehicle) and (tonumber(getElementData(vehicle, "Impounded")) or 0) == 0
end

-- The car of the player that stands in front of the entrance, or nothing
local function findCar(player)
	for _, vehicle in ipairs(VipAirport.getVehiclesAt(LAYBY[1], LAYBY[2], 20)) do
		local u, v = VipAirport.getPlace(vehicle)
		if VipAirport.isInBox(VipAirport.LAYBY, u, v) and isCar(vehicle) and hasKey(player, vehicle) then
			return vehicle
		end
	end
end

local function getParkedCar(player)
	local character = VipAirport.getCharacter(player)
	for vehicle, entry in pairs(parked) do
		if not isElement(vehicle) or getTickCount() - entry.tick > LEAVE_TIME then
			parked[vehicle] = nil
		elseif entry.owner == character then
			local u, v = VipAirport.getPlace(vehicle)
			if getDistanceBetweenPoints2D(u, v, entry.slot[1], entry.slot[2]) < FREE_DISTANCE and isCar(vehicle) then
				return vehicle, entry
			end
			parked[vehicle] = nil -- somebody has driven it away
		end
	end
end

local function park(player, vehicle)
	local slot = findSlot()
	if not slot then
		return VipAirport.say("valet", "I'm sorry, all parking places are taken.")
	elseif not VipAirport.isMember(player) then
		local isPaid, reason = VipAirport.payEither(player, VipAirport.VALET_PRICE, "Valet parking")
		if not isPaid then
			return VipAirport.tell(player, reason, true)
		end
	end
	VipAirport.say("valet", "With pleasure. I take good care of it.")
	local owner = VipAirport.getCharacter(player)
	local isNorth = slot[3] == 180
	local start = { VipAirport.getPlace(vehicle) }
	-- past the place, then backwards into it
	local pastU = slot[1] > WAY_IN[#WAY_IN][1] and math.min(slot[1] + 5, -94.5) or math.max(slot[1] - 5, -143.5)
	local points = { start, unpack(WAY_IN) }
	table.insert(points, { pastU, AISLE })
	local way = makeWay(points)
	table.insert(way, { slot[1] + (pastU - slot[1]) * 0.2, slot[2] + (isNorth and -2.6 or 2.6), slot[3], SLOW_SPEED })
	table.insert(way, { slot[1], slot[2], slot[3], SLOW_SPEED })
	startDrive(vehicle, way, function()
		parked[vehicle] = { owner = owner, slot = slot, tick = getTickCount() }
		setVehicleLocked(vehicle, true)
		if isElement(player) then
			VipAirport.tell(player, "Danny has parked your car. Ask Danny again when you need it.")
		end
	end)
end

local function bring(player, vehicle, entry)
	for _, other in ipairs(VipAirport.getVehiclesAt(LAYBY[1], LAYBY[2], 6)) do
		if other ~= vehicle then
			return VipAirport.say("valet", "There is a car in front of the entrance. I can bring yours when it's gone.")
		end
	end
	VipAirport.say("valet", "One moment, I bring your car.")
	parked[vehicle] = nil
	local slot = entry.slot
	local isNorth = slot[3] == 180
	local points = { { slot[1], slot[2] }, { slot[1], AISLE + (isNorth and 1 or -1) }, unpack(WAY_OUT) }
	table.insert(points, LAYBY)
	startDrive(vehicle, makeWay(points), function()
		setVehicleLocked(vehicle, false)
		if isElement(player) then
			VipAirport.tell(player, "Your car is in front of the entrance. G is the handbrake.")
		end
	end)
end

VipAirport.on("valet", function(player)
	if not VipAirport.isNearPerson(player, "valet") then
		if VipAirport.isNear(player, { VipAirport.getPerson("valet") }, 12) then
			VipAirport.tell(player, "Danny is on the way with another car, please wait a moment.")
		end
		return
	elseif drive then
		return VipAirport.tell(player, "Danny is on the way with another car, please wait a moment.")
	end
	local car, entry = getParkedCar(player)
	local new = findCar(player)
	if new then
		park(player, new)
	elseif car then
		bring(player, car, entry)
	else
		VipAirport.say("valet", "Good day! Leave your car right here in front of the entrance, take the key with you, and I park it for you.")
	end
end)

addEventHandler("onResourceStop", resourceRoot, stopDrive)
addEventHandler("onElementDestroy", root, function()
	if drive and source == drive.vehicle then
		drive.vehicle = nil
		stopDrive()
	end
end)
