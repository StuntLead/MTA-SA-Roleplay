--[[
	Shows the balls on all pool tables near the player, and every shot. Without a game the balls lie in a triangle.

	PoolView.views[key] = { place, element, state = what the table shows now, isMoving, balls = { [number] = { object, x, y } } }
]]

PoolView = { views = {} }

local VIEW_DISTANCE = 45
local LOOK_INTERVAL = 400
local SINK_TIME = 0.16 -- seconds a ball needs to fall into a pocket
local CUE_MODEL = 3004 -- its tip is the middle of the object, and it lies along the y axis
local SOUNDS = { ball = "pool/sounds/ball.wav", cushion = "pool/sounds/cushion.wav", pocket = "pool/sounds/pocket.wav", cue = "pool/sounds/cue.wav" }
local R = Pool.RADIUS

local function playAt(view, kind, x, y, volume)
	local worldX, worldY, worldZ = Pool.toWorld(view.place, x, y)
	local sound = playSound3D(SOUNDS[kind], worldX, worldY, worldZ)
	if sound then
		setElementInterior(sound, view.place.interior)
		setElementDimension(sound, view.place.dimension)
		setSoundVolume(sound, math.max(0.05, math.min(1, volume)))
		setSoundMinDistance(sound, 2)
		setSoundMaxDistance(sound, 25)
	end
end

---- The balls

local function createBall(view, number, x, y)
	local worldX, worldY, worldZ = Pool.toWorld(view.place, x, y, Pool.CLOTH + R)
	local object = createObject(Pool.getBallModel(number), worldX, worldY, worldZ)
	if not object then
		return nil
	end
	setElementInterior(object, view.place.interior)
	setElementDimension(object, view.place.dimension)
	setElementCollisionsEnabled(object, false)
	setElementFrozen(object, true)
	-- the axes of the ball in the world, to roll it: right, front, up
	local turn = number * 1.7
	local ball = { object = object, x = x, y = y, axes = { { math.cos(turn), math.sin(turn), 0 }, { -math.sin(turn), math.cos(turn), 0 }, { 0, 0, 1 } } }
	setElementRotation(object, 0, 0, math.deg(turn))
	return ball
end

local function moveBall(view, ball, x, y, height)
	local worldX, worldY, worldZ = Pool.toWorld(view.place, x, y, (height or Pool.CLOTH) + R)
	local oldX, oldY = Pool.toWorld(view.place, ball.x, ball.y)
	setElementPosition(ball.object, worldX, worldY, worldZ)
	ball.x, ball.y = x, y

	local moveX, moveY = worldX - oldX, worldY - oldY
	local way = math.sqrt(moveX * moveX + moveY * moveY)
	if way < 0.0004 or way > 0.5 then
		return
	end
	local axisX, axisY = -moveY / way, moveX / way
	local cos, sin = math.cos(way / R), math.sin(way / R)
	for _, axis in ipairs(ball.axes) do
		local a, b, c = axis[1], axis[2], axis[3]
		local along = (axisX * a + axisY * b) * (1 - cos)
		axis[1], axis[2], axis[3] = a * cos + axisY * c * sin + axisX * along, b * cos - axisX * c * sin + axisY * along, c * cos + (axisX * b - axisY * a) * sin
	end
	local right, front, up = unpack(ball.axes)
	setElementRotation(ball.object, math.deg(math.asin(math.max(-1, math.min(1, front[3])))), math.deg(math.atan2(-right[3], up[3])),
		math.deg(math.atan2(-front[1], front[2])))
end

local function removeBall(view, number)
	local ball = view.balls[number]
	if ball then
		if isElement(ball.object) then
			destroyElement(ball.object)
		end
		view.balls[number] = nil
	end
end

-- Puts the balls down without rolling. balls: { [number] = { x, y } }
function PoolView.setBalls(view, balls)
	for number = 0, 15 do
		local place = balls[number]
		if not place then
			removeBall(view, number)
		elseif view.balls[number] then
			view.balls[number].x, view.balls[number].y = place[1], place[2]
			moveBall(view, view.balls[number], place[1], place[2])
		else
			view.balls[number] = createBall(view, number, place[1], place[2])
		end
	end
end

function PoolView.moveCueBall(view, x, y)
	if view.balls[0] then
		moveBall(view, view.balls[0], x, y)
	end
end

---- A shot

local function getShooter(state)
	for _, entry in ipairs(state and state.players or {}) do
		if entry.isShooter then
			return entry.player
		end
	end
end

