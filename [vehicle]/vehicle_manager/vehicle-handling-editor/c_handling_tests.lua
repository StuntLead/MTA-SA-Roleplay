--[[
	The car drives itself on the runway of the Los Santos airport, and this file measures how it performs.

	A test is a normal function that runs as a coroutine: waitFrame() pauses it until the next frame. It gets the
	functions of this file as Track.measureAcceleration(), Track.measureBraking() and so on.
]]

HandlingTests = {}
Track = {}

-- The runway is flat tarmac without anything on it from START_X to END_X. The car drives east.
local START_X, END_X = 1428.7, 2060
local STRAIGHT_Y = -2593.3
local CORNER_X, CORNER_Y = 1590, -2630 -- the corner to the left needs up to 40 metres next to it
local GROUND_Z = 12.55
local HEADING = 270

local CORNER_SPEED = 80 -- km/h
local STOP_KEY = "backspace"
local CONTROLS = { "accelerate", "brake_reverse", "vehicle_left", "vehicle_right", "handbrake" }

local run -- the running test

function HandlingTests.isRunning()
	return run ~= nil
end

-- Returns why the car can't drive itself, or nil if it can.
function HandlingTests.getProblem(vehicle)
	local vehicleType = getVehicleType(vehicle)
	if getElementData(vehicle, "isTestDriveCar") ~= localPlayer then
		return "The car can only drive itself in a test drive: /vehlib, choose the vehicle, Handling."
	elseif vehicleType ~= "Automobile" and vehicleType ~= "Monster Truck" then
		return "Only cars and trucks can drive themselves. The other tabs work for this vehicle too."
	elseif getElementData(vehicle, "handbrake") == 1 then
		return "Release the handbrake first (G)."
	end
end

---- Helpers for the tests

local function waitFrame()
	return coroutine.yield()
end

local function wait(seconds)
	while seconds > 0 do
		seconds = seconds - waitFrame()
	end
end

-- Presses only the given controls.
local function press(...)
	run.pressed = {}
	for _, control in ipairs({ ... }) do
		run.pressed[control] = true
	end
end

local function fail(reason)
	error({ reason = reason }, 0)
end

-- In km/h, the same as the speedometer.
local function getSpeed()
	local x, y, z = getElementVelocity(run.vehicle)
	return math.sqrt(x * x + y * y + z * z) * 180
end

local function getForward()
	local _, _, rz = getElementRotation(run.vehicle)
	return -math.sin(math.rad(rz)), math.cos(math.rad(rz))
end

local function setSpeed(speed)
	local x, y = getForward()
	setElementAngularVelocity(run.vehicle, 0, 0, 0)
	setElementVelocity(run.vehicle, x * speed / 180, y * speed / 180, 0)
end

-- Short taps on the steering keys, so that the car stays in the middle of the runway.
local function keepStraight()
	local _, y = getElementPosition(run.vehicle)
	local _, _, rz = getElementRotation(run.vehicle)
	local offset = math.max(-5, math.min(5, (y - STRAIGHT_Y) * 0.6))
	local error = (rz - HEADING + 180) % 360 - 180 + offset
	run.pressed.vehicle_right = error > 0.7
	run.pressed.vehicle_left = error < -0.7
end

-- Puts the car on the runway, standing still. It is frozen first: realism throws the driver out of a car that loses
-- its speed at once, unless it is frozen.
local function place(x, y)
	press()
	setElementFrozen(run.vehicle, true)
	setElementPosition(run.vehicle, x, y, GROUND_Z + getElementDistanceFromCentreOfMassToBaseOfModel(run.vehicle) + 0.4)
	setElementRotation(run.vehicle, 0, 0, HEADING)
	wait(0.3)

	local waited = 0
	while math.abs(getGroundPosition(x, y, GROUND_Z + 3) - GROUND_Z) > 0.5 do
		waited = waited + waitFrame()
		if waited > 8 then
			fail("The runway didn't load. Try again.")
		end
	end
	setElementFrozen(run.vehicle, false)

	-- The engine has to idle for a moment, or the start would be different every time.
	local still = 0
	waited = 0
	while still < 0.8 and waited < 4 do
		local seconds = waitFrame()
		waited = waited + seconds
		still = (isVehicleOnGround(run.vehicle) and getSpeed() < 1) and still + seconds or 0
	end
end

local function getRemainingRunway()
	return END_X - getElementPosition(run.vehicle)
end

---- The tests

-- What the test is doing, for the text on the screen.
function Track.setStep(text)
	run.step = text
end

function Track.setTitle(text)
	run.title = text
end

-- Changes the handling for the test only. Nobody else gets it.
function Track.setHandling(values)
	Handling.write(run.vehicle, values)
