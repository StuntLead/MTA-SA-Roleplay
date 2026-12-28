--[[
	All rides on the screen. The server only tells when a ride starts and who sits where. Where everything is follows from the time
	since then, so it moves smoothly and is at the same place for everybody. The riders are put into their seats in the same moment,
	with their whole body turned like the seat, also upside down.

	RideView.add(id, view) with these functions and values of the ride, most of them can be left out:
	  center, distance         the ride moves only when the camera is this near to the center
	  load()                   creates the objects
	  place(view, time)        puts them where they belong
	  getTime(view)            what getSeat of the ride wants to know, without this the time since the start
	  getOutside(view, seat)   the camera that looks from outside: x, y, z, distance, direction in which it looks (radians)
	  limitCamera(x, y, z)     keeps this camera inside a building
	  loops                    { name, distance, isOwn, get(view, time, speed) = volume, speed, x, y, z } while the ride runs
	  lights                   { radius, red, green, blue, get(view, time) = x, y, z } at night
	  onState(view, isNewPhase), onFrame(view, time), getSpeed(view, seat)
	  getStatus(view, time, speed, seat), help(view, seat), getDeskText(view), isDriver(seat)
	  canSit(view, seat), canGetUp(view, seat), getExtraRiders(view) = { [seat] = ped }
]]

RideView = {}

local RIDE_DISTANCE = 280 -- the objects are not visible any more further away
local BAR_OPEN = -0.95 -- radians
local HANDS_TURN, HANDS_TIME = math.rad(118), 300
local ARMS = { { 22, 23, 24, 25, 26 }, { 32, 33, 34, 35, 36 } } -- bones, the first one is the shoulder
local FAST = 28 -- metres per second: the view gets wider up to this speed
local HELP_TIME = 12000

local views = {}
local seated = {} -- [ped] = { place, seat, animation }: everybody who sits somewhere in this frame
local handsUp = {} -- [player] = 0 to 1
local own -- the ride of the local player: view, seat, camera, yaw, pitch

---- Where everything is

function RideView.add(id, view)
	view.id, view.ride = id, Park.RIDES[id]
	view.state = { phase = "open", riders = {}, isOpen = true }
	view.start, view.sounds, view.lamps, view.distance = getTickCount(), {}, {}, view.distance or RIDE_DISTANCE
	views[id] = view
	return view
end

local function getProgress(view, length)
	return math.max(0, math.min(1, (getTickCount() - view.start) / length))
end

-- 1 = the bars are open, 0 = closed
function RideView.getOpenness(view)
	local phase, times = view.state.phase, view.ride.times
	if phase == "closing" then
		return 1 - math.min(1, getProgress(view, times.closing) * 2.5)
	elseif phase == "riding" then
		return 0
	elseif phase == "opening" then
		return math.min(1, getProgress(view, times.opening) * 2)
	end
	return 1
end

function RideView.getBarAngle(view)
	return BAR_OPEN * RideView.getOpenness(view)
end

local function getTime(view)
	if view.getTime then
		return view.getTime(view)
	end
	return view.state.phase == "riding" and getTickCount() - view.start or 0
end

local function getSeat(view, seat, time)
	return view.ride.getSeat(seat, time, view.state.variation)
end

-- How fast somebody on this seat moves, in metres per second
local function getSpeed(view, seat, time)
	if view.getSpeed then
		return view.getSpeed(view, seat)
	elseif view.state.phase ~= "riding" then
		return 0
	end
	local x1, y1, z1 = Park.toWorld(getSeat(view, seat, time - 50))
	local x2, y2, z2 = Park.toWorld(getSeat(view, seat, time + 50))
	return getDistanceBetweenPoints3D(x1, y1, z1, x2, y2, z2) * 10
end

-- The rotation of an object that looks along front, with up above it
local function getRotation(rightX, rightY, rightZ, frontX, frontY, frontZ, upZ)
	local level = math.sqrt(frontX * frontX + frontY * frontY)
	if level < 0.0005 then -- straight up or down
		return frontZ > 0 and 90 or 270, 0, math.deg(math.atan2(rightY, rightX))
	end
	return math.deg(math.asin(math.max(-1, math.min(1, frontZ)))), math.deg(math.atan2(-rightZ, upZ)), math.deg(math.atan2(-frontX, frontY))
