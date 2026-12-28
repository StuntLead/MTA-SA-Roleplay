--[[
	Every vehicle that blows up alarms the Los Santos Emergency Services and burns for 20 minutes. It throws flames and
	small explosions around, and vehicles that stand too close catch fire too. A minute of water from a fire truck brings
	the fire under control: it can't spread any more, and is out 10 minutes after the explosion.

	The wreck stays until the fire is out. The vehicle resource asks isVehicleBurning before it brings the vehicle back.
]]

local INTERVAL = 1000
local BURN_TIME, CONTROLLED_BURN_TIME = 20 * 60, 10 * 60 -- seconds
local WATER_NEEDED = 60 -- seconds of water, two fire trucks need half as long
local WATER_RANGE = 60
local RADIUS = 5
local VIEW_DISTANCE = 200

-- Seconds, somewhere between the two.
local FLAME_DELAY = { 2, 4 }
local EXPLOSION_DELAY = { 20, 60 }
local CATCH_FIRE_DELAY = { 60, 120 } -- how long a vehicle can stand beside a fire
local CATCH_FIRE_WARNING = 30 -- it burns for this long before it blows up
local CATCH_FIRE_DISTANCE = RADIUS + 1 -- from center to center, so that a car parked behind it counts
-- A vehicle that comes back to its parking spot beside a younger fire can't catch fire again, or it would never end.
local SAFE_TIME = 30 * 60

local FIRE_TRUCK = 407
local FIREPROOF_MODELS = { [FIRE_TRUCK] = true, [544] = true }
local FIREPROOF_TYPES = { BMX = true, Train = true }

local fires = {} -- [vehicle] = its fire
local safeUntil = {} -- [vehicle] = when it can catch fire again

local function getTime()
	return getTickCount() / 1000
end

local function pickBetween(range)
	return range[1] + math.random() * (range[2] - range[1])
end

local function isControlled(fire)
	return fire.water >= WATER_NEEDED
end

local function getTimeLeft(fire, now)
	return fire.startedAt + (isControlled(fire) and CONTROLLED_BURN_TIME or BURN_TIME) - now
end

function isVehicleBurning(vehicle)
	return fires[vehicle] ~= nil
end

local function triggerForViewers(event, vehicle, ...)
	local x, y, z = getElementPosition(vehicle)
	local interior, dimension = getElementInterior(vehicle), getElementDimension(vehicle)
	for _, player in ipairs(getElementsByType("player")) do
		if getElementInterior(player) == interior and getElementDimension(player) == dimension then
			local playerX, playerY, playerZ = getElementPosition(player)
			if getDistanceBetweenPoints3D(x, y, z, playerX, playerY, playerZ) <= VIEW_DISTANCE then
				triggerClientEvent(player, event, resourceRoot, ...)
			end
		end
	end
end

local function pickPlaceAround(vehicle, radius)
	local x, y, z = getElementPosition(vehicle)
	local angle, distance = math.random() * 2 * math.pi, radius * math.sqrt(math.random())
	return x + math.cos(angle) * distance, y + math.sin(angle) * distance, z
end

local function showFlame(vehicle, radius)
	local x, y, z = pickPlaceAround(vehicle, radius)
	triggerForViewers("vehicleFire:flame", vehicle, x, y, z, 1.5 + math.random() * 1.5)
end

-- STARTING AND ENDING

local function startFire(vehicle)
	local now = getTime()
	local fire = {
		startedAt = now,
		water = 0,
		sprayedAt = {}, -- [player] = when their water hit it last
		flames = 0,
		nextFlame = now,
		nextExplosion = now + pickBetween(EXPLOSION_DELAY),
		catchesFireAt = {}, -- [vehicle beside it] = when
		place = exports.global:getElementZoneName(vehicle),
	}
	alarmAboutFire(vehicle, fire.place, fires)
	fires[vehicle] = fire
	exports.anticheat:setEld(vehicle, "vehicle:burning", true, "all")
end

local function endFire(vehicle)
	local fire = fires[vehicle]
	fires[vehicle] = nil
	safeUntil[vehicle] = getTime() + SAFE_TIME
	if isElement(vehicle) then
		exports.anticheat:setEld(vehicle, "vehicle:burning", false, "all")
	end
	tellFirefighters({ ("[RADIO] The vehicle fire at %s is out."):format(fire.place) })
end

addEventHandler("onVehicleExplode", root, function()
	-- The missions in server_bellmission.lua make their own fire and alarm.
	local isMission = getElementParent(source) == getResourceDynamicElementRoot(getThisResource())
	if not fires[source] and not isMission and not isElementInWater(source) then
		startFire(source)
	end
end)