-- From now on this is what the table shows
local function setState(view, state)
	if not view.state or view.state.number ~= state.number or getShooter(view.state) ~= getShooter(state) then
		view.turnSince = getTickCount()
	end
	view.state = state
end

local function endShot(view)
	view.isMoving, view.shot = false, nil
	setState(view, view.nextState)
	PoolView.setBalls(view, Pool.unpack(view.state.balls))
end

local function startShot(view, state)
	local result = Pool.simulate(state.shot.before, state.shot.shot, true)
	PoolView.setBalls(view, Pool.unpack(state.shot.before))
	view.nextState = state
	view.shot = { frames = result.frames, sounds = result.sounds, index = 1, soundIndex = 1, started = getTickCount(), time = result.time, sinking = {}, potted = result.potted }
	view.isMoving = true
	local cue = view.balls[0]
	if cue then
		local _, power = Pool.unpackShot(state.shot.shot)
		playAt(view, "cue", cue.x, cue.y, 0.25 + power * 0.75)
	end
end

local function updateShot(view)
	local shot = view.shot
	local time = (getTickCount() - shot.started) / 1000
	local frames = shot.frames
	while frames[shot.index + 1] and frames[shot.index + 1][1] <= time do
		shot.index = shot.index + 1
	end
	local frame, following = frames[shot.index], frames[shot.index + 1]
	local part = following and (time - frame[1]) / (following[1] - frame[1]) or 0
	local places = {}
	for index = 2, #frame, 3 do
		places[frame[index]] = { frame[index + 1], frame[index + 2] }
	end
	if following then
		for index = 2, #following, 3 do
			local place = places[following[index]]
			place[1], place[2] = place[1] + (following[index + 1] - place[1]) * part, place[2] + (following[index + 2] - place[2]) * part
		end
	end
	for number, ball in pairs(view.balls) do
		local place = places[number]
		if place then
			moveBall(view, ball, place[1], place[2])
		else -- in a pocket
			local sink = shot.sinking[number]
			if not sink then
				local pocket = 1
				for _, potted in ipairs(shot.potted) do
					pocket = potted[1] == number and potted[2] or pocket
				end
				sink = { time = time, pocket = Pool.POCKETS[pocket], x = ball.x, y = ball.y }
				shot.sinking[number] = sink
			end
			local progress = (time - sink.time) / SINK_TIME
			if progress >= 1 then
				removeBall(view, number)
			else
				moveBall(view, ball, sink.x + (sink.pocket[1] - sink.x) * progress, sink.y + (sink.pocket[2] - sink.y) * progress, Pool.CLOTH - 0.13 * progress * progress)
			end
		end
	end
	while shot.sounds[shot.soundIndex] and shot.sounds[shot.soundIndex][1] <= time do
		local _, kind, strength, x, y = unpack(shot.sounds[shot.soundIndex])
		playAt(view, kind, x, y, kind == "pocket" and 0.8 or strength / 3)
		shot.soundIndex = shot.soundIndex + 1
	end
	if time >= shot.time + SINK_TIME then
		endShot(view)
	end
end

---- The cue of whoever plays

-- pull: how far it is drawn back, in metres
function PoolView.placeCue(view, angle, pull)
	local ball = view.balls[0]
	if not ball then
		return
	end
	if not isElement(view.cue) then
		view.cue = createObject(CUE_MODEL, 0, 0, 0)
		setElementInterior(view.cue, view.place.interior)
		setElementDimension(view.cue, view.place.dimension)
		setElementCollisionsEnabled(view.cue, false)
	end
	local directionX, directionY = math.cos(angle), math.sin(angle)
	-- high enough to go over the wood behind the ball
	local back = math.min(directionX ~= 0 and (Pool.HALF_LENGTH + (directionX > 0 and ball.x or -ball.x)) / math.abs(directionX) or 9,
		directionY ~= 0 and (Pool.HALF_WIDTH + (directionY > 0 and ball.y or -ball.y)) / math.abs(directionY) or 9)
	local tilt = math.max(1, math.deg(math.atan2(0.05, math.max(0.05, back))) - 3)
	local distance = R + 0.012 + pull
	local rise = math.tan(math.rad(tilt)) * pull
	local x, y, z = Pool.toWorld(view.place, ball.x - directionX * distance, ball.y - directionY * distance, Pool.CLOTH + R + rise)
	setElementPosition(view.cue, x, y, z)
	setElementRotation(view.cue, tilt, 0, math.deg(angle) + view.place.rotation + 90)
end

function PoolView.hideCue(view)
	if isElement(view.cue) then
		destroyElement(view.cue)
	end
	view.cue = nil