end

-- Puts an object at (right, front, up) in a place, and turns it around its right axis (radians)
function RideView.placeObject(object, place, right, front, up, angle)
	local rightX, rightY, rightZ, frontX, frontY, frontZ, upX, upY, upZ = unpack(place, 4)
	setElementPosition(object, Park.toWorld(place, right or 0, front or 0, up or 0))
	if angle and angle ~= 0 then
		local cosine, sine = math.cos(angle), math.sin(angle)
		frontX, frontY, frontZ, upZ = frontX * cosine + upX * sine, frontY * cosine + upY * sine, frontZ * cosine + upZ * sine, upZ * cosine - frontZ * sine
	end
	setElementRotation(object, getRotation(rightX, rightY, rightZ, frontX, frontY, frontZ, upZ))
end

-- An object of a ride: it moves, so nobody can stand on it or bump into it. loaded = the models that are there already
function RideView.createObject(file, place, loaded)
	loaded[file] = loaded[file] or Park.loadModel(file)
	local object = loaded[file] and createObject(loaded[file], place[1], place[2], place[3])
	if object then
		setElementCollisionsEnabled(object, false)
		setObjectBreakable(object, false)
	end
	return object
end

function RideView.load()
	for _, id in ipairs(Park.RIDE_ORDER) do
		local view = views[id]
		view.isLoaded = view.load(view) ~= false
		view.isPlaced = false
		coroutine.yield()
	end
end

local function placeRiders(view, time)
	local extra = view.getExtraRiders and view.getExtraRiders(view)
	for _, riders in ipairs({ view.state.riders, extra or {} }) do
		for seat, ped in pairs(riders) do
			if isElement(ped) and isElementStreamedIn(ped) and not isPedDead(ped) then
				local place, right, front, up = getSeat(view, seat, time)
				local x, y, z = Park.toWorld(place, right, front, up)
				setElementMatrix(ped, { { place[4], place[5], place[6], 0 }, { place[7], place[8], place[9], 0 }, { place[10], place[11], place[12], 0 }, { x, y, z, 1 } })
				seated[ped] = { place, seat, Park.getPose(view.ride, seat).animation }
			end
		end
	end
end

---- The camera of a rider

local screenWidth, screenHeight = guiGetScreenSize()
local MOUSE_SENSITIVITY = 0.0022
local CAMERAS = 3 -- the own eyes, the own face, from outside
local FAR = 50

-- The roll for setCameraMatrix: how much "up" is tilted to the side of a straight camera
local function getRoll(frontX, frontY, frontZ, upX, upY, upZ)
	local length = math.sqrt(frontX * frontX + frontY * frontY)
	if length < 0.0005 then
		return own.roll or 0
	end
	local rightX, rightY = frontY / length, -frontX / length
	local straightX, straightY, straightZ = rightY * frontZ, -rightX * frontZ, rightX * frontY - rightY * frontX
	return math.deg(math.atan2(-(upX * rightX + upY * rightY), upX * straightX + upY * straightY + upZ * straightZ))
end

local function look(x, y, z, frontX, frontY, frontZ, upX, upY, upZ, width)
	own.roll = getRoll(frontX, frontY, frontZ, upX, upY, upZ)
	setCameraMatrix(x, y, z, x + frontX * FAR, y + frontY * FAR, z + frontZ * FAR, own.roll, width)
end

