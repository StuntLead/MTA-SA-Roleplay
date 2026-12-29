--[[
	Throwing: where to stand, the aim with the mouse, the curve, the swing with three clicks, and the camera that follows the ball.

	own.mode: "aim", "swing" (the bar is running), "sent" (waits for the server) or "watch" (the throw is shown)
]]

BowlingPlay = {
	PERFECT = 0.018, WORST = 0.12, -- how far from the line the third click can be
}

local TURN_SPEED = 0.00012 -- radians for a pixel of the mouse
local STEP_SPEED = 0.35 -- metres in a second with A and D
local FINE = 0.25 -- of both with Shift
local CURVE_STEP = 0.1 -- of the mouse wheel
local RISE_TIME, FALL_TIME = 1300, 900 -- of the bar, in milliseconds
local PERFECT, WORST = BowlingPlay.PERFECT, BowlingPlay.WORST
local MIN_POWER = 0.03
local ANSWER_TIME = 3000
local START = -3 -- where the player waits, metres from the foul line
local BALL_SIDE = 0.18 -- the ball is on the right of the player
local FIELD_OF_VIEW = 55
local LAST_CAMERA = 14.5 -- it stops here in front of the pins
local LOOK_TIME = 900 -- the camera stays on the pins after they have fallen

local own

local function clamp(value, lowest, highest)
	return math.max(lowest, math.min(highest, value))
end

function BowlingPlay.isActive()
	return own ~= nil
end

function BowlingPlay.getInfo()
	return own
end

-- Seconds that are left for the throw, or nothing if there's no hurry
function BowlingPlay.getTimeLeft()
	local state = own and own.lane.shown
	if state and #state.players > 1 and own.mode ~= "watch" then
		return math.max(0, Bowling.THROW_TIME - (getTickCount() - (own.lane.shownTick or 0)) / 1000)
	end
end

---- The player and the camera

-- way: metres that the player has run
local function movePlayer(way)
	local sin, cos = math.sin(own.angle), math.cos(own.angle)
	local distance = START + way
	local x = own.x - BALL_SIDE * cos + sin * distance
	local worldX, worldY, worldZ = Bowling.toWorld(own.lane.number, x, distance * cos, 1)
	setElementPosition(localPlayer, worldX, worldY, worldZ, false)
	setElementRotation(localPlayer, 0, 0, -math.deg(own.angle) % 360, "default", true)
end

-- Returns x, y, z, lookX, lookY, lookZ on the lane, and how fast the camera goes there
local function getCamera()
	local shown = own.mode == "watch" and own.lane.play
	local x, y, z = nil, nil, nil
	if shown then
		x, y, z = BowlingView.getBall(shown)
	end
	if x then
		local cameraY = math.min(LAST_CAMERA, y - 3.4)
		local near = clamp((cameraY + 4) / 12, 0, 1)
		return x * 0.4, cameraY, 2.2 - 0.75 * near, x * (1 - near), math.min(18.8, y + 5), 0.15, 0.13
	elseif own.isLooking and own.mode == "aim" then
		return own.x * 0.4, LAST_CAMERA - 1.5, 1.9, 0, 18.7, 0, 0.16
	end
	return own.x * 0.6 + 0.62, -6.9, 2.5, own.x * 0.25, 9, 0.35, 0.2
end

local function moveCamera(timeSlice)
	local x, y, z, lookX, lookY, lookZ, speed = getCamera()
	local wanted = { x, y, z, lookX, lookY, lookZ }
	own.camera = own.camera or wanted
	local part = 1 - (1 - speed) ^ (timeSlice / 16.7)
	for index = 1, 6 do
		own.camera[index] = own.camera[index] + (wanted[index] - own.camera[index]) * part
	end
	local camera = own.camera
	local worldX, worldY, worldZ = Bowling.toWorld(own.lane.number, camera[1], camera[2], camera[3])
	local toX, toY, toZ = Bowling.toWorld(own.lane.number, camera[4], camera[5], camera[6])
	setCameraMatrix(worldX, worldY, worldZ, toX, toY, toZ, 0, FIELD_OF_VIEW)
