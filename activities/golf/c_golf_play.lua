--[[
	Hitting a ball: aiming with the mouse, the swing with three clicks, and the camera that follows the ball.

	own.mode: "aim", "swing" (the bar is running), "sent" (waits for the server) or "watch" (the ball flies)
	own.full: the part of the club's power at the end of the bar. For short ways it's smaller, so that the bar stays exact.
]]

GolfPlay = {}

local TURN_SPEED, PITCH_SPEED = 0.0014, 0.0016 -- radians for a pixel of the mouse
local FINE = 0.18 -- of that with Shift
local KEY_TURN = math.rad(5) -- a second with A and D
local RISE_TIME, PUTT_RISE_TIME = 1250, 1500 -- of the bar, in milliseconds
local MIN_FALL_TIME = 480
local PERFECT, WORST = 0.016, 0.11 -- how far from the line the third click can be
local MIN_POWER = 0.02
local ANSWER_TIME = 3000
local STAND = 0.8 -- metres between the player and the ball
local WATCH_TIME, PUTT_WATCH_TIME = 2200, 1300 -- after the ball lies still
local GRID, GRID_REACH, GRID_STEP = 6, 9, 1 -- lines that show the slope of a green

local own
local grid

local function clamp(value, lowest, highest)
	return math.max(lowest, math.min(highest, value))
end

function GolfPlay.isActive()
	return own ~= nil
end

-- For the display
function GolfPlay.getInfo()
	return own
end

local function getClub()
	return Golf.CLUBS[own.club]
end

-- Metres with the full bar
function GolfPlay.getReach()
	local club = getClub()
	return club.distance * Golf.getPower(club, own.surface) * own.full
end

local function getTarget()
	if own.cup then
		return own.cup[1], own.cup[2]
	end
	return own.x + math.cos(own.angle) * 100, own.y + math.sin(own.angle) * 100
end

function GolfPlay.getDistance()
	local x, y = getTarget()
	return Golf.getDistance(own.x, own.y, x, y)
end

---- The player and the club

local function movePlayer()
	local facingX, facingY = math.sin(own.angle), -math.cos(own.angle)
	local x, y = own.x - facingX * STAND, own.y - facingY * STAND
	local z = math.max(Golf.getHeight(x, y), own.z and own.z - 0.036 or -10) + 1
	setElementPosition(localPlayer, x, y, z, false)
	setElementRotation(localPlayer, 0, 0, math.deg(own.angle) + 180, "default", true)
end

local function setPose()
	local pose = getClub().isPutter and "putt" or "stance"
	if own.pose ~= pose or own.poseClub ~= own.club then
		own.pose, own.poseClub = pose, own.club
		GolfView.setPose(localPlayer, pose, own.club)
		triggerServerEvent("golf:pose", resourceRoot, pose, own.club)
	end
end

local function setClub(index)
	own.club = index
	local club = getClub()
	local most = club.distance * Golf.getPower(club, own.surface)
	own.full = 1
	if own.cup then
		local wanted = GolfPlay.getDistance() * (club.isPutter and 1.6 or 1.35) + (club.isPutter and 0.6 or 3)
		own.full = clamp(wanted / most, club.isPutter and 0.1 or 0.2, 1)
	end
	setPose()
end