local function placeCamera(time, speed)
	local view, pose = own.view, Park.getPose(own.view.ride, own.seat)
	local place, right, front, up = getSeat(view, own.seat, time)
	local function at(point, shakeRight, shakeUp)
		return Park.toWorld(place, right + point[1] + (shakeRight or 0), front + point[2], up + point[3] + (shakeUp or 0))
	end
	if own.camera == 1 then
		local fast = math.min(1, speed / FAST) ^ 2
		local tick, shake = getTickCount(), 0.012 * fast
		local x, y, z = at(pose.eyes, math.sin(tick * 0.071) * shake, math.sin(tick * 0.093) * shake)
		-- the view of the eyes, turned from the front of the seat
		local function turn(a, b, c)
			return place[4] * a + place[7] * b + place[10] * c, place[5] * a + place[8] * b + place[11] * c, place[6] * a + place[9] * b + place[12] * c
		end
		local frontX, frontY, frontZ = turn(math.cos(own.pitch) * math.sin(own.yaw), math.cos(own.pitch) * math.cos(own.yaw), math.sin(own.pitch))
		local upX, upY, upZ = turn(-math.sin(own.pitch) * math.sin(own.yaw), -math.sin(own.pitch) * math.cos(own.yaw), math.cos(own.pitch))
		look(x, y, z, frontX, frontY, frontZ, upX, upY, upZ, 76 + 20 * fast)
	elseif own.camera == 2 then
		local x, y, z = at(pose.camera)
		local toX, toY, toZ = at(pose.face)
		local length = getDistanceBetweenPoints3D(x, y, z, toX, toY, toZ)
		look(x, y, z, (toX - x) / length, (toY - y) / length, (toZ - z) / length, place[10], place[11], place[12], 80)
	else
		local x, y, z, distance, heading = view.getOutside(view, own.seat, time)
		local pitch, yaw = math.max(-1.1, math.min(1.2, own.pitch - 0.17)), own.yaw + heading
		local frontX, frontY, frontZ = math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)
		local cameraX, cameraY, cameraZ = x - frontX * distance, y - frontY * distance, z - frontZ * distance
		if view.limitCamera then
			cameraX, cameraY, cameraZ = view.limitCamera(cameraX, cameraY, cameraZ)
			local length = math.max(0.1, getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ))
			frontX, frontY, frontZ = (x - cameraX) / length, (y - cameraY) / length, (z - cameraZ) / length
		end
		look(cameraX, cameraY, cameraZ, frontX, frontY, frontZ, 0, 0, 1, 75)
	end
end

local function onMouseMove(_, _, x, y)
	if isCursorShowing() or isMTAWindowActive() then
		own.skipFrames = 5
	elseif own.skipFrames > 0 then -- the view jumps in the first frames after a cursor was shown
		own.skipFrames = own.skipFrames - 1
	else
		own.yaw = own.yaw + (x - screenWidth / 2) * MOUSE_SENSITIVITY
		if own.camera == 1 then
			own.yaw = math.max(-2.3, math.min(2.3, own.yaw))
		end
		own.pitch = math.max(-1, math.min(1.2, own.pitch - (y - screenHeight / 2) * MOUSE_SENSITIVITY))
	end
end

---- Hands up: both arms are turned around the shoulders

local function turnVector(x, y, z, axisX, axisY, axisZ, cosine, sine)
	local along = (axisX * x + axisY * y + axisZ * z) * (1 - cosine)
	return x * cosine + (axisY * z - axisZ * y) * sine + axisX * along,
		y * cosine + (axisZ * x - axisX * z) * sine + axisY * along,
		z * cosine + (axisX * y - axisY * x) * sine + axisZ * along
end

local function raiseArms(player, place, angle)
	local axisX, axisY, axisZ = place[4], place[5], place[6]
	local cosine, sine = math.cos(angle), math.sin(angle)
	for _, bones in ipairs(ARMS) do
		local shoulder = getElementBoneMatrix(player, bones[1])
		shoulder = shoulder and { unpack(shoulder[4]) }
		for _, bone in ipairs(bones) do
			local matrix = shoulder and getElementBoneMatrix(player, bone)
			if matrix then
				for row = 1, 3 do
					matrix[row][1], matrix[row][2], matrix[row][3] = turnVector(matrix[row][1], matrix[row][2], matrix[row][3], axisX, axisY, axisZ, cosine, sine)
				end
				local x, y, z = turnVector(matrix[4][1] - shoulder[1], matrix[4][2] - shoulder[2], matrix[4][3] - shoulder[3], axisX, axisY, axisZ, cosine, sine)
				matrix[4][1], matrix[4][2], matrix[4][3] = shoulder[1] + x, shoulder[2] + y, shoulder[3] + z
				setElementBoneMatrix(player, bone, matrix)
			end
		end
	end
