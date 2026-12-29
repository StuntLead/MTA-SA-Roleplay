--[[
	Playing: the camera behind the cue ball, aiming with the mouse, pulling the cue back and putting the cue ball down.

	own.mode: "aim", "place" (the cue ball is in the hand) or "watch" (the balls are rolling)
]]

PoolPlay = {}

local TURN_SPEED, PITCH_SPEED = 0.0016, 0.0022 -- radians for a pixel of the mouse
local FINE = 0.15 -- of that with Shift
local PULL_PIXELS = 340 -- of the mouse for full power
local PULL_LENGTH = 0.34 -- metres of the cue for full power
local SPIN_SPEED = 1.1 -- of the arrow keys, for a second
local PLACE_SPEED = 0.0019 -- metres for a pixel
local MIN_POWER = 0.025
local STAND_BACK = 0.42 -- metres between the table and the player
local AIM_INTERVAL = 250 -- how often the others see where the cue points
local STRIKE_TIME = 90
local R = Pool.RADIUS

local own
local screenWidth, screenHeight = guiGetScreenSize()

local function getState()
	return own and own.view.state
end

local function clamp(value, lowest, highest)
	return math.max(lowest, math.min(highest, value))
end

function PoolPlay.isActive()
	return own ~= nil
end

function PoolPlay.isAiming(view)
	return own ~= nil and own.view == view and own.mode ~= "watch"
end

function PoolPlay.isPlacing(view)
	return own ~= nil and own.view == view and own.mode ~= "watch" and own.placed ~= nil
end

---- What the cue ball would hit

-- Returns { kind = "ball", "cushion" or "nothing", x, y = where the cue ball is then, number, toX, toY = the way of the ball, onX, onY = of the cue ball }
local function trace(view, x, y, angle)
	local directionX, directionY = math.cos(angle), math.sin(angle)
	local shortest, number = math.huge, nil
	for other, ball in pairs(view.balls) do
		if other ~= 0 then
			local toX, toY = ball.x - x, ball.y - y
			local along = toX * directionX + toY * directionY
			local aside = toX * toX + toY * toY - along * along
			if along > 0 and aside < 4 * R * R then
				local distance = along - math.sqrt(4 * R * R - aside)
				if distance < shortest then
					shortest, number = math.max(0, distance), other
				end
			end
		end
	end
	local toCushion = math.min(directionX ~= 0 and ((directionX > 0 and Pool.HALF_LENGTH - R or R - Pool.HALF_LENGTH) - x) / directionX or math.huge,
		directionY ~= 0 and ((directionY > 0 and Pool.HALF_WIDTH - R or R - Pool.HALF_WIDTH) - y) / directionY or math.huge)
	if toCushion < shortest then
		return { kind = "cushion", x = x + directionX * toCushion, y = y + directionY * toCushion }
	end
	local ghostX, ghostY = x + directionX * shortest, y + directionY * shortest
	local ball = view.balls[number]
	local toX, toY = (ball.x - ghostX) / (2 * R), (ball.y - ghostY) / (2 * R)
	local along = directionX * toX + directionY * toY
	local onX, onY = directionX - along * toX, directionY - along * toY
	return { kind = "ball", x = ghostX, y = ghostY, number = number, toX = toX, toY = toY, onX = onX, onY = onY, strength = along }
end

local function drawLine(x1, y1, x2, y2, rgb, alpha)
	local place = own.view.place
	local height = Pool.CLOTH + 0.012
	local worldX1, worldY1, worldZ1 = Pool.toWorld(place, x1, y1, height)
	local worldX2, worldY2, worldZ2 = Pool.toWorld(place, x2, y2, height)
	dxDrawLine3D(worldX1, worldY1, worldZ1, worldX2, worldY2, worldZ2, SportUI.color(rgb, alpha), 0.6)
end

local function drawCircle(x, y, radius, rgb, alpha)
	for part = 0, 15 do
		local from, to = part / 8 * math.pi, (part + 1) / 8 * math.pi
		drawLine(x + math.cos(from) * radius, y + math.sin(from) * radius, x + math.cos(to) * radius, y + math.sin(to) * radius, rgb, alpha)
	end
end

local function isWrongBall(state, number)
	if state.kind == "nine" then
		for lower = 1, number - 1 do
			if own.view.balls[lower] then
				return true
			end
		end
	elseif state.kind == "eight" and not state.isBreak then
		local group = state.groups[state.team]
		if group then
			local hasOwn = false
			for other in pairs(own.view.balls) do
				hasOwn = hasOwn or Pool.getGroup(other) == group
			end
			return hasOwn and Pool.getGroup(number) ~= group or not hasOwn and number ~= 8
		end
		return number == 8
	end
	return false
