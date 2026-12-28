--[[
	The VIP garage of Premium Cars, and the test drive.

	The garage is one room in many dimensions, one for each character, so everybody only sees their own cars. The lift in
	the showroom goes there. Somebody who drives to the roller door comes out on the street behind the mall.
	A car keeps its place until it's parked somewhere else, because it comes back there when it's respawned.
]]

local GARAGE = Mall.GARAGE
local FADE = 800 -- milliseconds
local LIFT_DISTANCE = 4
local PLACE_SIZE, EXIT_SIZE = 2.5, 5.5 -- metres around the middle that have to be free
local RESERVE_TIME = 15000 -- a new car needs a moment until it's there
local THANKS = { "How did it feel?", "I can see that you liked it!", "She drives like a dream, doesn't she?" }

local say, log = Mall.say, Mall.log
local reserved = {} -- by dimension * 10 + place: until when
local moving = {} -- players for whom the screen is dark now
local drives = {} -- by player: { vehicle, timer, x, y, z, rotation }
local lastTestDrive = 0

---- Moving somebody

-- Fades out, does it, and fades in again
local function moveInTheDark(player, action)
	moving[player] = true
	fadeCamera(player, false, FADE / 1000)
	setTimer(function()
		moving[player] = nil
		if isElement(player) then
			action()
			setTimer(function()
				if isElement(player) then
					fadeCamera(player, true, FADE / 1000)
				end
			end, 500, 1) -- the place has to load first
		end
	end, FADE + 100, 1)
end

local function place(player, x, y, z, rotation, interior, dimension)
	removePedFromVehicle(player)
	setElementInterior(player, interior)
	setElementDimension(player, dimension)
	setElementPosition(player, x, y, z)
	setElementRotation(player, 0, 0, rotation, "default", true)
	setCameraTarget(player)
end

---- The garage

local function getCarsInGarage(player)
	local dimension, character, count = Mall.getGarageDimension(player), getElementData(player, "dbid"), 0
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		if getElementDimension(vehicle) == dimension and Mall.isInGarage(vehicle) and getElementData(vehicle, "owner") == character then
			count = count + 1
		end
	end
	return count
end

-- Returns a place for a new car and keeps it free, or nothing.
function Mall.findGaragePlace(player)
	local dimension, now = Mall.getGarageDimension(player), getTickCount()
	for number, entry in ipairs(GARAGE.places) do
		local x, y = Mall.getGaragePosition(entry[1], entry[2])
		local isFree = (reserved[dimension * 10 + number] or 0) < now
		for _, vehicle in ipairs(getElementsByType("vehicle")) do
			local vehicleX, vehicleY = getElementPosition(vehicle)
			local isHere = getElementDimension(vehicle) == dimension and getDistanceBetweenPoints2D(x, y, vehicleX, vehicleY) < PLACE_SIZE
			local home = getElementData(vehicle, "dimension") == dimension and getElementData(vehicle, "respawnposition")
			if isHere or home and getDistanceBetweenPoints2D(x, y, home[1], home[2]) < PLACE_SIZE then
				isFree = false
			end
		end
		if isFree then
			return number
		end
	end
end

function Mall.reserveGaragePlace(player, number)
	reserved[Mall.getGarageDimension(player) * 10 + number] = getTickCount() + RESERVE_TIME
end

function Mall.enterGarage(player)
	moveInTheDark(player, function()
		local x, y, z = Mall.getGaragePosition(unpack(GARAGE.lift))
		place(player, x, y, z, GARAGE.lift[4], GARAGE.interior, Mall.getGarageDimension(player))
	end)
end

local function isNear(player, x, y, z)
	return getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < LIFT_DISTANCE
end

Mall.addCarEvent("mall:lift", function(player)
	if moving[player] or isPedInVehicle(player) or isPedDead(player) then
		return
	elseif Mall.isInGarage(player) then
		if isNear(player, Mall.getGaragePosition(unpack(GARAGE.lift))) then
			moveInTheDark(player, function()
				local x, y, z, rotation = unpack(Mall.SHOWROOM.lift)
				place(player, x, y, z, rotation, 0, 0)
			end)
		end
	elseif getElementDimension(player) == 0 and getElementInterior(player) == 0 and isNear(player, unpack(Mall.SHOWROOM.lift)) then
		if getCarsInGarage(player) == 0 then
			return say(player, false, "The VIP garage is for customers. There is no car of yours in it.")
		end
		Mall.enterGarage(player)
	end
end)

---- The street

local function findExit()
	for _, exit in ipairs(GARAGE.exits) do
		local isFree = true
		for _, kind in ipairs({ "vehicle", "player" }) do
			for _, element in ipairs(getElementsByType(kind)) do
				local x, y, z = getElementPosition(element)
				if getElementDimension(element) == 0 and getElementInterior(element) == 0 and getDistanceBetweenPoints3D(exit[1], exit[2], GARAGE.exitHeight, x, y, z) < EXIT_SIZE then
					isFree = false
				end
			end
		end
		if isFree then
			return exit[1], exit[2], GARAGE.exitHeight
		end
	end
end