end

local lastTick = getTickCount()

addEventHandler("onClientPedsProcessed", root, function()
	local step = (getTickCount() - lastTick) / HANDS_TIME
	lastTick = getTickCount()
	for player, sitting in pairs(seated) do
		if isElement(player) and isElementStreamedIn(player) then
			local height = handsUp[player] or 0
			height = getElementData(player, "park:hands") and math.min(1, height + step) or math.max(0, height - step)
			handsUp[player] = height > 0 and height or nil
			if height > 0 then
				raiseArms(player, sitting[1], HANDS_TURN * height * (2 - height) + math.sin(getTickCount() * 0.006 + sitting[2]) * 0.08 * height)
			end
		end
	end
	for player in pairs(handsUp) do
		if not seated[player] then
			handsUp[player] = nil
		end
	end
end)

---- Sounds and lights

function RideView.playOnce(name, x, y, z, volume, speed)
	local sound = playSound3D("park/sounds/" .. name .. ".wav", x, y, z)
	if sound then
		setSoundVolume(sound, volume or 0.7)
		setSoundMaxDistance(sound, 60)
		if speed then
			setSoundSpeed(sound, speed)
		end
	end
	return sound
end

local function playAtSeat(view, name, volume)
	local x, y, z = Park.toWorld(getSeat(view, 1, getTime(view)))
	RideView.playOnce(name, x, y, z, volume)
end

local function updateLoops(view, time)
	for index, loop in ipairs(view.loops or {}) do
		local isPlaying = view.isShown and (view.state.phase == "riding" or view.isAlwaysMoving) and (not loop.isOwn or own ~= nil and own.view == view)
		local sound = view.sounds[index]
		if isPlaying then
			local volume, speed, x, y, z = loop.get(view, time)
			if not sound then
				local file = "park/sounds/" .. loop.name .. ".wav"
				if loop.isOwn then
					sound = playSound(file, true)
				else
					sound = playSound3D(file, x, y, z, true)
					if sound then
						setSoundMinDistance(sound, loop.near or 9)
						setSoundMaxDistance(sound, loop.distance)
					end
				end
				view.sounds[index] = sound or nil
			end
			if sound then
				setSoundVolume(sound, math.max(0, math.min(1, volume)))
				setSoundSpeed(sound, speed or 1)
				if x and not loop.isOwn then
					setElementPosition(sound, x, y, z)
				end
			end
		elseif sound then
			stopSound(sound)
			view.sounds[index] = nil
		end
	end
end

-- At night the rides light up the people around them.
local function updateLights(view, time)
	local isLit = view.isShown and view.cameraDistance < (view.lightDistance or 130) and Park.isNight()
	for index, light in ipairs(view.lights or {}) do
		if isLit and not view.lamps[index] then
			view.lamps[index] = light.size and createMarker(0, 0, 0, "corona", light.size, light[2], light[3], light[4], 130)
				or createLight(0, 0, 0, 0, light[1], light[2], light[3], light[4])
		elseif not isLit and view.lamps[index] then
			destroyElement(view.lamps[index])
			view.lamps[index] = nil
		end
		if view.lamps[index] then
			setElementPosition(view.lamps[index], light.get(view, time))
		end
	end
end

---- Every frame

local function update()
	local x, y, z = getCameraMatrix()
	local isInPark = getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0
	seated = {}
	for _, view in pairs(views) do
		view.cameraDistance = getDistanceBetweenPoints3D(x, y, z, unpack(view.center))
		view.isShown = view.isLoaded and (own ~= nil and own.view == view or isInPark and view.cameraDistance < view.distance)
		local time
		if view.isShown then
			if view.onFrame then
				view.onFrame(view, getTime(view))
			end
			time = getTime(view)
			if view.state.phase ~= "open" and view.state.phase ~= "boarding" or view.isAlwaysMoving or not view.isPlaced then
				view.place(view, time)
				view.isPlaced = true
			end
			placeRiders(view, time)
		end
		updateLoops(view, time)
		updateLights(view, time)
	end
	if own and own.view.isLoaded then
		local time = getTime(own.view)
		own.speed = getSpeed(own.view, own.seat, time)
		placeCamera(time, own.speed)
	end