end

local function drawAim()
	local ball = own.view.balls[0]
	if not ball then
		return
	end
	local hit = trace(own.view, ball.x, ball.y, own.angle)
	local isWrong = hit.number and isWrongBall(getState(), hit.number)
	drawLine(ball.x + math.cos(own.angle) * R, ball.y + math.sin(own.angle) * R, hit.x, hit.y, SportUI.WHITE, 200)
	drawCircle(hit.x, hit.y, R, isWrong and SportUI.BAD or SportUI.WHITE, 230)
	if hit.kind == "ball" then
		local target = own.view.balls[hit.number]
		drawLine(target.x, target.y, target.x + hit.toX * (0.08 + 0.3 * hit.strength), target.y + hit.toY * (0.08 + 0.3 * hit.strength), isWrong and SportUI.BAD or SportUI.GOLD, 230)
		drawLine(hit.x, hit.y, hit.x + hit.onX * 0.22, hit.y + hit.onY * 0.22, SportUI.BLUE, 170)
	end
end

---- The camera and the player

local function getCamera()
	local place = own.view.place
	local x, y, height, lookX, lookY, lookHeight
	if own.mode == "place" or own.isTop then
		x, y, height, lookX, lookY, lookHeight = 0, -0.04, Pool.CLOTH + 1.95, 0, 0, Pool.CLOTH
	elseif own.mode == "watch" then
		local back = 1.75
		x, y, height = -math.cos(own.angle) * back, -math.sin(own.angle) * back, Pool.CLOTH + 1.3
		lookX, lookY, lookHeight = 0, 0, Pool.CLOTH - 0.1
	else
		local ball = own.view.balls[0] or { x = 0, y = 0 }
		local level, up = math.cos(own.pitch) * own.distance, math.sin(own.pitch) * own.distance
		x, y, height = ball.x - math.cos(own.angle) * level, ball.y - math.sin(own.angle) * level, Pool.CLOTH + R + up
		lookX, lookY, lookHeight = ball.x + math.cos(own.angle) * 0.35, ball.y + math.sin(own.angle) * 0.35, Pool.CLOTH + R
	end
	local a, b, c = Pool.toWorld(place, x, y, height)
	local d, e, f = Pool.toWorld(place, lookX, lookY, lookHeight)
	return { a, b, c, d, e, f }
end

local function moveCamera(isAtOnce)
	local wanted = getCamera()
	own.camera = own.camera or wanted
	-- while aiming it follows at once, a change of the view glides
	local speed = isAtOnce and 1 or math.min(1, (own.mode == "aim" and getTickCount() - own.modeSince > 450) and 0.6 or 0.12)
	for index = 1, 6 do
		own.camera[index] = own.camera[index] + (wanted[index] - own.camera[index]) * speed
	end
	setCameraMatrix(unpack(own.camera))
end

-- The player stands behind the cue ball, outside of the table
local function movePlayer()
	local ball = own.view.balls[0]
	if not ball then
		return
	end
	local directionX, directionY = -math.cos(own.angle), -math.sin(own.angle)
	local distance = math.min(directionX ~= 0 and (Pool.EDGE_LENGTH + STAND_BACK - (directionX > 0 and ball.x or -ball.x)) / math.abs(directionX) or math.huge,
		directionY ~= 0 and (Pool.EDGE_WIDTH + STAND_BACK - (directionY > 0 and ball.y or -ball.y)) / math.abs(directionY) or math.huge)
	local x, y, z = Pool.toWorld(own.view.place, ball.x + directionX * distance, ball.y + directionY * distance, 1.0)
	setElementPosition(localPlayer, x, y, z, false)
	setElementRotation(localPlayer, 0, 0, math.deg(own.angle) + own.view.place.rotation - 90, "default", true)
end

local function setMode(mode)
	own.mode, own.modeSince = mode, getTickCount()
	own.isPulling, own.power = false, 0
	own.strikeAt = nil
	if mode == "watch" then
		PoolView.hideCue(own.view)
	end
end

---- Starting and stopping

function PoolPlay.stop(view)
	if not own or view and own.view ~= view then
		return
	end
	local last = own
	own = nil
	PoolView.hideCue(last.view)
	setElementData(localPlayer, "pool:aim", nil)
	setElementAlpha(localPlayer, last.alpha)
	setElementFrozen(localPlayer, false)
	toggleAllControls(true)
	setCameraTarget(localPlayer)
	if getElementInterior(localPlayer) == last.view.place.interior and getElementDimension(localPlayer) == last.view.place.dimension and not isPedDead(localPlayer) then
		setElementPosition(localPlayer, unpack(last.stand))
	end
	triggerServerEvent("pool:pose", resourceRoot, false)
