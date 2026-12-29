--[[
	What everybody at the island sees: players with a club in their hands, and balls that fly.
	The animations are our own (golf.ifp), g_golf_poses.lua has the place of the club for every moment of them.
]]

GolfView = {}

local BLOCK = "verdant_golf"
local CLUB, BALL = 333, 1974
local PRACTICE_BALL_TIME = 12000
local MAX_PRACTICE_BALLS = 40
local TRAIL = 45 -- points of the way behind the ball
local PATH_STEP = 0.02 -- seconds, see Golf.simulate
local SOUND_DISTANCE = 90
local FINISH_TIME = 2600 -- how long somebody looks after the ball

local hasAnimations = false
local golfers = {} -- [player] = { pose =, club =, startTick =, object = }
local flights = {}
local practiceBalls = {}

---- Players

local function animate(player, pose)
	local isLoop = Golf.POSES[pose].isLoop
	if hasAnimations then
		setPedAnimation(player, BLOCK, "golf_" .. pose, -1, isLoop, false, false, not isLoop, 180)
	elseif isLoop then
		setPedAnimation(player, "BASEBALL", "Bat_IDLE", -1, true, false, false, false)
	else
		setPedAnimation(player, "BASEBALL", "Bat_4", -1, false, false, false, true)
	end
end

function GolfView.setPose(player, pose, club)
	local golfer = golfers[player]
	if not pose then
		if golfer then
			if isElement(golfer.object) then
				destroyElement(golfer.object)
			end
			golfers[player] = nil
			if isElement(player) then
				setPedAnimation(player)
			end
		end
		return
	elseif not isElement(player) then
		return
	end
	if not golfer then
		golfer = { object = createObject(CLUB, 0, 0, 0) }
		setElementCollisionsEnabled(golfer.object, false)
		golfers[player] = golfer
	end
	golfer.club = club or golfer.club or 1
	if golfer.pose ~= pose or not Golf.POSES[pose].isLoop then
		golfer.pose, golfer.startTick = pose, getTickCount()
		animate(player, pose)
	end
end

addEvent("golf:pose", true)
addEventHandler("golf:pose", resourceRoot, function(player, pose, club)
	if player ~= localPlayer then -- the own pose is there at once
		GolfView.setPose(player, pose, club)
	end
end)