end
addEventHandler("onClientPreRender", root, update)

-- Something else may have stopped the animation, for example /stopanim
setTimer(function()
	for ped, sitting in pairs(seated) do
		if isElement(ped) and not isPedDead(ped) then
			local _, name = getPedAnimation(ped)
			if not name or name:lower() ~= sitting[3][2] then
				setPedAnimation(ped, sitting[3][1], sitting[3][2], -1, true, false, false, false)
			end
		end
	end
	if own and (getElementInterior(localPlayer) ~= 0 or getElementDimension(localPlayer) ~= 0) then
		triggerServerEvent("park:gone", resourceRoot)
	end
end, 500, 0)

---- The ride of the local player

function RideView.isRiding()
	return own ~= nil
end

-- The view and the seat of the local player
function RideView.getOwn()
	if own then
		return own.view, own.seat
	end
end

local function canGetUp()
	if own.view.canGetUp then
		return own.view.canGetUp(own.view, own.seat)
	end
	return own.view.state.phase == "boarding"
end

local function onKey(key, isPressed)
	if isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() then
		return
	end
	if key == "space" and not (own.view.isDriver and own.view.isDriver(own.seat)) then
		triggerServerEvent("park:hands", resourceRoot, isPressed)
	elseif isPressed and key == "v" then
		cancelEvent()
		own.camera = own.camera % CAMERAS + 1
		own.yaw, own.pitch, own.roll = 0, -0.08, nil
	elseif isPressed and key == "e" and canGetUp() then
		triggerServerEvent("park:getup", resourceRoot)
	end
end

local function drawText(text, y, scale, color)
	dxDrawText(text, 1, y + 1, screenWidth + 1, y + 1, tocolor(0, 0, 0, 220), scale, "default-bold", "center")
	dxDrawText(text, 0, y, screenWidth, y, color or tocolor(255, 255, 255, 235), scale, "default-bold", "center")
end

local function drawHelp()
	local view, y = own.view, screenHeight * 0.9
	local state = view.state
	local status = view.getStatus and view.getStatus(view, getTime(view), own.speed or 0, own.seat)
	if state.phase == "boarding" then
		drawText(isElement(state.worker) and "Waiting for the ride operator" or "The ride starts in " .. math.max(0, math.ceil((view.ends - getTickCount()) / 1000)) .. " s", y - 26, 1.4, tocolor(77, 255, 154, 240))
	elseif status then
		drawText(status, y - 26, 1.4, tocolor(40, 232, 255, 230))
	end
	if canGetUp() then
		drawText("E  get off      V  change the view", y, 1.1)
	elseif getTickCount() - own.since < HELP_TIME or state.phase == "riding" and getTickCount() - view.start < HELP_TIME then
		drawText(view.help and view.help(view, own.seat) or "Hold SPACE  hands up      V  change the view", y, 1.1)
	end
end

local function stopRiding()
	if not own then
		return
	end
	own = nil
	removeEventHandler("onClientCursorMove", root, onMouseMove)
	removeEventHandler("onClientKey", root, onKey)
	removeEventHandler("onClientRender", root, drawHelp)
	toggleAllControls(true, true, false)
	setCameraTarget(localPlayer)
end

local lastCamera = 1

local function startRiding(view, seat)
	own = { view = view, seat = seat, camera = lastCamera, yaw = 0, pitch = -0.08, skipFrames = 5, since = getTickCount() }
	addEventHandler("onClientCursorMove", root, onMouseMove)
	addEventHandler("onClientKey", root, onKey)
	addEventHandler("onClientRender", root, drawHelp)
	toggleAllControls(false, true, false)
end

addEvent("park:stand", true)
addEventHandler("park:stand", resourceRoot, function(x, y, z, rotation)
	lastCamera = own and own.camera or 1
	stopRiding()
	setElementPosition(localPlayer, x, y, z)
	setElementRotation(localPlayer, 0, 0, rotation, "default", true)
end)

