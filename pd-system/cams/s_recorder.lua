--[[
	The memory of the body cams, dash cams and drones: the last three minutes of what each of them saw.

	g_cams.lua explains the frames. Cars and people that are near two cameras are only read once per step, and one that
	stands still uses the same table in all frames, so many cameras don't need much memory.
]]

Recorder = {}

local REFRESH_STEPS = 5 -- how often to look which cars and people are near
local CAR_DISTANCE, PERSON_DISTANCE = 80, 60
local MAX_CARS, MAX_PEOPLE = 10, 12
local DRONE_DISTANCE = 120 -- it looks from above, so it sees more
local SHORTEST = 10 -- frames

local recorders = {} -- [element with the camera] = { frames, first, last, lines, near, turn, isOn }
local actors = {} -- [element] = what it looks like, see getActor
local DRONE = { k = "d" }
local states = {} -- [element] = { step = when it was read, state = its state }
local step = 0

local function round(value)
	return math.floor(value + 0.5)
end

-- What a car or a person looks like. Someone with other clothes is another actor.
local function getActor(element)
	if Cams.isDrone(element) then
		return DRONE
	end
	local model = getElementModel(element)
	local isCar = getElementType(element) == "vehicle"
	local kind = isCar and "v" or "p"
	local clothing = not isCar and tonumber(getElementData(element, "clothing:id")) or nil
	local actor = actors[element]
	if not actor or actor.k ~= kind or actor.model ~= model or actor.clothing ~= clothing then
		actor = { k = kind, model = model, clothing = clothing }
		if isCar then
			actor.colors = { getVehicleColor(element, true) }
			actor.plate = getVehiclePlateText(element)
			actor.variants = { getVehicleVariant(element) }
			actor.upgrades = getVehicleUpgrades(element)
			actor.paintjob = getVehiclePaintjob(element)
		end
		actors[element] = actor
	end
	if isCar then
		actor.strobes = getElementData(element, "strobelights") or actor.strobes
	end
	return actor
end

local function isSame(state, other)
	if not state or state.vehicle ~= other.vehicle or state.seat ~= other.seat or #state ~= #other then
		return false
	end
	for i = 1, #other do
		if state[i] ~= other[i] then
			return false
		end
	end
	return true
end

local function readCar(car)
	local x, y, z = getElementPosition(car)
	local rx, ry, rz = getElementRotation(car)
	local flags = (getVehicleSirensOn(car) and Cams.CAR_SIREN or 0) + (getVehicleOverrideLights(car) == 2 and Cams.CAR_LIGHTS or 0)
	return { round(x * 100), round(y * 100), round(z * 100), round(rx * 10), round(ry * 10), round(rz * 10), flags }
end

local function readPerson(person)
	local car = getPedOccupiedVehicle(person)
	if car then
		return { vehicle = getActor(car), seat = getPedOccupiedVehicleSeat(person) or 0 }
	end
	local x, y, z = getElementPosition(person)
	local _, _, rz = getElementRotation(person)
	local flags = isPedDead(person) and Cams.PERSON_DEAD or 0
	if flags == 0 then
		flags = (isPedDucked(person) and Cams.PERSON_DUCKED or 0)
			+ (getElementType(person) == "player" and getControlState(person, "aim_weapon") and Cams.PERSON_AIMING or 0)
	end
	return { round(x * 100), round(y * 100), round(z * 100), round(rz * 10), flags, getPedWeapon(person) or 0 }
end

local function readDrone(drone)
	local x, y, z, heading, pitch = Drones.getPlace(drone)
	return { round(x * 100), round(y * 100), round(z * 100), round(pitch * 10), 0, round(heading * 10), 0 }
end

local function getState(element)
	local known = states[element]
	if not known then
		known = {}
		states[element] = known
	end
	if known.step ~= step then
		known.step = step
		local state = (Cams.isDrone(element) and readDrone or getElementType(element) == "vehicle" and readCar or readPerson)(element)
		if not isSame(known.state, state) then
			known.state = state
		end
	end
	return known.state
end

