--[[
	Folds the riot barricade in and out, from the right-click menu of the S.W.A.T. (vehicle/c_vehicle_rightclick.lua).
]]

local KMH = 180 -- velocity to km/h
local MAX_DISTANCE = 12

local busyUntil = {} -- [vehicle] = when it has finished moving

local function setBarricade(vehicle, isUp)
	exports.anticheat:changeProtectedElementDataEx(vehicle, Barricade.DATA, isUp, true)
end

-- The same players who can lock the vehicle: someone in it, with its key, or in its faction
local function canUse(player, vehicle)
	if getPedOccupiedVehicle(player) == vehicle then
		return true
	end
	local x, y, z = getElementPosition(player)
	local vehicleX, vehicleY, vehicleZ = getElementPosition(vehicle)
	if getElementDimension(player) ~= getElementDimension(vehicle) or getElementInterior(player) ~= getElementInterior(vehicle)
		or getDistanceBetweenPoints3D(x, y, z, vehicleX, vehicleY, vehicleZ) > MAX_DISTANCE or isVehicleLocked(vehicle) then
		return false
	end
	local faction = getElementData(vehicle, "faction")
	return exports.global:hasItem(player, 3, getElementData(vehicle, "dbid")) and true
		or faction and exports.factions:isPlayerInFaction(player, faction) and true or false
end

local function getProblem(vehicle)
	local speedX, speedY, speedZ = getElementVelocity(vehicle)
	local pitch, roll = getElementRotation(vehicle)
	if (speedX ^ 2 + speedY ^ 2 + speedZ ^ 2) ^ 0.5 * KMH > Barricade.START_SPEED then
		return "Stop the vehicle first."
	elseif pitch > 40 and pitch < 320 or roll > 40 and roll < 320 or isElementInWater(vehicle) then
		return "The barricade can't fold out here."
	end
end

addEvent("riotbarricade:toggle", true)
addEventHandler("riotbarricade:toggle", root, function()
	local player, vehicle = client, source
	if not player or not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" or getElementModel(vehicle) ~= Barricade.MODEL
		or isPedDead(player) or isVehicleBlown(vehicle) or not canUse(player, vehicle) then
		return
	end
	if busyUntil[vehicle] and getTickCount() < busyUntil[vehicle] then
		return
	end

	local isUp = not getElementData(vehicle, Barricade.DATA)
	local problem = isUp and getProblem(vehicle)
	if problem then
		outputChatBox(problem, player, 255, 0, 0)
		return
	end

	busyUntil[vehicle] = getTickCount() + Barricade.DURATION
	setBarricade(vehicle, isUp)
	triggerEvent("sendAme", player, isUp and "presses a button, the riot barricade folds out." or "presses a button, the riot barricade folds in.")
end)

-- A wreck or a respawned vehicle has none
local function reset()
	if getElementType(source) == "vehicle" and getElementData(source, Barricade.DATA) then
		setBarricade(source, false)
	end
end
addEventHandler("onVehicleExplode", root, reset)
addEventHandler("onVehicleRespawn", root, reset)
addEventHandler("onElementModelChange", root, reset)

addEventHandler("onElementDestroy", root, function()
	busyUntil[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		if getElementData(vehicle, Barricade.DATA) then
			setBarricade(vehicle, false)
		end
	end
end)