end

---- Which tables are near

function PoolView.isShooter(state, player)
	for _, entry in ipairs(state and state.players or {}) do
		if entry.player == player then
			return entry.isShooter, true
		end
	end
	return false, false
end

local function update(view)
	local state = isElement(view.element) and getElementData(view.element, "pool:state")
	if not state then
		if view.state or not next(view.balls) then
			view.state, view.isMoving, view.shot, view.nextState = nil, false, nil, nil
			PoolView.setBalls(view, view.idle)
		end
		return
	end
	local last = view.isMoving and view.nextState or view.state
	if last and last.number + 1 == state.number and state.shot then
		if view.isMoving then
			endShot(view)
		end
		startShot(view, state)
	elseif view.isMoving and last.number == state.number then
		view.nextState = state
	else
		local isSame = last and last.number == state.number
		view.isMoving, view.shot = false, nil
		setState(view, state)
		if not isSame or not (PoolPlay.isPlacing(view)) then
			PoolView.setBalls(view, Pool.unpack(state.balls))
		end
	end
end

local function destroyView(key)
	local view = PoolView.views[key]
	PoolPlay.stop(view)
	for number = 0, 15 do
		removeBall(view, number)
	end
	PoolView.hideCue(view)
	PoolView.views[key] = nil
end

local function look()
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	local playerX, playerY, playerZ = getElementPosition(localPlayer)
	local places = {}
	local function add(place, element)
		if place.interior == interior and place.dimension == dimension
			and getDistanceBetweenPoints3D(playerX, playerY, playerZ, place.x, place.y, place.z) < VIEW_DISTANCE then
			local key = Pool.getKey(place)
			places[key] = places[key] or { place = place }
			places[key].element = places[key].element or element
		end
	end
	for _, element in ipairs(getElementsByType("pooltable")) do
		local state = getElementData(element, "pool:state")
		if state then
			add(state.place, element)
		end
	end
	for _, object in ipairs(getElementsByType("object", root, true)) do
		if Pool.TABLES[getElementModel(object)] and not getLowLODElement(object) then
			local rotationX, rotationY, rotation = getElementRotation(object)
			local x, y, z = getElementPosition(object)
			if math.abs((rotationX + 180) % 360 - 180) < 3 and math.abs((rotationY + 180) % 360 - 180) < 3 then
				add({ x = x, y = y, z = z, rotation = rotation, model = getElementModel(object), interior = getElementInterior(object), dimension = getElementDimension(object) })
			end
		end
	end
	for key in pairs(PoolView.views) do
		if not places[key] then
			destroyView(key)
		end
	end
	for key, found in pairs(places) do
		local view = PoolView.views[key]
		if not view then
			view = { key = key, place = found.place, balls = {}, idle = Pool.rack("eight", function(highest) return math.floor(highest / 2) + 1 end) }
			view.idle[0] = nil
			PoolView.views[key] = view
		end
		view.element = found.element
		update(view)
	end
end
setTimer(look, LOOK_INTERVAL, 0)

addEventHandler("onClientElementDataChange", root, function(name)
	if name == "pool:state" and getElementType(source) == "pooltable" then
		local state = getElementData(source, name)
		local view = state and PoolView.views[state.key]
		if view then
			view.element = source
			update(view)
		end
	end
end)

addEventHandler("onClientPreRender", root, function()
	for _, view in pairs(PoolView.views) do
		if view.isMoving then
			updateShot(view)
		end
		local aim
		for _, entry in ipairs(view.state and not view.isMoving and view.state.players or {}) do
			if entry.isShooter and entry.player ~= localPlayer and isElement(entry.player) then
				aim = getElementData(entry.player, "pool:aim")
			end
		end
		if aim then
			view.aim = view.aim or aim
			view.aim = view.aim + ((aim - view.aim + math.pi) % (2 * math.pi) - math.pi) * 0.2
			PoolView.placeCue(view, view.aim, 0.05)
		elseif not PoolPlay.isAiming(view) and view.cue then
			view.aim = nil
			PoolView.hideCue(view)
		end
	end
end)

-- The table that the player stands at
function PoolView.getNearest(x, y, z)
	local nearest, shortest
	for _, view in pairs(PoolView.views) do
		local distance = getDistanceBetweenPoints3D(x, y, z, view.place.x, view.place.y, view.place.z + 1)
		if distance <= Pool.REACH and (not shortest or distance < shortest) then
			nearest, shortest = view, distance
		end
	end
	return nearest
end