-- The nearest elements of some types, in the same place as the one with the camera
local function findNear(camera, types, distance, maximum, result)
	local x, y, z = getElementPosition(camera)
	local interior, dimension = getElementInterior(camera), getElementDimension(camera)
	local found = {}
	for _, kind in ipairs(types) do
		for _, element in ipairs(getElementsWithinRange(x, y, z, distance, kind)) do
			if element ~= camera and getElementInterior(element) == interior and getElementDimension(element) == dimension
				and getElementAlpha(element) > 0 then
				local otherX, otherY, otherZ = getElementPosition(element)
				found[#found + 1] = { element, getDistanceBetweenPoints3D(x, y, z, otherX, otherY, otherZ) }
			end
		end
	end
	table.sort(found, function(a, b) return a[2] < b[2] end)
	for i = 1, math.min(#found, maximum) do
		result[#result + 1] = found[i][1]
	end
end

local function record(camera, recorder, time)
	if not recorder.near or (step + recorder.turn) % REFRESH_STEPS == 0 then
		recorder.near = {}
		local isDrone = Cams.isDrone(camera)
		findNear(camera, { "vehicle" }, isDrone and DRONE_DISTANCE or CAR_DISTANCE, MAX_CARS, recorder.near)
		findNear(camera, { "player", "ped" }, isDrone and DRONE_DISTANCE or PERSON_DISTANCE, MAX_PEOPLE, recorder.near)
	end

	local interior, dimension = getElementInterior(camera), getElementDimension(camera)
	local frame = { time, interior, dimension, getActor(camera), getState(camera) }
	local ownCar = getElementType(camera) == "player" and getPedOccupiedVehicle(camera)
	if ownCar then
		frame[#frame + 1] = getActor(ownCar)
		frame[#frame + 1] = getState(ownCar)
	end
	for _, element in ipairs(recorder.near) do
		if isElement(element) and element ~= ownCar and getElementInterior(element) == interior and getElementDimension(element) == dimension
			and (getElementType(element) == "vehicle" or getPedOccupiedVehicle(element) ~= camera) then -- the ones in its own car are behind the dash cam
			frame[#frame + 1] = getActor(element)
			frame[#frame + 1] = getState(element)
		end
	end

	recorder.last = recorder.last + 1
	recorder.frames[recorder.last] = frame
	while recorder.last - recorder.first >= Cams.RECORD_FRAMES do
		recorder.frames[recorder.first] = nil
		recorder.first = recorder.first + 1
	end
	local start = recorder.frames[recorder.first][1]
	while recorder.lines[1] and recorder.lines[1].time < start do
		table.remove(recorder.lines, 1)
	end
end

function Recorder.step()
	step = step + 1
	local time = getTickCount()
	for camera, recorder in pairs(recorders) do
		if not isElement(camera) then
			recorders[camera] = nil
		elseif recorder.isOn then
			record(camera, recorder, time)
		end
	end
end

-- Dash cams record while someone is in the car or near it, so parked cars far from everyone cost nothing.
local function shouldRecord(camera)
	if Cams.isDrone(camera) then
		return Drones.isFlying(camera)
	elseif getElementType(camera) == "player" then
		return true
	elseif next(getVehicleOccupants(camera) or {}) then
		return true
	end
	local x, y, z = getElementPosition(camera)
	for _, player in ipairs(getElementsWithinRange(x, y, z, 40, "player")) do
		if getElementDimension(player) == getElementDimension(camera) then
			return true
		end
	end
	return false
end

-- Tells which cameras there are now: { [element] = true }
function Recorder.setCameras(cameras)
	for camera in pairs(recorders) do
		if not cameras[camera] then
			recorders[camera] = nil
		end
	end
	for camera in pairs(cameras) do
		if not recorders[camera] then
			recorders[camera] = { frames = {}, first = 1, last = 0, lines = {}, turn = math.random(REFRESH_STEPS) }
		end
		recorders[camera].isOn = shouldRecord(camera)
	end

	-- forget what is not near any camera now
	for element, known in pairs(states) do
		if not isElement(element) or step - known.step > REFRESH_STEPS * 4 then
			states[element] = nil
			actors[element] = nil
		end
	end
end

-- Adds something that was said near a camera
function Recorder.hear(camera, line)
	local recorder = recorders[camera]
	if recorder and recorder.isOn and recorder.last >= recorder.first then
		line.time = getTickCount()
		recorder.lines[#recorder.lines + 1] = line
	end
end

function Recorder.isListening(camera)
	return recorders[camera] ~= nil and recorders[camera].isOn
end

function Recorder.getSeconds(camera)
	local recorder = recorders[camera]
	return recorder and math.floor((recorder.last - recorder.first + 1) * Cams.RECORD_STEP / 1000) or 0
end

-- What the camera saw in the last three minutes: a table about it and the text of its frames, or nil without enough
function Recorder.build(camera, name, area)
	local recorder = recorders[camera]
	if not recorder or recorder.last - recorder.first + 1 < SHORTEST then
		return nil
	end

	local frames = {}
	for i = recorder.first, recorder.last do
		frames[#frames + 1] = recorder.frames[i]
	end
	local list, text = Cams.encode(frames)
	local start = frames[1][1]
	local lines = {}
	for _, line in ipairs(recorder.lines) do
		lines[#lines + 1] = { math.max(0, line.time - start), line.name, line.languageName, line.language, line.message, line.isShout and 1 or 0 }
	end
	return {
		kind = Cams.isDrone(camera) and "drone" or getElementType(camera) == "player" and "body" or "dash",
		name = name,
		area = area,
		start = getRealTime().timestamp - math.floor((getTickCount() - start) / 1000),
		seconds = math.floor(#frames * Cams.RECORD_STEP / 1000),
		interior = frames[1][2],
		actors = list,
		lines = lines,
	}, text
end
