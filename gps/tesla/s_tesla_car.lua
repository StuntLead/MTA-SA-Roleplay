-- Self-driving taxi: moves the car. A player nearby does that, because only a player's game knows the ground and what is
-- in the way. The best one is a passenger. The server drives by itself while nobody is around, and it takes over again
-- as soon as the player stops answering, for example after a crash of the game.

TeslaCar = {}

local TICK = 250
local PLAYER_DISTANCE = 100 -- metres in which a player can move the car
local VISIBLE_DISTANCE = 400 -- metres in which the server moves it more often
local ANSWER_TIME = 2000 -- after this time without news the server takes over
local OFFER_TIME = 4000
local PAUSE_TIME = 8000 -- until a player who didn't answer is asked again
local GATE_DISTANCE = 25 -- metres in which the server looks for closed gates, if nobody moves the car who sees them

local vehicle
local drive -- the drive it's on: leg, route, knots, s, speed, stopAt, player, lastNews, onArrive
local leg = 0
local lastLink -- the road it stopped on
local offer -- the player who was asked to move it
local pauses = {}
local lights = {}
local blink = false

local function setState(key, value, sync)
	if getElementData(vehicle, key) ~= value then
		exports.anticheat:setEld(vehicle, key, value, sync)
	end
end

function TeslaCar.getVehicle()
	local current = exports.pool:getElement("vehicle", TESLA_VEHICLE_ID)
	if not isElement(current) then
		current = nil
	end
	if current ~= vehicle then
		vehicle = current
		lights = {}
		if vehicle then
			TeslaOrders.onVehicleFound(vehicle)
		end
	end
	return vehicle
end

-- Why it can't drive, or nil
function TeslaCar.getProblem()
	if not TeslaCar.getVehicle() then
		return "The car doesn't exist right now."
	elseif drive then
		return nil
	elseif getElementInterior(vehicle) ~= 0 or getElementDimension(vehicle) ~= 0 or (tonumber(getElementData(vehicle, "Impounded")) or 0) > 0
		or getVehicleTowingVehicle(vehicle) then
		return "The car is not in service right now."
	elseif next(getVehicleOccupants(vehicle) or {}) then
		return "Somebody is using the car right now."
	end
	return nil
end

function TeslaCar.isDriving()
	return drive ~= nil
end

function TeslaCar.getProgress() -- seconds and metres left, and where it stops
	if not drive then
		return nil
	end
	local route = drive.route
	return TeslaRoute.getTimeLeft(route, drive.s), math.max(0, route.length - drive.s), route.x[route.count], route.y[route.count], route.z[route.count]
end

local function setFrozen(isFrozen)
	setElementFrozen(vehicle, isFrozen)
	setState("handbrake", isFrozen and 1 or 0, "all")
end

function TeslaCar.setEngine(isOn)
	setVehicleEngineState(vehicle, isOn)
	setState("engine", isOn and 1 or 0)
	if not isOn then
		lights.override = 1
		setVehicleOverrideLights(vehicle, 1)
		setState("lights", 0, "all")
	end
end

-- Lights at night, and signals before a turn. The same way as the signals of other cars, see realism/indicators_s.lua.
local function updateLights(isSeen)
	local hour = getTime()
	local isNight = hour >= 20 or hour < 7
	local side = isSeen and drive and drive.speed > 0.5 and TeslaRoute.getSignal(drive.route, drive.s) or nil
	blink = not blink
	if side and not blink then
		return -- twice a second is enough
	end
	drive.isOn = side ~= nil and not drive.isOn

	local override = (isNight or side) and 2 or 1
	if lights.override ~= override then
		lights.override = override
		setVehicleOverrideLights(vehicle, override)
		setState("lights", isNight and 1 or 0, "all")
	end
	for light = 0, 3 do
		local isLeft = light == 0 or light == 3
		local state = 0
		if side then
			local isSignal = (side == "left") == isLeft
			state = isSignal and (drive.isOn and 0 or 1) or (not isSignal and isNight and 0 or 1)
		end
		if lights[light] ~= state then
			lights[light] = state
			setVehicleLightState(vehicle, light, state)
		end
	end
end

-- Puts the car where the drive has got to
local function placeCar()
	local point = TeslaRoute.getPoint(drive.route, drive.s)
	local speed = drive.speed / 50
	setElementPosition(vehicle, point.x, point.y, point.z + 0.8)
	setElementRotation(vehicle, math.deg(math.atan(point.slope)), 0, TeslaRoute.getHeading(point.dirX, point.dirY))
	setElementVelocity(vehicle, point.dirX * speed, point.dirY * speed, point.slope * speed)
	drive.placed = getTickCount()
end

local function release(player)
	if isElement(player) then
		triggerClientEvent(player, "tesla:release", resourceRoot, drive.leg)
	end
end