addEventHandler("onElementDestroy", root, function()
	if fires[source] then
		endFire(source)
	end
	safeUntil[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for vehicle in pairs(fires) do
		exports.anticheat:setEld(vehicle, "vehicle:burning", false, "all")
	end
end)

-- BURNING

local function canCatchFire(vehicle, now)
	return not fires[vehicle] and now >= (safeUntil[vehicle] or 0) and not isVehicleBlown(vehicle) and not isElementInWater(vehicle)
		and not FIREPROOF_MODELS[getElementModel(vehicle)] and not FIREPROOF_TYPES[getVehicleType(vehicle)]
end

-- Adds the vehicles that blow up now to the list.
local function heatNeighbours(vehicle, fire, now, list)
	local x, y, z = getElementPosition(vehicle)
	local catchesFireAt = {} -- without the vehicles that have been driven away
	for _, neighbour in ipairs(getElementsWithinRange(x, y, z, CATCH_FIRE_DISTANCE, "vehicle", getElementInterior(vehicle), getElementDimension(vehicle))) do
		if canCatchFire(neighbour, now) then
			local time = fire.catchesFireAt[neighbour] or now + pickBetween(CATCH_FIRE_DELAY)
			catchesFireAt[neighbour] = time
			if now >= time then
				table.insert(list, neighbour)
			elseif now >= time - CATCH_FIRE_WARNING and math.random(5) == 1 then
				showFlame(neighbour, 1)
			end
		end
	end
	fire.catchesFireAt = catchesFireAt
end

local function burn(vehicle, fire, now, list)
	local speedX, speedY, speedZ = getElementVelocity(vehicle)
	if speedX * speedX + speedY * speedY + speedZ * speedZ > 0.01 then
		return -- still flying or rolling
	end

	if now >= fire.nextFlame then
		-- Every third one burns on the wreck itself.
		fire.flames = fire.flames + 1
		showFlame(vehicle, fire.flames % 3 == 1 and 1 or RADIUS)
		fire.nextFlame = now + pickBetween(FLAME_DELAY) * (isControlled(fire) and 3 or 1)
	end

	if isControlled(fire) then
		return
	end
	if now >= fire.nextExplosion then
		triggerForViewers("vehicleFire:explosion", vehicle, pickPlaceAround(vehicle, RADIUS))
		fire.nextExplosion = now + pickBetween(EXPLOSION_DELAY)
	end
	heatNeighbours(vehicle, fire, now, list)
end

local function pulse()
	local now = getTime()
	local out, blowingUp = {}, {}
	for vehicle, fire in pairs(fires) do
		-- It isn't a wreck any more when somebody of the staff has fixed or respawned it.
		if not isVehicleBlown(vehicle) or isElementInWater(vehicle) or getTimeLeft(fire, now) <= 0 then
			table.insert(out, vehicle)
		else
			burn(vehicle, fire, now, blowingUp)
		end
	end

	for _, vehicle in ipairs(out) do
		endFire(vehicle)
	end
	for _, vehicle in ipairs(blowingUp) do
		if not isVehicleBlown(vehicle) then
			local id = tonumber(getElementData(vehicle, "dbid")) or 0
			if id > 0 then
				exports.vehicle_manager:addVehicleLogs(id, "Caught fire from a burning vehicle and blew up")
			end
			blowVehicle(vehicle)
		end
	end
end
setTimer(pulse, INTERVAL, 0)

-- WATER

-- element is where the water comes from: a truck, or a player with a hose. The water of a truck has the strength 1.
local function spray(player, element, vehicles, strength, range)
	local now = getTime()
	local x, y, z = getElementPosition(element)
	for _, vehicle in ipairs(vehicles) do
		local fire = fires[vehicle]
		if fire and getElementDimension(vehicle) == getElementDimension(element) and getDistanceBetweenPoints3D(x, y, z, getElementPosition(vehicle)) <= range then
			local wasControlled = isControlled(fire)
			local pause = now - (fire.sprayedAt[player] or 0)
			fire.sprayedAt[player] = now
			if pause <= 1 then
				fire.water = fire.water + pause * strength
			end

			local timeLeft = getTimeLeft(fire, now)
			if isControlled(fire) and not wasControlled and timeLeft > 0 then
				tellFirefighters({ ("[RADIO] The vehicle fire at %s is under control. It will be out in %d min."):format(fire.place, math.ceil(timeLeft / 60)) })
			end
			triggerClientEvent(player, "vehicleFire:progress", resourceRoot, math.min(1, fire.water / WATER_NEEDED), math.max(0, timeLeft))
		end
	end
end

-- The driver of a fire truck reports twice a second which wrecks the water hits, see c_vehicle_fires.lua.
addEvent("vehicleFire:water", true)
addEventHandler("vehicleFire:water", resourceRoot, function(vehicles)
	local truck = getPedOccupiedVehicle(client)
	if truck and getElementModel(truck) == FIRE_TRUCK and getVehicleController(truck) == client and type(vehicles) == "table" then
		spray(client, truck, vehicles, 1, WATER_RANGE)
	end
end)

--Exported
-- For hoses and fire extinguishers on foot, es-system checks who has one.
function sprayVehicles(player, vehicles, strength, range)
	spray(player, player, vehicles, strength, range)
end