Mall.addCarEvent("mall:garage:leave", function(player)
	local vehicle = getPedOccupiedVehicle(player)
	if moving[player] or not vehicle or getVehicleController(vehicle) ~= player or not Mall.isInGarage(vehicle) then
		return
	elseif not findExit() then
		return say(player, false, "The street behind the garage is blocked. Wait a moment.")
	end
	moveInTheDark(player, function()
		local x, y, z = findExit()
		if not x or getPedOccupiedVehicle(player) ~= vehicle then
			return
		end
		local occupants = getVehicleOccupants(vehicle) or {}
		setElementVelocity(vehicle, 0, 0, 0)
		setElementInterior(vehicle, 0)
		setElementDimension(vehicle, 0)
		setElementPosition(vehicle, x, y, z)
		setElementRotation(vehicle, 0, 0, GARAGE.exitRotation)
		for _, occupant in pairs(occupants) do
			setElementInterior(occupant, 0)
			setElementDimension(occupant, 0)
		end
		-- The tint of the windows is only drawn after this
		triggerClientEvent("tintWindows", player)
	end)
end)

---- The test drive

-- isBack: the player gets back to the showroom
local function endTestDrive(player, isBack)
	local drive = drives[player]
	if not drive then
		return
	end
	drives[player] = nil
	if isTimer(drive.timer) then
		killTimer(drive.timer)
	end
	local function finish()
		if isBack then
			exports.anticheat:changeProtectedElementDataEx(player, "realinvehicle", 0, false)
			place(player, drive.x, drive.y, drive.z, drive.rotation, 0, 0)
		end
		if isElement(drive.vehicle) then
			destroyElement(drive.vehicle)
		end
	end
	if isElement(player) then
		triggerClientEvent(player, "mall:car:testDrive", resourceRoot, false)
	end
	if isBack then
		moveInTheDark(player, function()
			finish()
			Mall.sayAsSeller(THANKS[math.random(#THANKS)])
		end)
	else
		finish()
	end
end

Mall.addCarEvent("mall:car:startTestDrive", function(player, id, sent)
	local car, problem = Mall.getCarFor(player, id)
	local design
	if car then
		design, problem = Mall.readDesign(car, sent)
	end
	local x, y, z = findExit()
	if drives[player] or moving[player] then
		return
	elseif not design then
		return say(player, false, problem or "This design isn't possible.")
	elseif not x then
		return say(player, false, "The street behind the mall is blocked. Wait a moment.")
	elseif not exports.global:takeMoney(player, Mall.TEST_DRIVE_PRICE) then
		return say(player, false, "A test drive costs " .. Mall.formatMoney(Mall.TEST_DRIVE_PRICE) .. " in cash.")
	end
	lastTestDrive = lastTestDrive + 1
	local drive = {}
	drive.x, drive.y, drive.z = getElementPosition(player)
	_, _, drive.rotation = getElementRotation(player)
	drives[player] = drive
	log(player, "TEST DRIVE OF CAR " .. id)
	moveInTheDark(player, function()
		x, y, z = findExit()
		local vehicle = x and drives[player] == drive and exports.vehicle_manager:createTestDriveVehicle(id, player, x, y, z, GARAGE.exitRotation, ("TEST %d"):format(lastTestDrive % 1000))
		if not vehicle then
			drives[player] = nil
			exports.global:giveMoney(player, Mall.TEST_DRIVE_PRICE)
			return say(player, false, "The test drive isn't possible at the moment. You have your money back.")
		end
		drive.vehicle = vehicle
		Mall.applyDesign(vehicle, design)
		if design.hasTint then
			exports.anticheat:setEld(vehicle, "tinted", true, "all")
		end
		exports.vehicle_manager:installVehicleTuning(vehicle, design.tuning)
		setElementInterior(player, 0)
		setElementDimension(player, 0)
		warpPedIntoVehicle(player, vehicle, 0)
		exports.anticheat:setEld(player, "realinvehicle", 1, "one")
		triggerClientEvent("tintWindows", player)
		drive.timer = setTimer(endTestDrive, Mall.TEST_DRIVE_TIME * 1000, 1, player, true)
		triggerClientEvent(player, "mall:car:testDrive", resourceRoot, Mall.TEST_DRIVE_TIME)
	end)
end)

Mall.addCarEvent("mall:car:endTestDrive", function(player)
	if drives[player] and drives[player].vehicle and not moving[player] then
		endTestDrive(player, true)
	end
end)

addEventHandler("onPlayerWasted", root, function()
	endTestDrive(source, false)
end)

addEventHandler("onPlayerQuit", root, function()
	endTestDrive(source, false)
	moving[source] = nil
end)

-- Somebody changes the character or the car is gone, for example because an admin removed it.
setTimer(function()
	for player, drive in pairs(drives) do
		if drive.vehicle and (not isElement(drive.vehicle) or getPedOccupiedVehicle(player) ~= drive.vehicle) and not moving[player] then
			endTestDrive(player, getElementData(player, "loggedin") == 1 and not isPedDead(player))
		end
	end
end, 2000, 0)

addEventHandler("onResourceStop", resourceRoot, function()
	for player, drive in pairs(drives) do
		if isElement(drive.vehicle) then
			removePedFromVehicle(player)
			setElementPosition(player, drive.x, drive.y, drive.z)
			destroyElement(drive.vehicle)
		end
	end
	for player in pairs(moving) do
		fadeCamera(player, true, 0)
	end
end)