-- The club follows the right hand
local function placeClub(player, golfer)
	local pose = Golf.POSES[golfer.pose]
	local entry = pose[math.min(#pose, math.floor((getTickCount() - golfer.startTick) / 1000 * pose.rate + 0.5) + 1)]
	local x, y, z = getPedBonePosition(player, 24)
	if not x then
		return
	end
	local _, _, rotation = getElementRotation(player)
	local cos, sin = math.cos(math.rad(rotation)), math.sin(math.rad(rotation))
	local function turn(a, b, c)
		return a * cos - b * sin, a * sin + b * cos, c
	end
	local offsetX, offsetY, offsetZ = turn(entry[1], entry[2], entry[3])
	local upX, upY, upZ = turn(entry[4], entry[5], entry[6])
	local rightX, rightY, rightZ = turn(entry[7], entry[8], entry[9])
	setElementMatrix(golfer.object, {
		{ rightX, rightY, rightZ, 0 },
		{ upY * rightZ - upZ * rightY, upZ * rightX - upX * rightZ, upX * rightY - upY * rightX, 0 },
		{ upX, upY, upZ, 0 },
		{ x + offsetX, y + offsetY, z + offsetZ, 1 },
	})
end

addEventHandler("onClientPedsProcessed", root, function()
	for player, golfer in pairs(golfers) do
		if not isElement(player) or not isElement(golfer.object) or isPedDead(player) or getPedOccupiedVehicle(player) then
			GolfView.setPose(player, false)
		elseif not Golf.POSES[golfer.pose].isLoop and (player ~= localPlayer or not GolfPlay.isActive())
			and getTickCount() - golfer.startTick > FINISH_TIME then
			GolfView.setPose(player, false)
		elseif isElementOnScreen(player) or player == localPlayer then
			placeClub(player, golfer)
		end
	end
end)

---- Balls

-- A line that is as wide from far away as from near, pixels: its width on the screen
function GolfView.drawLine(x, y, z, toX, toY, toZ, color, pixels)
	local fromScreenX, fromScreenY = getScreenFromWorldPosition(x, y, z, 0.3)
	local toScreenX, toScreenY = getScreenFromWorldPosition(toX, toY, toZ, 0.3)
	if fromScreenX and toScreenX then
		dxDrawLine(fromScreenX, fromScreenY, toScreenX, toScreenY, color, pixels)
	end
end

function GolfView.play(name, x, y, z, volume)
	local sound = playSound3D("golf/sounds/" .. name .. ".wav", x, y, z)
	if sound then
		setSoundMaxDistance(sound, SOUND_DISTANCE)
		setSoundVolume(sound, volume or 1)
	end
	return sound
end

-- Returns the flight that belongs to the player's last shot, if it's still there
function GolfView.getFlight(player)
	for _, flight in ipairs(flights) do
		if flight.player == player then
			return flight
		end
	end
end

local function removeFlightOf(player)
	for index = #flights, 1, -1 do
		if flights[index].player == player then
			table.remove(flights, index)
		end
	end
end

addEvent("golf:shot", true)
addEventHandler("golf:shot", resourceRoot, function(player, data)
	local shot = data.shot
	local isPutter = Golf.CLUBS[shot.club].isPutter
	local cup = data.hole and Golf.HOLES[data.hole].cup or data.practiceCup and Golf.PRACTICE_CUPS[data.practiceCup] or nil
	local path, sounds = {}, {}
	local result = Golf.simulate({ data.x, data.y, data.z, surface = data.surface }, shot, data.wind, cup, path, sounds)
	removeFlightOf(player)
	local ball = data.ball
	if not isElement(ball) then
		ball = createObject(BALL, data.x, data.y, (data.z or Golf.getHeight(data.x, data.y)) + 0.05)
		setElementCollisionsEnabled(ball, false)
		table.insert(practiceBalls, { object = ball, untilTick = getTickCount() + Golf.HIT_TIME + result.time * 1000 + PRACTICE_BALL_TIME })
		if #practiceBalls > MAX_PRACTICE_BALLS then
			destroyElement(table.remove(practiceBalls, 1).object)
		end
	end
	table.insert(flights, {
		player = player, ball = ball, path = path, sounds = sounds, result = result, startTick = getTickCount() + Golf.HIT_TIME, isPutter = isPutter,
		isWood = Golf.CLUBS[shot.club].isWood, angle = shot.angle, power = shot.power, cup = cup, data = data,
	})
	GolfView.setPose(player, isPutter and "putt_hit" or "swing", shot.club)
end)

-- Returns x, y, z of a flight and the number of its point
local function getPlace(flight, now)
	local path = flight.path
	local last = #path / 3
	local point = math.max(0, now - flight.startTick) / 1000 / PATH_STEP
	local index = math.floor(point)
	if index >= last then
		return path[last * 3 - 2], path[last * 3 - 1], path[last * 3], last
	end
	local part = point - index
	local toX, toY, toZ = path[index * 3 + 1], path[index * 3 + 2], path[index * 3 + 3]
	if index == 0 then
		local data = flight.data
		return data.x + (toX - data.x) * part, data.y + (toY - data.y) * part, toZ, 1
	end
	local x, y, z = path[index * 3 - 2], path[index * 3 - 1], path[index * 3]
	return x + (toX - x) * part, y + (toY - y) * part, z + (toZ - z) * part, index
end

local function finishFlight(flight)
	if flight.result.isIn then
		GolfView.play("cup", flight.x, flight.y, flight.z, 1)
	elseif flight.result.isWater then
		GolfView.play("water", flight.x, flight.y, flight.z, 1)
		fxAddWaterSplash(flight.x, flight.y, 0)
	end
end

addEventHandler("onClientPreRender", root, function()
	local now = getTickCount()
	for index = #flights, 1, -1 do
		local flight = flights[index]
		if not isElement(flight.ball) then
			table.remove(flights, index)
		elseif now >= flight.startTick then
			if not flight.hasStarted then
				flight.hasStarted = true
				local data = flight.data
				GolfView.play(flight.isPutter and "putt" or flight.isWood and "hit" or "iron", data.x, data.y, Golf.getHeight(data.x, data.y), 0.35 + 0.65 * flight.power)
			end
			flight.x, flight.y, flight.z, flight.point = getPlace(flight, now)
			setElementPosition(flight.ball, flight.x, flight.y, flight.z)
			local time = (now - flight.startTick) / 1000
			while flight.sounds[1] and flight.sounds[1][1] <= time do
				local sound = table.remove(flight.sounds, 1)
				local name = sound[2] == "ground" and "land" or sound[2]
				GolfView.play(name, flight.x, flight.y, flight.z, math.min(1, sound[4] / 9))
				if sound[3] == "bunker" or sound[3] == "sand" then
					fxAddDebris(flight.x, flight.y, flight.z, 240, 226, 190, 120, 0.02, 6)
				end
			end
			if time >= flight.result.time and not flight.isFinished then
				flight.isFinished, flight.finishTick = true, now
				finishFlight(flight)
			elseif flight.isFinished and now - flight.finishTick > 3500 then
				table.remove(flights, index)
			end
		end
	end
	for index = #practiceBalls, 1, -1 do
		if now > practiceBalls[index].untilTick then
			if isElement(practiceBalls[index].object) then
				destroyElement(practiceBalls[index].object)
			end
			table.remove(practiceBalls, index)
		end
	end
end)

-- A white line behind the ball
addEventHandler("onClientRender", root, function()
	for _, flight in ipairs(flights) do
		if flight.hasStarted and not flight.isPutter then
			local path, last = flight.path, flight.point
			local first = math.max(1, last - TRAIL)
			for index = first, last - 1, 2 do
				local after = math.min(last, index + 2)
				local alpha = 150 * (index - first) / TRAIL * (flight.isFinished and math.max(0, 1 - (getTickCount() - flight.finishTick) / 900) or 1)
				GolfView.drawLine(path[index * 3 - 2], path[index * 3 - 1], path[index * 3], path[after * 3 - 2], path[after * 3 - 1], path[after * 3],
					tocolor(255, 255, 255, alpha), 2)
			end
		end
	end
end)

addEventHandler("onClientPlayerQuit", root, function()
	GolfView.setPose(source, false)
	removeFlightOf(source)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	hasAnimations = engineLoadIFP("golf/golf.ifp", BLOCK) and true or false
	if not hasAnimations then
		outputDebugString("[Golf] The animations couldn't be loaded.", 2)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for player in pairs(golfers) do
		if isElement(player) then
			setPedAnimation(player)
		end
	end
end)
