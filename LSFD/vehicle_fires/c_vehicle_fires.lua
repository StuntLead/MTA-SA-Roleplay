--[[
	Shows the burning wrecks: flames, explosions, and a mark on the map for LSES. The driver of a fire truck also
	reports here which wrecks the water hits. s_vehicle_fires.lua decides what burns and for how long.
]]

local LSES = 2
local FIRE_BLIP = 20
local FIRE_TRUCK = 407
local RADIUS = 5
local PROGRESS_WIDTH, PROGRESS_HEIGHT = 300, 60

local burning = {} -- [vehicle] = its blip, or false without one
local progress -- while the water hits a fire: { share = until it is under control, timeLeft = , shownUntil = }
local screenWidth, screenHeight = guiGetScreenSize()

-- FLAMES AND EXPLOSIONS

-- The server only knows how high the wreck is. Nothing if there is no ground near it.
local function findGround(x, y, z)
	local ground = getGroundPosition(x, y, z + 2)
	if ground == 0 then
		return z - 0.5
	end
	return math.abs(ground - z) <= 4 and ground or nil
end

local function makeFlame(x, y, z, size)
	local ground = findGround(x, y, z)
	if ground then
		createFire(x, y, ground, size) -- goes out by itself, or with water or a fire extinguisher
	end
	return ground
end
addEvent("vehicleFire:flame", true)
addEventHandler("vehicleFire:flame", resourceRoot, makeFlame)

-- Only looks and sounds like an explosion, a real one would kill the firefighters.
addEvent("vehicleFire:explosion", true)
addEventHandler("vehicleFire:explosion", resourceRoot, function(x, y, z)
	local ground = makeFlame(x, y, z, 3)
	if not ground then
		return
	end
	createEffect("explosion_small", x, y, ground + 0.5, 0, 0, 0, 200)
	for id = 2, 4 do -- the game mixes its explosions from these three
		local sound = playSFX3D("genrl", 45, id, x, y, ground + 0.5)
		if sound then
			setSoundMinDistance(sound, 15)
			setSoundMaxDistance(sound, 200)
			setElementInterior(sound, getElementInterior(localPlayer))
			setElementDimension(sound, getElementDimension(localPlayer))
		end
	end
end)

-- MAP

local function refreshBlips()
	local isMember = exports.factions:isPlayerInFaction(localPlayer, LSES)
	for vehicle, blip in pairs(burning) do
		local isOnMap = isMember and getElementInterior(vehicle) == 0 and getElementDimension(vehicle) == 0
		if isOnMap and not blip then
			burning[vehicle] = createBlipAttachedTo(vehicle, FIRE_BLIP)
		elseif not isOnMap and blip then
			destroyElement(blip)
			burning[vehicle] = false
		end
	end
end

local function setBurning(vehicle, isBurning)
	if isBurning and burning[vehicle] == nil then
		burning[vehicle] = false
		refreshBlips()
	elseif not isBurning and burning[vehicle] ~= nil then
		if burning[vehicle] then
			destroyElement(burning[vehicle])
		end
		burning[vehicle] = nil
	end
end

addEventHandler("onClientElementDataChange", root, function(key)
	if key == "vehicle:burning" then
		setBurning(source, getElementData(source, key))
	end
end)

addEventHandler("onClientElementDestroy", root, function()
	setBurning(source, false)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		setBurning(vehicle, getElementData(vehicle, "vehicle:burning"))
	end
	setTimer(refreshBlips, 5000, 0) -- somebody can join or leave the faction
end)

-- WATER

local WATER_SPEED, GRAVITY = 25, 10 -- meters per second, like the game moves the water
local WATER_TIME, WATER_STEP = 2.4, 0.1

local function isSpraying(truck)
	return truck and getElementModel(truck) == FIRE_TRUCK and getVehicleController(truck) == localPlayer
		and (getPedControlState(localPlayer, "vehicle_fire") or getPedControlState(localPlayer, "vehicle_secondary_fire"))
end