local function changeClub(step)
	if own.mode ~= "aim" or own.isPuttingOnly then
		return
	end
	setClub((own.club - 1 + step) % #Golf.CLUBS + 1)
	playSoundFrontEnd(41)
end

---- The slope of a green, as lines that are red where it goes up and blue where it goes down

local function makeGrid()
	grid = nil
	if own.surface ~= "green" and own.surface ~= "fringe" or not own.cup then
		return
	end
	local middleX, middleY = (own.x + own.cup[1]) / 2, (own.y + own.cup[2]) / 2
	local reach = math.min(GRID_REACH, math.max(GRID, Golf.getDistance(own.x, own.y, own.cup[1], own.cup[2]) / 2 + 2))
	local points = {}
	local count = math.floor(reach / GRID_STEP)
	for column = -count, count do
		points[column] = {}
		for row = -count, count do
			local x, y = middleX + column * GRID_STEP, middleY + row * GRID_STEP
			if Golf.getSurface(x, y) == "green" then
				points[column][row] = { x, y, Golf.getHeight(x, y) + 0.025 }
			end
		end
	end
	grid = {}
	for column = -count, count do
		for row = -count, count do
			local from = points[column][row]
			for _, to in ipairs({ from and points[column + 1] and points[column + 1][row] or false, from and points[column][row + 1] or false }) do
				if to then
					local slope = (to[3] - from[3]) / GRID_STEP
					table.insert(grid, { from, to, slope, tocolor(255, 255, 255, 60) })
				end
			end
		end
	end
end

local function drawGrid()
	if not grid or own.mode == "watch" then
		return
	end
	local time = getTickCount() / 1000
	for _, line in ipairs(grid) do
		local from, to, slope = line[1], line[2], line[3]
		dxDrawLine3D(from[1], from[2], from[3], to[1], to[2], to[3], line[4], 0.5)
		if math.abs(slope) > 0.004 then -- a point runs down the slope, faster where it's steeper
			local part = (time * math.min(2.2, math.abs(slope) * 45)) % 1
			if slope > 0 then
				part = 1 - part
			end
			local x, y, z = from[1] + (to[1] - from[1]) * part, from[2] + (to[2] - from[2]) * part, from[3] + (to[3] - from[3]) * part
			local steep = math.min(1, math.abs(slope) / 0.045)
			dxDrawLine3D(x, y, z, x, y, z + 0.035, tocolor(95 + 160 * steep, 215 - 90 * steep, 255 - 170 * steep, 230), 1.6)
		end
	end
end

-- The way of the aim on the ground, and a ring where a perfect hit with the full bar comes down
local function drawAim()
	if own.mode ~= "aim" and own.mode ~= "swing" then
		return
	end
	local club = getClub()
	local directionX, directionY = math.cos(own.angle), math.sin(own.angle)
	local reach = GolfPlay.getReach()
	local length = club.isPutter and math.min(reach, GolfPlay.getDistance() + 1) or reach
	local steps = club.isPutter and 16 or 40
	local lastX, lastY, lastZ = own.x, own.y, Golf.getHeight(own.x, own.y) + 0.04
	for step = 1, steps do
		local distance = length * step / steps
		local x, y = own.x + directionX * distance, own.y + directionY * distance
		local z = math.max(0, Golf.getHeight(x, y)) + (club.isPutter and 0.03 or 0.12)
		if step % 2 == 1 then
			GolfView.drawLine(lastX, lastY, lastZ, x, y, z, tocolor(255, 255, 255, club.isPutter and 170 or 130), 2)
		end
		lastX, lastY, lastZ = x, y, z
	end
	if not club.isPutter then
		local x, y = own.x + directionX * reach, own.y + directionY * reach
		local radius = 1.5 + reach * 0.02
		local beforeX, beforeY, beforeZ
		for part = 0, 24 do
			local angle = part / 12 * math.pi
			local ringX, ringY = x + math.cos(angle) * radius, y + math.sin(angle) * radius
			local ringZ = math.max(0, Golf.getHeight(ringX, ringY)) + 0.15
			if beforeX then
				GolfView.drawLine(beforeX, beforeY, beforeZ, ringX, ringY, ringZ, tocolor(255, 140, 118, 230), 3)
			end
			beforeX, beforeY, beforeZ = ringX, ringY, ringZ
		end
	end
end

---- The camera

local function aboveGround(x, y, z, height)
	return math.max(z, math.max(0, Golf.getHeight(x, y)) + height)
end

-- Returns x, y, z, lookX, lookY, lookZ and how fast the camera goes there
local function getCamera()
	local directionX, directionY = math.cos(own.angle), math.sin(own.angle)
	local ground = own.z or Golf.getHeight(own.x, own.y)
	local isPutter = getClub().isPutter
	if own.mode == "watch" then
		local flight = own.flight
		local now = getTickCount()
		if now < flight.startTick + (isPutter and 100 or 350) then
			-- stays behind the player
		elseif isPutter then
			local x, y = own.x - directionX * 1.6, own.y - directionY * 1.6
			local part = math.min(0.7, Golf.getDistance(own.x, own.y, flight.x, flight.y) / 12)
			x, y = x + (flight.x - own.x) * part, y + (flight.y - own.y) * part
			return x, y, aboveGround(x, y, flight.z + 1.3, 0.9), flight.x, flight.y, flight.z, 0.06
		else
			local isDown = flight.isFinished or (now - flight.startTick) / 1000 > flight.result.time * 0.8
			local back, up = isDown and 6 or 12, isDown and 2.6 or 3.2
			local x, y = flight.x - directionX * back, flight.y - directionY * back
			return x, y, aboveGround(x, y, flight.z + up, 1.2), flight.x, flight.y, flight.z, isDown and 0.05 or 0.11
		end
	elseif own.isLooking then -- from above the place where the ball should land
		local reach = own.cup and math.min(GolfPlay.getReach(), GolfPlay.getDistance()) or GolfPlay.getReach()
		local x, y = own.x + directionX * reach, own.y + directionY * reach
		local back, up = isPutter and 4 or 30, isPutter and 4 or 22
		local z = math.max(0, Golf.getHeight(x, y))
		return x - directionX * back, y - directionY * back, z + up, x, y, z, 0.12
	end
	-- it looks down a bit, so that the ball and the player are above the panel of the swing
	local back, up, down = 5.5, 2.3, 1.85
	if isPutter then
		back, up, down = 2.7, 1.35, 0.85
	end
	local x, y = own.x - directionX * back, own.y - directionY * back
	local far = isPutter and 5 or 14
	return x, y, aboveGround(x, y, ground + up, 0.6), own.x + directionX * far, own.y + directionY * far, ground - down + own.pitch * far, own.mode == "watch" and 0.2 or 0.55
end

local function moveCamera(timeSlice)
	local x, y, z, lookX, lookY, lookZ, speed = getCamera()
	local wanted = { x, y, z, lookX, lookY, lookZ }
	if not own.camera then
		own.camera = wanted
	end
	-- the look follows a bit faster than the camera, so that the ball stays in the picture
	local place, look = 1 - (1 - speed) ^ (timeSlice / 16.7), 1 - (1 - math.min(1, speed * 2.2)) ^ (timeSlice / 16.7)
	for index = 1, 6 do
		own.camera[index] = own.camera[index] + (wanted[index] - own.camera[index]) * (index <= 3 and place or look)
	end
	setCameraMatrix(unpack(own.camera))
end

---- Starting and stopping

local function giveBack()
	setElementFrozen(localPlayer, false)
	toggleAllControls(true)
	setCameraTarget(localPlayer)
	GolfView.setPose(localPlayer, false)
	triggerServerEvent("golf:pose", resourceRoot, false)
end

function GolfPlay.stop()
	if not own then
		return
	end
	own, grid = nil, nil
	giveBack()
end

--[[
	start: { x, y, z = only for a ball that lies on a mat, surface, cup, wind, angle, isPuttingOnly, onHit = function(shot) }
]]
function GolfPlay.start(start)
	if own or isPedInVehicle(localPlayer) or isPedDead(localPlayer) then
		return
	end
	own = start
	own.mode, own.pitch, own.skipFrames = "aim", 0, 5
	own.angle = own.angle or math.atan2(own.cup[2] - own.y, own.cup[1] - own.x)
	toggleAllControls(false, true, false)
	setElementFrozen(localPlayer, true)
	setClub(own.isPuttingOnly and Golf.PUTTER or own.cup and Golf.chooseClub(GolfPlay.getDistance(), own.surface) or own.club or 1)
	movePlayer()
	makeGrid()
end

---- The swing

-- Where the mark on the bar is: 0 is the line of the hit, 1 the end
local function getMark()
	local time = getTickCount() - own.since
	if own.power then
		return own.power - time / own.fallTime * own.power
	end
	local rise = getClub().isPutter and PUTT_RISE_TIME or RISE_TIME
	return time < rise and time / rise or 2 - time / rise
end

function GolfPlay.getMark()
	return own and own.mode == "swing" and getMark() or nil
end

local function hit(mark)
	local side = 0
	if math.abs(mark) > PERFECT then
		side = clamp(mark / WORST, -1, 1)
	end
	own.side = side
	own.mode, own.sentTick = "sent", getTickCount()
	own.onHit({ club = own.club, angle = own.angle % (2 * math.pi), power = clamp(own.power * own.full, 0.01, 1), side = side })
end

local function click()
	if own.mode == "aim" then
		own.mode, own.since, own.power, own.isLooking = "swing", getTickCount(), nil, false
	elseif own.mode == "swing" then
		local mark = getMark()
		if own.power then
			hit(mark)
		elseif mark >= MIN_POWER then
			own.power, own.since = math.min(1, mark), getTickCount()
			own.fallTime = math.max(MIN_FALL_TIME, own.power * RISE_TIME * 0.85)
		end
	elseif own.mode == "watch" and own.flight.isFinished then
		GolfPlay.stop()
	end
end

addEventHandler("golf:shot", resourceRoot, function(player)
	if player == localPlayer and own and own.mode ~= "watch" then
		own.flight = GolfView.getFlight(localPlayer)
		own.mode = own.flight and "watch" or "aim"
		grid = nil
	end
end)

---- The mouse and the keys

addEventHandler("onClientCursorMove", root, function(_, _, x, y)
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
	local width, height = guiGetScreenSize()
	local fine = (getKeyState("lshift") or getKeyState("rshift")) and FINE or 1
	if getClub().isPutter then
		fine = fine * 0.6
	end
	own.angle = own.angle - (x - width / 2) * TURN_SPEED * fine
	own.pitch = clamp(own.pitch - (y - height / 2) * PITCH_SPEED * fine, -0.35, 0.5)
	movePlayer()
end)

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
			changeClub(-1)
		end
	end,
	mouse_wheel_down = function(isDown)
		if isDown then
			changeClub(1)
		end
	end,
	backspace = function(isDown)
		if isDown and own.mode == "aim" then
			GolfPlay.stop()
		elseif isDown and own.mode == "swing" and not own.power then
			own.mode = "aim"
		end
	end,
}