local function takeOver()
	if drive.player then
		pauses[drive.player] = getTickCount() + PAUSE_TIME
		release(drive.player)
		drive.player = nil
	end
	setElementSyncer(vehicle, false)
	placeCar()
end

local function finish()
	local onArrive, player = drive.onArrive, drive.player
	drive.speed = 0
	release(player)
	if offer and offer.player ~= player then
		release(offer.player)
	end
	updateLights(false)
	drive, offer = nil, nil
	setElementVelocity(vehicle, 0, 0, 0)
	setFrozen(true)
	setElementSyncer(vehicle, true)
	if onArrive then
		onArrive()
	end
end

-- Asks a player to move the car
local function choosePlayer(now)
	local occupants = getVehicleOccupants(vehicle) or {}
	local current = drive.player
	local isPassenger = current and getPedOccupiedVehicle(current) == vehicle
	if isPassenger or (current and not next(occupants)) then
		return
	end
	if offer then
		if isElement(offer.player) and now - offer.time < OFFER_TIME then
			return
		end
		pauses[offer.player] = now + PAUSE_TIME
		offer = nil
	end

	local best, bestDistance
	for _, player in pairs(occupants) do
		if getElementType(player) == "player" and (pauses[player] or 0) < now then
			best = best or player
		end
	end
	if not best and not current then
		local x, y, z = getElementPosition(vehicle)
		for _, player in ipairs(getElementsWithinRange(x, y, z, PLAYER_DISTANCE, "player")) do
			if getElementInterior(player) == 0 and getElementDimension(player) == 0 and (pauses[player] or 0) < now
				and getElementData(player, "loggedin") == 1 then
				local distance = getDistanceBetweenPoints3D(x, y, z, getElementPosition(player))
				if not bestDistance or distance < bestDistance then
					best, bestDistance = player, distance
				end
			end
		end
	end
	if best then
		offer = { player = best, time = now }
		triggerClientEvent(best, "tesla:offer", resourceRoot, drive.leg, vehicle, drive.knots)
	end
end

-- Metres to a closed gate on the way. The server doesn't know what exactly blocks the road, so it goes by the place of the gate.
local function getGateAhead(x, y, z)
	local nearest
	for _, gate in ipairs(getElementsWithinRange(x, y, z, GATE_DISTANCE, "object")) do
		local parameters = getElementData(gate, "gate") and getElementData(gate, "gate:parameters")
		if type(parameters) == "table" and not parameters.state and getElementDimension(gate) == 0 then
			local gateX, gateY = getElementPosition(gate)
			local along, side = TeslaRoute.locate(drive.route, gateX, gateY, drive.s, drive.s + GATE_DISTANCE)
			if along and along > drive.s + 0.5 and math.abs(side) < 10 then
				nearest = math.min(nearest or GATE_DISTANCE, along - drive.s)
			end
		end
	end
	return nearest
end

local function tick()
	if not TeslaCar.getVehicle() then
		if drive then
			local onLost = drive.onLost
			release(drive.player)
			drive, offer = nil, nil
			onLost()
		end
		return
	elseif not drive then
		return
	end

	local now = getTickCount()
	local x, y, z = getElementPosition(vehicle)
	local isSeen = #getElementsWithinRange(x, y, z, VISIBLE_DISTANCE, "player") > 0

	if drive.player then
		local point = TeslaRoute.getPoint(drive.route, drive.s)
		if not isElement(drive.player) or now - drive.lastNews > ANSWER_TIME or getElementSyncer(vehicle) ~= drive.player
			or getDistanceBetweenPoints2D(x, y, point.x, point.y) > 60 then
			takeOver()
		end
	else
		local seconds = math.min((now - drive.time) / 1000, 1)
		local gate = next(getVehicleOccupants(vehicle) or {}) and getGateAhead(x, y, z)
		while seconds > 0.001 do
			local step = math.min(seconds, 0.05)
			local wanted = TeslaRoute.getSpeed(drive.route, drive.s, drive.speed, getTrafficLightState(), drive.stopAt)
			if gate then
				wanted = math.min(wanted, math.sqrt(6 * math.max(0, gate - 6)))
			end
			drive.speed = TeslaRoute.changeSpeed(drive.speed, wanted, step)
			drive.s = math.min(drive.route.length, drive.s + drive.speed * step)
			seconds = seconds - step
		end
		if gate and drive.speed < 0.3 and gate < 8 and now - (drive.gateNews or 0) > 3000 then
			drive.gateNews = now
			TeslaOrders.onGate()
			if not drive then
				return
			end
		end
		if isSeen or now - drive.placed >= 1000 then
			placeCar()
		end
	end
	drive.time = now

	if drive.speed < 0.1 and (drive.s >= drive.route.length - 0.8 or (drive.stopAt and drive.s >= drive.stopAt - 0.8)) then
		finish()
		return
	end
	if isElementFrozen(vehicle) then
		setFrozen(false) -- it was respawned or somebody used the handbrake
	end
	if not isVehicleDamageProof(vehicle) then
		setVehicleDamageProof(vehicle, true)
	end
	if not getVehicleEngineState(vehicle) then
		TeslaCar.setEngine(true)
	end
	updateLights(isSeen)
	choosePlayer(now)