end

local function beginTurn()
	local state = getState()
	own.placed = nil
	own.number = state.number
	own.side, own.height = 0, 0
	if state.hasBallInHand then
		local ball = own.view.balls[0]
		own.placed = { ball and ball.x or Pool.HEAD_LINE, ball and ball.y or 0 }
		setMode("place")
	else
		setMode("aim")
	end
	triggerServerEvent("pool:pose", resourceRoot, true)
end

function PoolPlay.start(view)
	if own or not PoolView.isShooter(view.state, localPlayer) or view.isMoving then
		return
	end
	own = {
		view = view, angle = 0, pitch = 0.42, distance = 1.25, power = 0, side = 0, height = 0, skipFrames = 5,
		stand = { getElementPosition(localPlayer) }, alpha = getElementAlpha(localPlayer), aimSent = 0,
	}
	local ball = view.balls[0]
	if ball then -- towards the middle of the balls
		local x, y, count = 0, 0, 0
		for number, other in pairs(view.balls) do
			if number ~= 0 then
				x, y, count = x + other.x, y + other.y, count + 1
			end
		end
		if count > 0 then
			own.angle = math.atan2(y / count - ball.y, x / count - ball.x)
		end
	end
	toggleAllControls(false, true, false)
	setElementFrozen(localPlayer, true)
	setElementAlpha(localPlayer, 0)
	beginTurn()
end

local function shoot()
	local shot = Pool.packShot(own.angle % (2 * math.pi), own.strikePower, own.side, own.height)
	triggerServerEvent("pool:shoot", resourceRoot, shot, own.placed)
	own.placed = nil
	own.sentAt = getTickCount()
	setMode("watch")
end

---- The mouse and the keys

local function onMouseMove(_, _, x, y)
	if not own then
		return
	elseif isCursorShowing() or isMTAWindowActive() then
		own.skipFrames = 5
		return
	elseif own.skipFrames > 0 then
		own.skipFrames = own.skipFrames - 1
		return
	end
	local moveX, moveY = x - screenWidth / 2, y - screenHeight / 2
	local fine = (getKeyState("lshift") or getKeyState("rshift")) and FINE or 1
	if own.mode == "place" then
		own.placed[1] = clamp(own.placed[1] + moveX * PLACE_SPEED * fine, R - Pool.HALF_LENGTH, Pool.HALF_LENGTH - R)
		own.placed[2] = clamp(own.placed[2] - moveY * PLACE_SPEED * fine, R - Pool.HALF_WIDTH, Pool.HALF_WIDTH - R)
		PoolView.moveCueBall(own.view, own.placed[1], own.placed[2])
	elseif own.mode == "aim" and not own.strikeAt then
		if own.isPulling then
			own.power = clamp(own.power + moveY / PULL_PIXELS, 0, 1)
		else
			own.angle = own.angle - moveX * TURN_SPEED * fine
			own.pitch = clamp(own.pitch + moveY * PITCH_SPEED * fine, 0.12, 1.3)
		end
	end
end
addEventHandler("onClientCursorMove", root, onMouseMove)

local function isBehindLine(state)
	return state.isBreak and state.kind ~= "practice"
end

local keys = {
	mouse1 = function(isDown)
		if own.mode == "place" then
			if isDown and Pool.canPlace(PoolPlay.getPlaces(), own.placed[1], own.placed[2], isBehindLine(getState())) then
				setMode("aim")
			end
		elseif own.mode == "aim" and not own.strikeAt then
			if isDown then
				own.isPulling, own.power = true, 0
			elseif own.isPulling then
				own.isPulling = false
				if own.power >= MIN_POWER then
					own.strikePower, own.strikeAt = own.power, getTickCount()
				end
			end
		end
	end,
	mouse2 = function(isDown)
		if isDown and own.mode == "aim" and not own.strikeAt then
			if own.isPulling then
				own.isPulling, own.power = false, 0
			elseif own.placed then
				setMode("place")
			end
		end
	end,
	mouse_wheel_up = function()
		own.distance = clamp(own.distance - 0.12, 0.5, 2.4)
	end,
	mouse_wheel_down = function()
		own.distance = clamp(own.distance + 0.12, 0.5, 2.4)
	end,
	space = function(isDown)
		if isDown then
			own.isTop, own.modeSince = not own.isTop, getTickCount()
		end
	end,
	r = function(isDown)
		if isDown and getState().kind == "practice" and own.mode == "aim" then
			triggerServerEvent("pool:practice", resourceRoot, "rack")
		end
	end,
	c = function(isDown)
		if isDown and getState().kind == "practice" and own.mode == "aim" and not own.placed then
			triggerServerEvent("pool:practice", resourceRoot, "hand")
		end
	end,
	backspace = function(isDown)
		if isDown then
			PoolPlay.stop()
		end
	end,
}

