--[[
	Playing a recording again, seen from its camera.

	The player is in a dimension of their own (see s_recordings.lua). The cars and people of the recording are made here,
	only for this player, and moved along the recorded places. Objects of maps and gates near the way are copied into the
	dimension too, because they belong to the real one.
]]

local OBJECT_DISTANCE = 130 -- metres around the way
local MAX_OBJECTS = 500
local JUMP = 10000 -- milliseconds, with the arrow keys
local LINE_TIME = 7000 -- how long something that was said is shown
local MAX_LINES = 5

local ANIMATIONS = {
	stand = { "ped", "IDLE_stance", true },
	walk = { "ped", "WALK_player", true },
	run = { "ped", "run_player", true },
	sprint = { "ped", "sprint_civi", true },
	duck = { "ped", "WEAPON_crouch", true },
	aim = { "ped", "ARRESTgun", false },
	dead = { "ped", "FLOOR_hit_f", false },
}

local screenWidth, screenHeight = guiGetScreenSize()

local replay = nil
local lastStopped = 0 -- the number of the last replay that ended, its recording may still be on its way

local function getAngle(from, to, part)
	return from + ((to - from + 180) % 360 - 180) * part
end

-- A place between two frames. next may be nil.
local function mix(state, next, part, places)
	if not next or next.vehicle then
		return state
	end
	local result = {}
	for i = 1, places do
		result[i] = i <= 3 and state[i] + (next[i] - state[i]) * part or getAngle(state[i], next[i], part)
	end
	return result
end

-- CARS AND PEOPLE

local function setLocalData(element, key, value)
	if value then
		setElementData(element, key, value, false)
	end
end

local function createCar(actor, state)
	local variants = actor.variants or {}
	local car = createVehicle(actor.model, state[1], state[2], state[3], state[4], state[5], state[6], actor.plate or "", false, variants[1] or 255, variants[2] or 255)
	if not car then
		return nil
	end
	setElementCollisionsEnabled(car, false)
	setVehicleGravity(car, 0, 0, 0)
	setVehicleDamageProof(car, true)
	if type(actor.colors) == "table" and #actor.colors >= 3 then
		setVehicleColor(car, unpack(actor.colors))
	end
	for _, upgrade in ipairs(actor.upgrades or {}) do
		addVehicleUpgrade(car, upgrade)
	end
	if tonumber(actor.paintjob) and actor.paintjob ~= 3 then
		setVehiclePaintjob(car, actor.paintjob)
	end
	setVehicleEngineState(car, true)
	setLocalData(car, "strobelights", actor.strobes)
	return car
end

local function createPerson(actor)
	local person = createPed(actor.model, 0, 0, 0) or createPed(0, 0, 0, 0)
	if not person then
		return nil
	end
	setElementCollisionsEnabled(person, false)
	setElementFrozen(person, true)
	setLocalData(person, "clothing:id", actor.clothing)
	return person
end

local function getElement(id, state)
	local known = replay.elements[id]
	if not known then
		local actor = replay.actors[id]
		local element
		if actor.k == "v" then
			element = createCar(actor, state)
		else
			element = createPerson(actor)
		end
		known = { element = element, isCar = actor.k == "v" }
		replay.elements[id] = known
		if element then
			setElementDimension(element, replay.dimension)
		end
	end
	return known
end

local function hide(known)
	if known.isShown ~= false and isElement(known.element) then
		known.isShown = false
		if not known.isCar and getPedOccupiedVehicle(known.element) then
			removePedFromVehicle(known.element)
		end
		known.vehicle, known.animation, known.weapon = nil, nil, nil
		setElementAlpha(known.element, 0)
		setElementPosition(known.element, 0, 0, -100, false)
	end
end

local function show(known, interior)
	if known.interior ~= interior then
		known.interior = interior
		setElementInterior(known.element, interior)
	end
	if known.isShown ~= true then
		known.isShown = true
		setElementAlpha(known.element, 255)
	end
end

