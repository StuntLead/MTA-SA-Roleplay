--[[
	An engine that goes over its speed limit gets hot, and blows up when it is too hot. Below the limit it cools down
	again. The driver and the front passenger see it in c_overheat.lua.
]]

local INTERVAL = 500
local SLOWEST, FASTEST = 15, 10 -- seconds until it blows up: just above the limit, and at FULL_EXCESS above it
local FULL_EXCESS = 0.15
local COOL_DOWN = 25 -- seconds from almost blowing up to cold

local heat = {} -- [vehicle] = from 0 (cold) to 1 (blows up)
local isEngineBurnt = {} -- [vehicle] = true from the explosion until it is back at its parking spot
local lastPulse = getTickCount()

-- How far it is above the limit: 0.1 is 10%. The first km/h is free, so that driving exactly at the limit is safe.
local function getExcess(vehicle)
	if not getVehicleController(vehicle) or not getVehicleEngineState(vehicle) or isVehicleBlown(vehicle) or not VehicleTuning.isTunable(vehicle) then
		return 0
	end
	-- The tests of the handling editor drive at top speed all the time, and a customer can't pay for a test drive car.
	if VehicleTuning.isEdited(vehicle) or getElementData(vehicle, "isTestDriveCar") then
		return 0
	end
	local limit = VehicleTuning.getLimit(getVehicleHandling(vehicle))
	return math.max(0, (VehicleTuning.getSpeed(vehicle) - limit - 1) / limit)
end

local function showHeat(vehicle)
	for seat = 0, 1 do
		local occupant = getVehicleOccupant(vehicle, seat)
		if occupant and getElementType(occupant) == "player" then
			triggerClientEvent(occupant, "tuning:heat", resourceRoot, vehicle, heat[vehicle] or 0)
		end
	end
end

local function blowUp(vehicle)
	local id = getElementData(vehicle, "dbid")
	if id and id > 0 then
		addVehicleLogs(id, "Engine overheated and blew up", getVehicleController(vehicle))
	end
	-- Job vehicles belong to nobody who could repair them.
	isEngineBurnt[vehicle] = (getElementData(vehicle, "job") or 0) <= 0 or nil
	blowVehicle(vehicle)
end

local function pulse()
	local now = getTickCount()
	local seconds = math.min(2, (now - lastPulse) / 1000)
	lastPulse = now

	for _, player in ipairs(getElementsByType("player")) do
		local vehicle = getPedOccupiedVehicle(player)
		if vehicle and not heat[vehicle] and getExcess(vehicle) > 0 then
			heat[vehicle] = 0
		end
	end

	local tooHot = {}
	for vehicle, value in pairs(heat) do
		local excess = getExcess(vehicle)
		if excess > 0 then
			value = value + seconds / (SLOWEST + (FASTEST - SLOWEST) * math.min(1, excess / FULL_EXCESS))
		else
			value = value - seconds / COOL_DOWN
		end
		if value >= 1 then
			table.insert(tooHot, vehicle)
		end
		heat[vehicle] = value > 0 and value < 1 and value or nil
		showHeat(vehicle)
	end

	for _, vehicle in ipairs(tooHot) do
		blowUp(vehicle)
	end
end
setTimer(pulse, INTERVAL, 0)

-- The same as when a car breaks down from damage: it has to be repaired before the engine starts again.
local function breakEngine(vehicle)
	if isElement(vehicle) then
		setElementHealth(vehicle, 300)
		setVehicleDamageProof(vehicle, true)
		setVehicleEngineState(vehicle, false)
		exports.anticheat:setEld(vehicle, "engine", 0)
		exports.anticheat:setEld(vehicle, "enginebroke", 1)
	end
end

addEventHandler("onVehicleRespawn", root, function()
	heat[source] = nil
	if isEngineBurnt[source] then
		isEngineBurnt[source] = nil
		-- The game repairs the vehicle for all players right after this event, so this has to wait for it.
		setTimer(breakEngine, 1000, 1, source)
	end
end)

addEventHandler("onElementDestroy", root, function()
	heat[source] = nil
	isEngineBurnt[source] = nil
end)