addEvent("park:ride", true)
addEventHandler("park:ride", resourceRoot, function(id, new)
	local view = views[id]
	local isNewPhase = new.phase ~= view.state.phase
	view.state = new
	view.start = getTickCount() - new.elapsed
	view.ends = new.left and getTickCount() + new.left
	local seat
	for number, player in pairs(new.riders) do
		if player == localPlayer then
			seat = number
		end
	end
	if seat and not own then
		startRiding(view, seat)
	elseif own and own.view == view and not seat then
		stopRiding()
	end
	if view.onState then
		view.onState(view, isNewPhase)
	end
	if isNewPhase then
		view.isPlaced = false
		if view.isShown then
			if view.hasBars and (new.phase == "closing" or new.phase == "opening") then
				playAtSeat(view, "clack")
			elseif new.phase == "riding" and new.elapsed < 2000 then
				playAtSeat(view, "bell")
			end
		end
	end
end)

-- Riders can't be hurt, or they would fall out of the ride.
addEventHandler("onClientPlayerDamage", localPlayer, function()
	if own then
		cancelEvent()
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	triggerServerEvent("park:hello", resourceRoot)
end)

addEventHandler("onClientResourceStop", resourceRoot, stopRiding)

---- What a player can do at a ride

local function getSeatPrompt(view, x, y, z)
	local state, ride = view.state, view.ride
	if not view.isLoaded or state.worker == localPlayer or not ride.isAt(x, y, z) or not view.canSit and state.phase ~= "open" and state.phase ~= "boarding" then
		return
	end
	local time, best, nearest, seatX, seatY, seatZ = getTime(view)
	for seat = 1, ride.seats do
		if not state.riders[seat] and (not view.canSit or view.canSit(view, seat)) then
			local placeX, placeY, placeZ = Park.toWorld(getSeat(view, seat, time))
			local distance = getDistanceBetweenPoints2D(x, y, placeX, placeY)
			if distance < ride.reach and (not best or distance < nearest) then
				best, nearest, seatX, seatY, seatZ = seat, distance, placeX, placeY, placeZ
			end
		end
	end
	if not best then
		return
	end
	local admission = Park.getOwnAdmission(ride.id)
	local text = not state.isOpen and "The ride is closed" or admission == "pass" and "Sit down with your day pass" or admission and "Sit down with your ticket"
		or "You need a ticket for the " .. ride.name
	return { seatX, seatY, seatZ + 0.4, radius = ride.reach + 1.5, text = text, action = function()
		triggerServerEvent("park:sit", resourceRoot, ride.id, best)
	end }
end

local function getDeskPrompt(view)
	local state, ride = view.state, view.ride
	local text
	if not isElement(state.worker) then
		text = "Run the " .. ride.name
	elseif state.worker ~= localPlayer then
		return
	elseif view.getDeskText then
		text = view.getDeskText(view)
	elseif state.phase == "open" or state.phase == "boarding" then
		local count = 0
		for _ in pairs(state.riders) do
			count = count + 1
		end
		text = count == 0 and "Start a test ride (nobody on board)" or "Start the ride (" .. count .. " of " .. ride.seats .. " seats taken)"
	end
	local angle = math.rad(ride.operator[3])
	return text and { ride.desk[1] - math.sin(angle) * 0.9, ride.desk[2] + math.cos(angle) * 0.9, ride.desk[3] + 0.3, radius = 2.4, text = text, action = function()
		triggerServerEvent("park:desk", resourceRoot, ride.id)
	end }
end

ParkPrompt.add(function(x, y, z)
	for _, view in pairs(views) do
		local prompt = getSeatPrompt(view, x, y, z)
		if prompt then
			return prompt
		end
	end
end)

ParkPrompt.add(function(x, y)
	if not getElementData(localPlayer, "park:worker") then
		return
	end
	for _, view in pairs(views) do
		if getDistanceBetweenPoints2D(x, y, view.ride.desk[1], view.ride.desk[2]) < 5 then
			return getDeskPrompt(view)
		end
	end
end)