local function placeCar(id, state, nextState, part, speed, interior)
	local known = getElement(id, state)
	local car = known.element
	if not isElement(car) then
		return
	end
	show(known, interior)
	local place = mix(state, nextState, part, 6)
	setElementPosition(car, place[1], place[2], place[3], false)
	setElementRotation(car, place[4], place[5], place[6])
	setElementAngularVelocity(car, 0, 0, 0)
	-- metres per second become the game's speed, for the sound of the engine
	if nextState and speed > 0 then
		local factor = speed / 50
		setElementVelocity(car, (nextState[1] - state[1]) * factor, (nextState[2] - state[2]) * factor, (nextState[3] - state[3]) * factor)
	else
		setElementVelocity(car, 0, 0, 0)
	end

	if known.flags ~= state[7] then
		known.flags = state[7]
		local flags = state[7] or 0
		setVehicleSirensOn(car, flags % 2 == 1)
		setVehicleOverrideLights(car, flags >= Cams.CAR_LIGHTS and 2 or 1)
	end
end

local function getAnimation(state, nextState, frameTime)
	local flags = state[5] or 0
	if flags >= Cams.PERSON_DEAD then
		return "dead"
	elseif flags % 4 >= Cams.PERSON_AIMING then
		return "aim"
	elseif flags % 2 == Cams.PERSON_DUCKED then
		return "duck"
	end
	local speed = 0 -- metres per second
	if nextState and not nextState.vehicle and frameTime > 0 then
		speed = getDistanceBetweenPoints2D(state[1], state[2], nextState[1], nextState[2]) / frameTime * 1000
	end
	return speed < 0.4 and "stand" or speed < 3 and "walk" or speed < 7.5 and "run" or "sprint"
end

local function placePerson(id, state, nextState, part, frameTime, interior)
	local known = getElement(id, state)
	local person = known.element
	if not isElement(person) then
		return
	end

	if state.vehicle then
		local car = replay.elements[state.vehicle]
		if not car or not isElement(car.element) or not isElementStreamedIn(car.element) then
			hide(known) -- in a moment
			return
		end
		show(known, interior)
		if known.vehicle ~= state.vehicle or known.seat ~= state.seat then
			known.vehicle, known.seat, known.animation = state.vehicle, state.seat, nil
			setElementFrozen(person, false)
			setPedAnimation(person)
			warpPedIntoVehicle(person, car.element, state.seat)
		end
		return
	elseif known.vehicle then
		known.vehicle = nil
		removePedFromVehicle(person)
		setElementFrozen(person, true)
	end

	show(known, interior)
	local place = mix(state, nextState, part, 4)
	setElementPosition(person, place[1], place[2], place[3], false)
	setElementRotation(person, 0, 0, place[4], "default", true)

	if known.weapon ~= state[6] then
		known.weapon = state[6]
		if (state[6] or 0) > 0 then
			givePedWeapon(person, state[6], 100, true)
		else
			setPedWeaponSlot(person, 0)
		end
	end
	local name = getAnimation(state, nextState, frameTime)
	if not isElementStreamedIn(person) then
		known.animation = nil -- it has to start again when they are back
	elseif known.animation ~= name then
		known.animation = name
		local animation = ANIMATIONS[name]
		setPedAnimation(person, animation[1], animation[2], -1, animation[3], false, false, not animation[3])
	end
end

-- THE OBJECTS AROUND