end

-- Seconds from standing still to 100 km/h. For a car that doesn't get there it is an estimate, and the second result is true.
function Track.measureAcceleration()
	Track.setStep("0 to 100 km/h")
	place(START_X, STRAIGHT_Y)
	press("accelerate")

	local time, speed = 0, 0
	while true do
		local seconds = waitFrame()
		local lastSpeed = speed
		speed = getSpeed()
		time = time + seconds
		if speed >= 100 then
			return time - seconds * (speed - 100) / (speed - lastSpeed)
		elseif time > 60 or getRemainingRunway() < 0 then
			if speed < 5 then
				fail("The car doesn't move. Is something blocking it?")
			end
			return time * 100 / speed, true
		end
		keepStraight()
	end
end

-- Metres from 100 km/h to standing still.
function Track.measureBraking()
	Track.setStep("Braking from 100 km/h")
	if getSpeed() < 100 or getRemainingRunway() < 250 then
		place(START_X, STRAIGHT_Y)
	end
	press("accelerate")
	if getSpeed() < 106 then
		setSpeed(106)
	end
	local settle = 0.4
	while settle > 0 do
		settle = settle - waitFrame()
		run.pressed.accelerate = settle > 0.1 -- wheels that still spin would lock too early
		keepStraight()
	end
	if getSpeed() < 102 then
		setSpeed(103) -- a weak car has already lost speed again
	end

	press("brake_reverse")
	local distance, time, speed = 0, 0, getSpeed()
	while speed > 2 and time < 30 and getRemainingRunway() > 0 do
		local seconds = waitFrame()
		local lastSpeed = speed
		speed = getSpeed()
		time = time + seconds
		if speed < 100 then
			local part = lastSpeed > 100 and (100 - speed) / (lastSpeed - speed) or 1
			distance = distance + (math.min(lastSpeed, 100) + speed) / 2 / 3.6 * seconds * part
		end
		keepStraight()
	end
	press()
	if speed > 2 then
		-- Too weak to stop before the end of the runway. The braking power is the same all the way down.
		return distance / (1 - (speed / 100) ^ 2)
	end
	return distance
end

-- How hard the car can turn, in g: the sideways force compared to its weight.
function Track.measureGrip()
	Track.setStep("Cornering at " .. CORNER_SPEED .. " km/h")
	place(CORNER_X, CORNER_Y)
	press("accelerate")
	setSpeed(CORNER_SPEED)
	wait(0.3)
	setSpeed(CORNER_SPEED)
	press("vehicle_left")
	-- Cars in this game slow down a lot without gas, so it is pressed whenever the car gets too slow.
	local function keepSpeed()
		run.pressed.accelerate = getSpeed() < CORNER_SPEED
	end
	local settle = 0.7 -- the steering needs a moment
	while settle > 0 do
		settle = settle - waitFrame()
		keepSpeed()
	end

	local time, turned, travelled = 0, 0, 0
	local x, y = getElementVelocity(run.vehicle)
	local direction = math.atan2(y, x)
	while time < 1 do
		local seconds = waitFrame()
		x, y = getElementVelocity(run.vehicle)
		local newDirection = math.atan2(y, x)
		turned = turned + (newDirection - direction + math.pi) % (2 * math.pi) - math.pi
		direction = newDirection
		travelled = travelled + getSpeed() / 3.6 * seconds
		time = time + seconds
		keepSpeed()
	end
	press("brake_reverse")
	return math.max(0.01, travelled / time * turned / time / 9.81)
end

-- The highest speed on a flat road in km/h. Reaching it can take a minute, so the car gets a speed at once and this
-- looks if it still becomes faster there. That is repeated until the speed is known to about 1 km/h.
function Track.measureTopSpeed(expected)
	Track.setStep("Top speed")
	place(START_X, STRAIGHT_Y)

	local slower, faster -- it can go faster than the first one, and not as fast as the second one
	local speed, step = expected, 0.03
	for _ = 1, 20 do
		if getRemainingRunway() < speed / 3.6 * 1.5 then
			place(START_X, STRAIGHT_Y)
		end
		press("accelerate")
		setSpeed(speed)
		local settle = 0.5
		while settle > 0 do
			settle = settle - waitFrame()
			keepStraight()
		end

		local from, time, sum = getSpeed(), 0, 0
		while time < 0.6 do
			local seconds = waitFrame()
			time = time + seconds
			sum = sum + getSpeed() * seconds
			keepStraight()
		end
		local gain = (getSpeed() - from) / time
		local average = sum / time
		if math.abs(gain) < 0.4 then
			return average
		elseif gain > 0 then
			slower = math.max(slower or 0, average)
		else
			faster = math.min(faster or math.huge, average)
		end

		if slower and faster then
			if faster - slower < 1.5 then
				return (slower + faster) / 2
			end
			speed = (slower + faster) / 2
		else
			speed = slower and average * (1 + step) or math.max(average - 40, average * (1 - step)) -- realism takes a bigger drop for a crash
			step = step * 2
		end
	end
	return speed