end

---- Starting and stopping

local function beginThrow()
	own.mode, own.isLooking, own.power, own.side = "aim", false, nil, nil
	own.skipFrames = 5
	BowlingView.setPose(localPlayer, "stance", own.color)
	triggerServerEvent("bowling:pose", resourceRoot, true)
	movePlayer(0)
end

function BowlingPlay.start(lane)
	local state = lane.shown
	if own or not BowlingView.isTurn(lane) or isPedDead(localPlayer) or isPedInVehicle(localPlayer) then
		return
	end
	own = { lane = lane, x = 0, angle = 0, curve = 0, color = state.players[state.turn].color }
	toggleAllControls(false, true, false)
	setElementFrozen(localPlayer, true)
	beginThrow()
end

function BowlingPlay.stop()
	if not own then
		return
	end
	own = nil
	setElementFrozen(localPlayer, false)
	toggleAllControls(true)
	setCameraTarget(localPlayer)
	BowlingView.setPose(localPlayer, false)
	triggerServerEvent("bowling:pose", resourceRoot, false)
end

---- The swing

-- Where the mark on the bar is: 0 is the line of the throw, 1 the end
function BowlingPlay.getMark()
	if not own or own.mode ~= "swing" then
		return nil
	end
	local time = getTickCount() - own.since
	if own.power then
		return own.power - time / own.fallTime * own.power
	end
	return time < RISE_TIME and time / RISE_TIME or 2 - time / RISE_TIME
end

local function throw(mark)
	own.side = math.abs(mark) > PERFECT and clamp(mark / WORST, -1, 1) or 0
	own.mode, own.sentTick = "sent", getTickCount()
	triggerServerEvent("bowling:throw", resourceRoot, Bowling.packShot(own.x, own.angle, own.power, own.curve, own.side))
end

local function click()
	if own.mode == "aim" then
		own.mode, own.since, own.power, own.isLooking = "swing", getTickCount(), nil, false
	elseif own.mode == "swing" then
		local mark = BowlingPlay.getMark()
		if own.power then
			throw(mark)
		elseif mark >= MIN_POWER then
			own.power, own.since = math.min(1, mark), getTickCount()
			own.fallTime = math.max(450, own.power * FALL_TIME)
		end
	end
end

---- The mouse and the keys

addEventHandler("onClientCursorMove", root, function(_, _, x)
	if not own then
		return
	elseif isCursorShowing() or isMTAWindowActive() then
		own.skipFrames = 5
		return
	elseif own.skipFrames > 0 then
		own.skipFrames = own.skipFrames - 1
		return
	elseif own.mode ~= "aim" then
		return
	end
	local width = guiGetScreenSize()
	local fine = (getKeyState("lshift") or getKeyState("rshift")) and FINE or 1
	own.angle = clamp(own.angle + (x - width / 2) * TURN_SPEED * fine, -Bowling.MAX_ANGLE, Bowling.MAX_ANGLE)
	movePlayer(0)
end)

local function bend(step)
	if own.mode == "aim" then
		own.curve = clamp(math.floor((own.curve + step) * 10 + 0.5) / 10, -1, 1)
		playSoundFrontEnd(41)
	end
end

local keys = {
	mouse1 = function(isDown)
		if isDown then
			click()
		end
	end,
	mouse2 = function(isDown)
		own.isLooking = isDown and own.mode == "aim"
	end,
	mouse_wheel_up = function(isDown)
		if isDown then
			bend(CURVE_STEP)
		end
	end,
	mouse_wheel_down = function(isDown)
		if isDown then
			bend(-CURVE_STEP)
		end
	end,
	backspace = function(isDown)
		if not isDown then
			return
		elseif own.mode == "swing" and not own.power then
			own.mode = "aim"
		elseif own.mode == "aim" or own.mode == "watch" then
			BowlingPlay.stop()
		end
	end,
}

addEventHandler("onClientKey", root, function(key, isDown)
	if own and keys[key] and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive() then
		cancelEvent()
		keys[key](isDown)
	end
end)