addEventHandler("onClientKey", root, function(key, isDown)
	if own and keys[key] and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive() then
		keys[key](isDown)
		cancelEvent()
	end
end)

addEventHandler("onClientPreRender", root, function(timeSlice)
	if not own then
		return
	end
	local now = getTickCount()
	if isPedDead(localPlayer) or getElementDimension(localPlayer) ~= 0 then
		GolfPlay.stop()
		return
	elseif own.mode == "aim" and not isCursorShowing() and not isChatBoxInputActive() then
		local turn = (getKeyState("a") and 1 or 0) - (getKeyState("d") and 1 or 0)
		if turn ~= 0 then
			own.angle = own.angle + turn * KEY_TURN * timeSlice / 1000 * (getClub().isPutter and 0.5 or 1)
			movePlayer()
		end
	elseif own.mode == "swing" then
		local mark = getMark()
		if own.power and mark <= -WORST then -- no third click at all
			hit(-WORST)
		elseif not own.power and mark <= 0 and now - own.since > 500 then
			own.mode = "aim"
		end
	elseif own.mode == "sent" and now - own.sentTick > ANSWER_TIME then
		own.mode = "aim"
	elseif own.mode == "watch" then
		local flight = own.flight
		if not isElement(flight.ball) and not flight.isFinished
			or flight.isFinished and now - flight.finishTick > (getClub().isPutter and PUTT_WATCH_TIME or WATCH_TIME) then
			GolfPlay.stop()
			return
		end
	end
	moveCamera(timeSlice)
end)

addEventHandler("onClientRender", root, function()
	if own then
		drawGrid()
		drawAim()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if own then
		own = nil
		setElementFrozen(localPlayer, false)
		toggleAllControls(true)
		setCameraTarget(localPlayer)
	end
end)