addEventHandler("onClientKey", root, function(key, isDown)
	if own and keys[key] and getState() and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive() then
		cancelEvent()
		keys[key](isDown)
	end
end)

-- The balls without the cue ball, as { [number] = { x, y } }
function PoolPlay.getPlaces()
	local places = {}
	for number, ball in pairs(own.view.balls) do
		if number ~= 0 then
			places[number] = { ball.x, ball.y }
		end
	end
	return places
end

-- What the signs on the screen show
function PoolPlay.getInfo()
	if own then
		return {
			view = own.view, mode = own.mode, power = own.power, side = own.side, height = own.height, isPulling = own.isPulling,
			hasPlaced = own.placed ~= nil, canPlace = own.mode == "place" and Pool.canPlace(PoolPlay.getPlaces(), own.placed[1], own.placed[2], isBehindLine(getState())),
			seconds = Pool.SHOT_TIME - (getTickCount() - (own.view.turnSince or getTickCount())) / 1000,
		}
	end
end

addEventHandler("onClientPreRender", root, function(passed)
	if not own then
		return
	end
	local view, state = own.view, getState()
	if not state or isPedDead(localPlayer) or getElementDimension(localPlayer) ~= view.place.dimension or getElementInterior(localPlayer) ~= view.place.interior then
		PoolPlay.stop()
		return
	end

	if own.mode == "watch" then
		if view.isMoving then
			own.wasMoving = true
		elseif own.wasMoving or getTickCount() - own.sentAt > 4000 then
			own.wasMoving = nil
			if state.phase == "playing" and PoolView.isShooter(state, localPlayer) then
				beginTurn()
			else
				PoolPlay.stop()
				return
			end
		end
	elseif not PoolView.isShooter(state, localPlayer) or state.phase ~= "playing" then -- the time is over, or the game
		PoolPlay.stop()
		return
	elseif state.number ~= own.number or state.hasBallInHand and not own.placed and not own.strikeAt then -- all balls again, or the ball in the hand
		beginTurn()
	end

	if own.mode == "aim" then
		local seconds = passed / 1000
		if not isChatBoxInputActive() then
			own.side = own.side + ((getKeyState("arrow_r") and 1 or 0) - (getKeyState("arrow_l") and 1 or 0)) * SPIN_SPEED * seconds
			own.height = own.height + ((getKeyState("arrow_u") and 1 or 0) - (getKeyState("arrow_d") and 1 or 0)) * SPIN_SPEED * seconds
			local reach = math.sqrt(own.side ^ 2 + own.height ^ 2)
			if reach > 1 then
				own.side, own.height = own.side / reach, own.height / reach
			end
		end
		local pull = 0.03 + own.power * PULL_LENGTH
		if own.strikeAt then
			local progress = (getTickCount() - own.strikeAt) / STRIKE_TIME
			pull = (0.03 + own.strikePower * PULL_LENGTH) * (1 - progress)
			if progress >= 1 then
				shoot()
			end
		end
		if own.mode == "aim" then
			PoolView.placeCue(view, own.angle, pull)
			movePlayer()
			if getTickCount() - own.aimSent > AIM_INTERVAL and own.angle ~= own.angleSent then
				own.aimSent, own.angleSent = getTickCount(), own.angle
				setElementData(localPlayer, "pool:aim", math.floor(own.angle * 1000) / 1000)
			end
		end
	elseif own.mode == "place" then
		PoolView.hideCue(view)
	end
	moveCamera()
end)

addEventHandler("onClientRender", root, function()
	if own and own.mode == "aim" and getState() and not own.strikeAt then
		drawAim()
	elseif own and own.mode == "place" and getState() then
		local info = PoolPlay.getInfo()
		drawCircle(own.placed[1], own.placed[2], R * 1.35, info.canPlace and SportUI.GOOD or SportUI.BAD, 255)
		if isBehindLine(getState()) then
			drawLine(Pool.HEAD_LINE, -Pool.HALF_WIDTH, Pool.HEAD_LINE, Pool.HALF_WIDTH, SportUI.WHITE, 150)
		end
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	PoolPlay.stop()
end)
