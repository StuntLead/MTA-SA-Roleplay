--[[
	What happens outside of the command truck: barriers, cones and tape from its drawer, shots at the dish and the mast, and
	repairing them at the ladder.
]]

local REAR_REACH = 3
local SHOT_WAIT, SHOT_DISTANCE = 40, 160
local REPAIR_TIME = 10000
local TAKE_REACH = 3

-- What a bullet does to the 100 health points of the dish or the mast
local DAMAGE = {
	[22] = 14, [23] = 14, [24] = 30, [25] = 25, [26] = 25, [27] = 25, [28] = 9, [29] = 11, [30] = 17, [31] = 17,
	[32] = 9, [33] = 40, [34] = 55, [38] = 30,
}
local NAMES = { dish = "satellite dish", mast = "mast" }

local lastShot = {} -- [player] = ticks
local repairing = {} -- [player] = timer
local barriers = {} -- [object] = truck

---- Shots

Truck.on("hit", function(player, truck, part)
	local damage, now = DAMAGE[getPedWeapon(player)], getTickCount()
	if not NAMES[part] or not damage or truck.state.broken[part] or part == "mast" and not truck.state.up or now - (lastShot[player] or -SHOT_WAIT) < SHOT_WAIT then
		return
	elseif getPedWeapon(player) == 24 and getElementData(player, "deaglemode") ~= 1 then
		return -- the taser or the radar gun
	end
	lastShot[player] = now
	truck.health[part] = truck.health[part] - damage
	if truck.health[part] > 0 then
		return
	end
	truck.state.broken[part] = true
	Truck.sync(truck)
	Truck.log(player, "SHOT THE " .. NAMES[part]:upper() .. " OF " .. truck.id)
	if part == "mast" then
		Truck.stopJammer(truck, "The jammer is off, because the mast is broken.")
	else
		Truck.stopTracker(truck, "The satellite dish is broken.")
		if isElement(truck.seats[1]) then
			stopPoliceCamera(truck.seats[1])
		end
	end
	for _, person in ipairs(Truck.getAudience(truck)) do
		Truck.tell(person, "Somebody shot the " .. NAMES[part] .. "! An officer can repair it at the ladder behind the trailer.", true)
	end
	Truck.sendCameras(truck)
end, SHOT_DISTANCE)

local function isAtRear(player, truck)
	local x, y, z = Truck.toWorld(truck.trailer, unpack(Truck.REAR))
	return getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < REAR_REACH and not getPedOccupiedVehicle(player)
end

local function stopRepair(player)
	if repairing[player] then
		if isTimer(repairing[player]) then
			killTimer(repairing[player])
		end
		repairing[player] = nil
		if isElement(player) then
			setPedAnimation(player)
			setElementFrozen(player, false)
		end
	end
end

Truck.on("repair", function(player, truck)
	if not Truck.isOfficer(player) or repairing[player] or not next(truck.state.broken) or not isAtRear(player, truck) then
		return
	end
	setElementFrozen(player, true)
	setPedAnimation(player, "BOMBER", "BOM_Plant_Loop", -1, true, false, false)
	exports.global:sendLocalMeAction(player, "repairs the antennas of the command truck.")
	repairing[player] = setTimer(function()
		stopRepair(player)
		if isElement(player) and not isPedDead(player) then
			truck.state.broken, truck.health = {}, { dish = 100, mast = 100 }
			Truck.sync(truck)
			Truck.sendCameras(truck)
			Truck.tell(player, "Everything works again.")
		end
	end, REPAIR_TIME, 1)
end, 14)

---- Barriers, cones and tape

local function countBarriers(truck)
	local count = 0
	for _, owner in pairs(barriers) do
		count = count + (owner == truck and 1 or 0)
	end
	return count
end

function Truck.removeBarriers(truck)
	for object, owner in pairs(barriers) do
		if owner == truck then
			barriers[object] = nil
			if isElement(object) then
				destroyElement(object)
			end
		end
	end
end

Truck.on("barrier", function(player, truck, number, x, y, z, rotation)
	local kind = Truck.BARRIERS[number]
	if not Truck.isOfficer(player) or not kind or not Truck.isReady(truck) then
		return
	end
	for _, value in ipairs({ x or "", y or "", z or "", rotation or "" }) do
		if type(value) ~= "number" or not (math.abs(value) < 10000) then
			return
		end
	end
	local playerX, playerY, playerZ = getElementPosition(player)
	if getElementDimension(player) ~= 0 or getDistanceBetweenPoints3D(x, y, z, playerX, playerY, playerZ) > 7 then
		return
	elseif countBarriers(truck) >= Truck.MAX_BARRIERS then
		return Truck.tell(player, "The drawer is empty. Take some barriers back first.", true)
	end
	local object = createObject(kind.model, x, y, z, 0, 0, rotation % 360)
	setElementFrozen(object, true)
	setObjectBreakable(object, false)
	setElementData(object, "command:barrier", kind.id)
	barriers[object] = truck
end, Truck.BARRIER_RANGE)

Truck.on("takeBarrier", function(player, _, object)
	if not Truck.isOfficer(player) or not isElement(object) or not barriers[object] then
		return
	end
	local x, y, z = getElementPosition(object)
	if getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < TAKE_REACH + 1.5 then
		barriers[object] = nil
		destroyElement(object)
	end
end, Truck.BARRIER_RANGE + 20)

addEventHandler("onPlayerWasted", root, function()
	stopRepair(source)
end)

addEventHandler("onPlayerQuit", root, function()
	stopRepair(source)
	lastShot[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(repairing) do
		if isElement(player) then
			setPedAnimation(player)
			setElementFrozen(player, false)
		end
	end
end)