end

-- Drives somewhere, see TeslaRoads.plan. onArrive is called when it stands there, or where it was told to stop. onLost is
-- called if the car disappears. Returns false if there is no way.
function TeslaCar.drive(to, onArrive, onLost)
	if drive or not TeslaCar.getVehicle() then
		return false
	end
	local x, y, z = getElementPosition(vehicle)
	local _, _, heading = getElementRotation(vehicle)
	local knots, link = TeslaRoads.plan({ x = x, y = y, z = z, heading = heading, link = lastLink }, to)
	if not knots then
		return false
	end

	local now = getTickCount()
	leg = leg + 1
	drive = { leg = leg, knots = knots, route = TeslaRoute.build(knots), s = 0, speed = 0, time = now, placed = now, onArrive = onArrive, onLost = onLost }
	drive.route.z[1] = z - 0.8
	lastLink = not to.heading and link or nil
	pauses = {}
	fixVehicle(vehicle)
	setVehicleDamageProof(vehicle, true)
	setVehicleLocked(vehicle, false)
	setFrozen(false)
	TeslaCar.setEngine(true)
	setElementSyncer(vehicle, false)
	return true
end

-- Stops as soon as it comfortably can
function TeslaCar.stop(onArrive)
	drive.onArrive = onArrive
	drive.stopAt = TeslaRoute.getStopPlace(drive.route, drive.s, drive.speed)
	lastLink = nil
	if drive.player then
		triggerClientEvent(drive.player, "tesla:stop", resourceRoot, drive.leg, drive.stopAt)
	end
end

addEvent("tesla:ready", true)
addEventHandler("tesla:ready", resourceRoot, function(ofLeg)
	if not drive or ofLeg ~= drive.leg or not offer or offer.player ~= client or not vehicle then
		return
	end
	offer = nil
	local isFromServer = not drive.player
	if isFromServer then
		placeCar()
	else
		release(drive.player)
	end
	drive.player = client
	drive.lastNews = getTickCount()
	setElementSyncer(vehicle, client)
	triggerClientEvent(client, "tesla:go", resourceRoot, drive.leg, drive.s, drive.speed, drive.stopAt, isFromServer)
end)

local function isNumber(value)
	return type(value) == "number" and value == value and math.abs(value) < 1e6
end

addEvent("tesla:report", true)
addEventHandler("tesla:report", resourceRoot, function(ofLeg, s, speed)
	if drive and drive.leg == ofLeg and drive.player == client and isNumber(s) and isNumber(speed) then
		local passed = (getTickCount() - drive.lastNews) / 1000
		if s < drive.s + 40 * passed + 30 then
			drive.s = math.max(0, math.min(drive.route.length, s))
			drive.speed = math.max(0, math.min(40, speed))
			drive.lastNews = getTickCount()
		end
	end
end)

local function sendToPlayersNearby(event, distance, ...)
	local x, y, z = getElementPosition(vehicle)
	local players = getElementsWithinRange(x, y, z, distance, "player")
	if #players > 0 then
		triggerClientEvent(players, event, resourceRoot, vehicle, ...)
	end
end

addEvent("tesla:honk", true)
addEventHandler("tesla:honk", resourceRoot, function()
	if drive and drive.player == client and getTickCount() - (drive.honked or 0) > 2000 then
		drive.honked = getTickCount()
		sendToPlayersNearby("tesla:horn", 80)
	end
end)

-- Something has been in the way for a long time: the car goes through it.
addEvent("tesla:pass", true)
addEventHandler("tesla:pass", resourceRoot, function(obstacle)
	if drive and drive.player == client and isElement(obstacle)
		and not (getElementData(obstacle, "gate") and next(getVehicleOccupants(vehicle) or {})) then
		sendToPlayersNearby("tesla:passing", 150, obstacle)
	end
end)

addEvent("tesla:gate", true)
addEventHandler("tesla:gate", resourceRoot, function()
	if drive and drive.player == client and next(getVehicleOccupants(vehicle) or {}) then
		TeslaOrders.onGate()
	end
end)

addEventHandler("onPlayerQuit", root, function()
	pauses[source] = nil
	if offer and offer.player == source then
		offer = nil
	end
	if drive and drive.player == source then
		drive.player = nil
		if vehicle then
			setElementSyncer(vehicle, false)
			drive.time = getTickCount()
		end
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(tick, TICK, 0)
end)