end

---- Running

local function applyControls()
	for _, control in ipairs(CONTROLS) do
		setPedControlState(localPlayer, control, run.pressed[control] == true)
	end
end

local function drawStatus()
	local screenWidth = guiGetScreenSize()
	local width, height = 420, 78 + #run.lines * 18
	local x, y = (screenWidth - width) / 2, 120
	dxDrawRectangle(x, y, width, height, tocolor(0, 0, 0, 180))
	dxDrawText(run.title, x, y + 8, x + width, y + 26, tocolor(255, 194, 14), 1.2, "default-bold", "center")
	dxDrawText(("%s   (%d km/h)"):format(run.step, getSpeed()), x, y + 32, x + width, y + 48, tocolor(255, 255, 255), 1, "default-bold", "center")
	for index, line in ipairs(run.lines) do
		dxDrawText(line, x, y + 36 + index * 18, x + width, y + 54 + index * 18, tocolor(200, 200, 200), 1, "default", "center")
	end
	dxDrawText("Backspace: stop", x, y + height - 22, x + width, y + height - 4, tocolor(255, 120, 120), 1, "default", "center")
end

-- The lines under the step on the screen.
function Track.setLines(lines)
	run.lines = lines
end

local onFrame

local function finish(reason, result)
	local finished = run
	removeEventHandler("onClientPreRender", root, onFrame)
	removeEventHandler("onClientRender", root, drawStatus)
	unbindKey(STOP_KEY, "down", HandlingTests.stop)
	run.pressed = {}
	applyControls()
	if isElement(run.vehicle) then
		setElementFrozen(run.vehicle, false)
	end
	run = nil
	finished.whenDone(reason, result)
end

function HandlingTests.stop()
	if run then
		finish("Stopped.")
	end
end

local function getInterruption()
	local vehicle = run.vehicle
	if not isElement(vehicle) or getPedOccupiedVehicle(localPlayer) ~= vehicle or getPedOccupiedVehicleSeat(localPlayer) ~= 0 then
		return "Stopped, because you are not driving anymore."
	elseif isElementInWater(vehicle) or getElementHealth(vehicle) < 350 then
		return "Stopped, because the car is damaged. End the test drive and start a new one."
	elseif isCursorShowing() and run.time > 0.5 then
		return "Stopped, because the mouse was shown. The car can't be controlled then."
	elseif run.isStarted and not getVehicleEngineState(vehicle) then
		return "Stopped, because the engine is off."
	end
end

onFrame = function(milliseconds)
	run.time = run.time + milliseconds / 1000
	local reason = getInterruption()
	if reason then
		return finish(reason)
	end

	local isFine, result = coroutine.resume(run.thread, milliseconds / 1000)
	if not isFine then
		if type(result) == "table" then
			return finish(result.reason)
		end
		outputDebugString("Handling test: " .. tostring(result), 1)
		return finish("Something went wrong in the test. The message is in /debugscript 3.")
	elseif coroutine.status(run.thread) == "dead" then
		return finish(nil, result)
	end
	applyControls()
end

local function startEngine()
	if getVehicleEngineState(run.vehicle) then
		return
	end
	Track.setStep("Starting the engine")
	triggerEvent("vehicle:toggleEngine", localPlayer)
	local waited = 0
	while not getVehicleEngineState(run.vehicle) or not isControlEnabled("accelerate") do
		waited = waited + waitFrame()
		if waited > 4 then
			fail("The engine didn't start. Start it with J and try again.")
		end
	end
end

-- Runs test() while the car drives itself. whenDone gets a reason if it was stopped, and else what the test returned.
function HandlingTests.start(vehicle, title, test, whenDone)
	run = { vehicle = vehicle, title = title, step = "", lines = {}, time = 0, pressed = {}, whenDone = whenDone }
	run.thread = coroutine.create(function()
		startEngine()
		run.isStarted = true
		local result = test()
		place(START_X, STRAIGHT_Y)
		return result
	end)
	addEventHandler("onClientPreRender", root, onFrame)
	addEventHandler("onClientRender", root, drawStatus)
	bindKey(STOP_KEY, "down", HandlingTests.stop)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	if run then
		run.pressed = {}
		applyControls()
	end
end)