addEventHandler("onClientPreRender", root, function(timeSlice)
	if not own then
		return
	end
	local now = getTickCount()
	local lane = own.lane
	if isPedDead(localPlayer) or not Hall.isInside(localPlayer) then
		BowlingPlay.stop()
		return
	end
	local shown = lane.play
	if own.mode ~= "watch" and shown and shown.player == localPlayer then -- the server has the throw
		own.mode = "watch"
	elseif own.mode ~= "watch" and not BowlingView.isTurn(lane) then -- too slow, or the game has ended
		BowlingPlay.stop()
		return
	end
	if own.mode == "aim" and not isCursorShowing() and not isChatBoxInputActive() then
		local step = (getKeyState("d") and 1 or 0) - (getKeyState("a") and 1 or 0)
		if step ~= 0 then
			local fine = (getKeyState("lshift") or getKeyState("rshift")) and FINE or 1
			own.x = clamp(own.x + step * STEP_SPEED * fine * timeSlice / 1000, -Bowling.MAX_OFFSET, Bowling.MAX_OFFSET)
			movePlayer(0)
		end
	elseif own.mode == "swing" then
		local mark = BowlingPlay.getMark()
		if own.power and mark <= -WORST then -- no third click at all
			throw(-WORST)
		elseif not own.power and mark <= 0 and now - own.since > 500 then
			own.mode = "aim"
		end
	elseif own.mode == "sent" and now - own.sentTick > ANSWER_TIME then
		own.mode = "aim"
	elseif own.mode == "watch" then
		if not shown then -- all is ready again
			if BowlingView.isTurn(lane) then
				beginThrow()
			else
				BowlingPlay.stop()
				return
			end
		else
			movePlayer(Bowling.getRunWay(now - shown.startTick))
			local over = (now - shown.startTick - Bowling.RUN_TIME) / 1000 - shown.result.time
			local state = shown.state
			local following = state.phase == "playing" and state.players[state.turn]
			if over * 1000 > LOOK_TIME and not (following and following.player == localPlayer) then
				BowlingPlay.stop()
				return
			end
		end
	end
	moveCamera(timeSlice)
end)

-- The way of a ball without a curve
addEventHandler("onClientRender", root, function()
	if not own or own.mode ~= "aim" and own.mode ~= "swing" then
		return
	end
	local sin, cos = math.sin(own.angle), math.cos(own.angle)
	local last = Bowling.FIRST_PIN
	local lastX, lastY = own.x, 0.1
	for step = 1, 36 do
		local distance = 0.1 + (last - 0.1) * step / 36
		local x, y = own.x + sin * distance, cos * distance
		if math.abs(x) > Bowling.HALF_WIDTH then
			break
		end
		if step % 2 == 1 then
			local fromX, fromY, fromZ = Bowling.toWorld(own.lane.number, lastX, lastY, 0.012)
			local toX, toY, toZ = Bowling.toWorld(own.lane.number, x, y, 0.012)
			local startX, startY = getScreenFromWorldPosition(fromX, fromY, fromZ, 0.3)
			local endX, endY = getScreenFromWorldPosition(toX, toY, toZ, 0.3)
			if startX and endX then
				dxDrawLine(startX, startY, endX, endY, tocolor(255, 255, 255, own.curve == 0 and 200 or 200 - 130 * step / 36), 2)
			end
		end
		lastX, lastY = x, y
	end
end)

for number, lane in ipairs(BowlingView.lanes) do
	ParkPrompt.add(function()
		if own or not BowlingView.isThere() or not BowlingView.isTurn(lane) then
			return nil
		end
		local x, y, z = Bowling.toWorld(number, 0, -2.6, 1.1)
		return { x, y, z, text = "Your turn: take a ball", radius = 3.4, action = function()
			BowlingPlay.start(lane)
		end }
	end, true)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	if own then
		own = nil
		setElementFrozen(localPlayer, false)
		toggleAllControls(true)
		setCameraTarget(localPlayer)
	end
end)