local function copyObjects()
	local places = {} -- a part of the way: its interior and dimension, and a box around it
	for _, frame in ipairs(replay.frames) do
		local state = frame.states[frame.camera]
		state = state and state.vehicle and frame.states[state.vehicle] or state
		if state and state[1] then
			local key = frame.interior .. ":" .. frame.dimension
			local place = places[key] or { interior = frame.interior, dimension = frame.dimension, points = {} }
			places[key] = place
			local last = place.points[#place.points]
			if not last or getDistanceBetweenPoints2D(last[1], last[2], state[1], state[2]) > 30 then
				place.points[#place.points + 1] = state
			end
		end
	end

	local found = {}
	for _, object in ipairs(getElementsByType("object")) do
		local interior, dimension = getElementInterior(object), getElementDimension(object)
		local place = places[interior .. ":" .. dimension]
		-- not what people wear or carry, that has no collisions
		if place and getElementCollisionsEnabled(object) and not isElementAttached(object) and not isElementLowLOD(object) and getElementAlpha(object) > 0 then
			local x, y, z = getElementPosition(object)
			local nearest = math.huge
			for _, point in ipairs(place.points) do
				nearest = math.min(nearest, getDistanceBetweenPoints3D(x, y, z, point[1], point[2], point[3]))
			end
			if nearest < OBJECT_DISTANCE then
				found[#found + 1] = { object, nearest }
			end
		end
	end
	table.sort(found, function(a, b) return a[2] < b[2] end)

	for i = 1, math.min(#found, MAX_OBJECTS) do
		local object = found[i][1]
		local x, y, z = getElementPosition(object)
		local rx, ry, rz = getElementRotation(object)
		local copy = createObject(getElementModel(object), x, y, z, rx, ry, rz)
		if copy then
			setElementInterior(copy, getElementInterior(object))
			setElementDimension(copy, replay.dimension)
			setElementFrozen(copy, true)
			setElementCollisionsEnabled(copy, false)
			setElementDoubleSided(copy, isElementDoubleSided(object))
			setObjectScale(copy, getObjectScale(object))
			replay.objects[#replay.objects + 1] = copy
		end
	end
end

-- PLAYING

local function getFrameAt(play)
	local frames = replay.frames
	local index = replay.index
	if frames[index].play > play then
		index = 1
	end
	while frames[index + 1] and frames[index + 1].play <= play do
		index = index + 1
	end
	replay.index = index
	return frames[index], frames[index + 1]
end

local function getReplayCamera()
	local now = getTickCount()
	if not replay.isPaused then
		replay.play = math.min(replay.play + math.min(now - replay.lastTick, 250), replay.length)
	end
	replay.lastTick = now

	local frame, next = getFrameAt(replay.play)
	local isMoving = next ~= nil and not replay.isPaused
	local frameTime = next and next.play - frame.play or 0
	local part = frameTime > 0 and (replay.play - frame.play) / frameTime or 0
	if next and (next.time - frame.time > Cams.LONGEST_STEP or next.dimension ~= frame.dimension or next.interior ~= frame.interior) then
		next = nil -- it jumps there
	end
	replay.time = frame.time + (next and (next.time - frame.time) * part or 0)

	if replay.interior ~= frame.interior then
		replay.interior = frame.interior
		setCameraInterior(frame.interior)
	end

	-- first the cars, then the people who sit in them
	for _, isCarTurn in ipairs({ true, false }) do
		for id, state in pairs(frame.states) do
			local isCar = replay.actors[id].k == "v"
			local nextState = next and next.states[id]
			if isCar and isCarTurn then
				placeCar(id, state, nextState, part, isMoving and frameTime > 0 and 1000 / frameTime or 0, frame.interior)
			elseif not isCar and not isCarTurn and id ~= frame.camera and replay.actors[id].k == "p" then
				placePerson(id, state, nextState, part, isMoving and frameTime or 0, frame.interior)
			end
		end
	end
	for id, known in pairs(replay.elements) do
		if not frame.states[id] then
			hide(known)
		end
	end

	local id = frame.camera
	local state = frame.states[id]
	if state and state.vehicle then
		id = state.vehicle
		state = frame.states[id]
	end
	if not state then
		return nil
	end
	local nextState = next and next.states[id]
	if replay.actors[id].k == "v" then
		local place = mix(state, nextState, part, 6)
		local known = replay.elements[id]
		return CamView.getDashCam(known and isElement(known.element) and known.element or nil, replay.actors[id].model,
			place[1], place[2], place[3], Cctv.getAxes(place[4], place[5], place[6]))
	end
	if replay.actors[id].k == "d" then
		local place = mix(state, nextState, part, 6)
		return CamView.getDroneCam(place[1], place[2], place[3], place[6], place[4])
	end
	local place = mix(state, nextState, part, 4)
	local isDucked = (state[5] or 0) % 2 == Cams.PERSON_DUCKED
	return CamView.getBodyCam(place[1], place[2], place[3] + (isDucked and -0.1 or 0.35), place[4])
end

local function drawLines()
	local y = screenHeight - 130
	local amount = 0
	for i = #replay.lines, 1, -1 do
		local line = replay.lines[i]
		if line[1] <= replay.time and line[1] > replay.time - LINE_TIME and amount < MAX_LINES then
			local text = "[" .. line[3] .. "] " .. line[2] .. (line[5] == 1 and " shouts: " .. line[4] .. "!" or " says: " .. line[4])
			CamView.drawText(text, y, 1.2, "center", 225, 235, 255)
			y = y - 22
			amount = amount + 1
		end
	end
end

local function drawReplay()
	CamView.drawTitle(replay.isPaused and "PAUSED" or "RECORDING", not replay.isPaused, (Cams.NAMES[replay.info.kind] or "Dash cam"):upper(), replay.info.name,
		replay.info.area, Cams.formatDate(replay.info.start + math.floor(replay.time / 1000)) .. (":%02d"):format((replay.info.start + math.floor(replay.time / 1000)) % 60))
	drawLines()

	local width = screenWidth * 0.5
	local x, y = (screenWidth - width) / 2, screenHeight - 82
	dxDrawRectangle(x - 2, y - 2, width + 4, 12, tocolor(0, 0, 0, 160))
	dxDrawRectangle(x, y, width * (replay.length > 0 and replay.play / replay.length or 1), 8, tocolor(230, 40, 40, 230))
	CamView.drawText(Cams.formatSeconds(replay.play / 1000) .. " / " .. Cams.formatSeconds(replay.length / 1000), y - 24, 1.1, "center")
	CamView.drawText("Space: " .. (replay.isPaused and "play" or "pause") .. "  |  Left / Right arrow: 10 seconds  |  Wheel: zoom  |  Backspace: exit", screenHeight - 50, 1.2, "center")
end

local function drawLoading()
	dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(0, 0, 0, 255))
	CamView.drawText("Loading the recording...", screenHeight * 0.45, 2, "center")
	CamView.drawText("Backspace: exit", screenHeight - 50, 1.2, "center")
end

local function requestStop()
	triggerServerEvent("cams:stopReplay", resourceRoot)
end

local function jump(key)
	replay.play = math.max(0, math.min(replay.length, replay.play + (key == "arrow_l" and -JUMP or JUMP)))
end

local function togglePause()
	if replay.play >= replay.length then
		replay.play, replay.isPaused = 0, false -- once more
	else
		replay.isPaused = not replay.isPaused
	end
end

local function destroyReplay()
	if not replay then
		return
	end
	for _, known in pairs(replay.elements) do
		if isElement(known.element) then
			destroyElement(known.element)
		end
	end
	for _, object in ipairs(replay.objects) do
		if isElement(object) then
			destroyElement(object)
		end
	end
	replay = nil
end

addEvent("cams:prepareReplay", true)
addEventHandler("cams:prepareReplay", resourceRoot, function(number)
	if number <= lastStopped then
		return
	end
	CamView.start({
		getCamera = function() end,
		draw = drawLoading,
		fov = Cams.DASH_VIEW,
		keys = { backspace = requestStop },
	})
end)

addEvent("cams:startReplay", true)
addEventHandler("cams:startReplay", resourceRoot, function(number, info, text)
	if number <= lastStopped then
		return
	end
	destroyReplay()
	local frames = Cams.decode(text, info.actors)
	if #frames == 0 then
		requestStop()
		return
	end
	replay = {
		info = info,
		actors = info.actors,
		lines = info.lines or {},
		frames = frames,
		index = 1,
		play = 0,
		time = 0,
		length = frames[#frames].play,
		lastTick = getTickCount(),
		dimension = getElementDimension(localPlayer),
		elements = {},
		objects = {},
	}
	copyObjects()
	replay.lastTick = getTickCount()
	CamView.start({
		getCamera = getReplayCamera,
		draw = drawReplay,
		fov = info.kind == "drone" and Drones.VIEW or info.kind == "body" and Cams.BODY_VIEW or Cams.DASH_VIEW,
		keys = { space = togglePause, arrow_l = jump, arrow_r = jump, backspace = requestStop },
	})
end)

addEvent("cams:stopReplay", true)
addEventHandler("cams:stopReplay", resourceRoot, function(number)
	lastStopped = math.max(lastStopped, number)
	CamView.stop()
	destroyReplay()
	setCameraInterior(getElementInterior(localPlayer))
end)

addEventHandler("onClientResourceStop", resourceRoot, destroyReplay)