-- Where the water leaves the truck, and its velocity.
local function getWaterJet(truck)
	local heading, pitch = getVehicleTurretPosition(truck)
	local right, forward, up = -math.sin(heading) * math.cos(pitch), math.cos(heading) * math.cos(pitch), math.sin(pitch)
	local matrix = getElementMatrix(truck)
	local truckVelocity = { getElementVelocity(truck) }
	local start, velocity = { getVehicleComponentPosition(truck, "misc_a", "world") }, {}
	for axis = 1, 3 do
		local direction = right * matrix[1][axis] + forward * matrix[2][axis] + up * matrix[3][axis]
		start[axis] = start[axis] or matrix[4][axis] + 1.5 * matrix[2][axis] + 1.8 * matrix[3][axis]
		start[axis] = start[axis] + 1.2 * direction
		velocity[axis] = direction * WATER_SPEED + truckVelocity[axis] * 50 * (axis == 3 and 0.3 or 1)
	end
	return start, velocity
end

-- The points on the way of the water until it hits something.
local function followWater(truck)
	local start, velocity = getWaterJet(truck)
	local x, y, z = unpack(start)
	local points = {}
	for time = WATER_STEP, WATER_TIME, WATER_STEP do
		local nextX, nextY = start[1] + velocity[1] * time, start[2] + velocity[2] * time
		local nextZ = start[3] + velocity[3] * time - GRAVITY / 2 * time * time
		local isHit, hitX, hitY, hitZ = processLineOfSight(x, y, z, nextX, nextY, nextZ, true, false, false, true)
		x, y, z = nextX, nextY, nextZ
		if isHit then
			x, y, z = hitX, hitY, hitZ
		end
		table.insert(points, { x, y, z })
		if isHit then
			break
		end
	end
	return points
end

--Exported
-- For the burning buildings of es-system. Returns false while the player doesn't spray from a truck.
function getWaterPoints()
	local truck = getPedOccupiedVehicle(localPlayer)
	return isSpraying(truck) and followWater(truck) or false
end

local function getWetWrecks(truck)
	local wrecks, isWet = {}, {}
	for _, point in ipairs(followWater(truck)) do
		for vehicle in pairs(burning) do
			if not isWet[vehicle] and getElementDimension(vehicle) == getElementDimension(truck)
				and getDistanceBetweenPoints3D(point[1], point[2], point[3], getElementPosition(vehicle)) <= RADIUS then
				isWet[vehicle] = true
				table.insert(wrecks, vehicle)
			end
		end
	end
	return wrecks
end

setTimer(function()
	local truck = getPedOccupiedVehicle(localPlayer)
	if next(burning) and isSpraying(truck) then
		local wrecks = getWetWrecks(truck)
		if #wrecks > 0 then
			triggerServerEvent("vehicleFire:water", resourceRoot, wrecks)
		end
	end
end, 500, 0)

local function drawProgress()
	if getTickCount() > progress.shownUntil then
		removeEventHandler("onClientRender", root, drawProgress)
		progress = nil
		return
	end

	local text = ("Keep the water on it: %d%%"):format(progress.share * 100)
	if progress.share >= 1 then
		text = ("Under control, out in %d:%02d"):format(progress.timeLeft / 60, progress.timeLeft % 60)
	end
	local x, y = (screenWidth - PROGRESS_WIDTH) / 2, screenHeight * 0.75
	dxDrawRectangle(x, y, PROGRESS_WIDTH, PROGRESS_HEIGHT, tocolor(0, 0, 0, 180))
	dxDrawText("VEHICLE FIRE", x, y + 6, x + PROGRESS_WIDTH, y + 24, tocolor(255, 150, 0), 1.2, "default-bold", "center", "center")
	dxDrawText(text, x, y + 25, x + PROGRESS_WIDTH, y + 41, tocolor(255, 255, 255), 1, "default", "center", "center")
	dxDrawRectangle(x + 10, y + 46, PROGRESS_WIDTH - 20, 6, tocolor(80, 80, 80, 180))
	dxDrawRectangle(x + 10, y + 46, (PROGRESS_WIDTH - 20) * progress.share, 6, tocolor(70, 160, 255))
end

addEvent("vehicleFire:progress", true)
addEventHandler("vehicleFire:progress", resourceRoot, function(share, timeLeft)
	if not progress then
		addEventHandler("onClientRender", root, drawProgress)
	end
	progress = { share = share, timeLeft = timeLeft, shownUntil = getTickCount() + 1500 }
end)
