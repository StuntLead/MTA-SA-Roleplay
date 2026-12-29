--[[
	Shows all lanes to the players in the hall: the pins, every throw, the board that sweeps the pins away, and the players with a
	ball in their hands. The animations are our own (bowling.ifp), g_bowling_poses.lua has the place of the ball for them.

	BowlingView.lanes[number] = {
		shown = the state that the lane shows now. After a throw the new one comes when the pins have fallen,
		shownTick = since when it's the turn of this player,
		play = { startTick, record, result, state, ... } while a throw is shown, pins = objects,
		announcement = { text, isGood, tick }, changed = goes up with everything that the screen above the lane shows
	}
]]

BowlingView = { lanes = {} }

local FOLDER, TEXTURES = "bowling/models/", "bowling/models/bowling.txd"
local BLOCK = "strike_and_cue"
local FLOOR = 0.006 -- of the pins
local HIDDEN = -4
local R = Bowling.BALL_RADIUS
local SWEEP_FRONT, SWEEP_BACK, SWEEP_TOP = 17.87, 19.45, 1.02
local LIFT = 1.08 -- how high the machine lifts the pins, out of sight
local PIN_SOUND_GAP = 28 -- milliseconds between two of them
local FINISH_TIME = 2500 -- how long somebody looks after the ball
local SOUND_DISTANCE = 32
local RUN_START, RUN_END = 120, 1820 -- milliseconds
local RUN_WAY = 2.45

local lanes = BowlingView.lanes
local bowlers = {} -- [player] = { pose = "stance" or "throw", startTick, ball = object }
local hasAnimations = false
local isThere = false

for number = 1, #Bowling.LANES do
	lanes[number] = { number = number, pins = {}, changed = 0 }
end

-- How far a bowler has run after this time
function Bowling.getRunWay(time)
	local part = math.max(0, math.min(1, (time - RUN_START) / (RUN_END - RUN_START)))
	return RUN_WAY * part * part * (3 - 2 * part)
end

local function change(lane)
	lane.changed = lane.changed + 1
end

local function play(name, lane, x, y, volume, isLooped)
	local worldX, worldY, worldZ = Bowling.toWorld(lane.number, x, y, 0.1)
	local sound = playSound3D("bowling/sounds/" .. name .. ".wav", worldX, worldY, worldZ, isLooped or false)
	if sound then
		setElementInterior(sound, Hall.INTERIOR)
		setElementDimension(sound, Hall.DIMENSION)
		setSoundVolume(sound, volume or 1)
		setSoundMinDistance(sound, 4)
		setSoundMaxDistance(sound, SOUND_DISTANCE)
	end
	return sound or nil
end

local function destroy(object)
	if isElement(object) then
		destroyElement(object)
	end
end

---- Pins

local function placePin(lane, number, x, y, height)
	local object = lane.pins[number]
	if object then
		local worldX, worldY, worldZ = Bowling.toWorld(lane.number, x, y, height or FLOOR)
		setElementMatrix(object, { { 1, 0, 0, 0 }, { 0, 1, 0, 0 }, { 0, 0, 1, 0 }, { worldX, worldY, worldZ, 1 } })
	end
end

local function hidePin(lane, number)
	placePin(lane, number, 0, Bowling.FIRST_PIN, HIDDEN)
end

-- x, y: the middle of its weight, leanX, leanY: how far and where to it leans, roll: around itself
local function leanPin(lane, number, x, y, z, leanX, leanY, roll)
	local object = lane.pins[number]
	if not object then
		return
	end
	local lean = math.sqrt(leanX * leanX + leanY * leanY)
	local toX, toY = 1, 0
	if lean > 0.000001 then
		toX, toY = leanX / lean, leanY / lean
	end
	local sin, cos = math.sin(lean), math.cos(lean)
	local upX, upY, upZ = toX * sin, toY * sin, cos
	local sideX, sideY = -toY, toX
	-- the third axis, and both turned around the pin itself
	local frontX, frontY, frontZ = sideY * upZ, -sideX * upZ, sideX * upY - sideY * upX
	local c, s = math.cos(roll), math.sin(roll)
	local height = Bowling.PIN_CENTER * cos + 0.055 * sin + z + FLOOR
	local worldX, worldY, worldZ = Bowling.toWorld(lane.number, x - upX * Bowling.PIN_CENTER, y - upY * Bowling.PIN_CENTER, height - upZ * Bowling.PIN_CENTER)
	setElementMatrix(object, {
		{ frontX * c + sideX * s, frontY * c + sideY * s, frontZ * c, 0 },
		{ sideX * c - frontX * s, sideY * c - frontY * s, -frontZ * s, 0 },
		{ upX, upY, upZ, 0 },
		{ worldX, worldY, worldZ, 1 },
	})
end

local function showPins(lane)
	local state = lane.shown
	local pins = Bowling.unpackPins(state and state.phase == "playing" and state.pins or Bowling.getAllPins())
	for number = 1, 10 do
		if pins[number] then
			placePin(lane, number, pins[number][1], pins[number][2])
		else
			hidePin(lane, number)
		end
	end
end

---- Bowlers

local function animate(player, pose)
	if hasAnimations then
		setPedAnimation(player, BLOCK, "bowl_" .. pose, -1, pose == "stance", false, false, pose ~= "stance", 180)
	elseif pose == "throw" then
		setPedAnimation(player, "GRENADE", "WEAPON_throwu", -1, false, false, false, true)
	else
		setPedAnimation(player, "CARRY", "crry_prtial", 1, false, false, false, true)
	end
end

local function dropBall(bowler)
	destroy(bowler.ball)
	bowler.ball = nil
end

-- pose: "stance" with a ball, "throw", or false
function BowlingView.setPose(player, pose, color)
	local bowler = bowlers[player]
	if not pose then
		if bowler then
			dropBall(bowler)
			bowlers[player] = nil
			if isElement(player) then
				setPedAnimation(player)
			end
		end
		return
	elseif not isElement(player) or not isThere then
		return
	end
	if not bowler then
		bowler = {}
		bowlers[player] = bowler
	end
	if not isElement(bowler.ball) or bowler.color ~= color then
		dropBall(bowler)
		bowler.color = color
		local x, y, z = getElementPosition(player)
		bowler.ball = Hall.placeThing("bowl_ball_" .. color, x, y, z, FOLDER, TEXTURES)
	end
	if bowler.pose ~= pose or pose == "throw" then
		bowler.pose, bowler.startTick = pose, getTickCount()
		animate(player, pose)
	end
end

addEvent("bowling:pose", true)
addEventHandler("bowling:pose", resourceRoot, function(player, isReady, color)
	if isReady then
		BowlingView.setPose(player, "stance", color)
	elseif not (bowlers[player] and bowlers[player].pose == "throw") then
		BowlingView.setPose(player, false)
	end
end)

addEventHandler("onClientPedsProcessed", root, function()
	local now = getTickCount()
	for player, bowler in pairs(bowlers) do
		if not isElement(player) or isPedDead(player) or not Hall.isInside(player) then
			BowlingView.setPose(player, false)
		else
			local time = now - bowler.startTick
			if bowler.pose == "throw" and time > Bowling.RUN_TIME + FINISH_TIME and (player ~= localPlayer or not BowlingPlay.isActive()) then
				BowlingView.setPose(player, false)
			elseif isElement(bowler.ball) then
				local places = Bowling.BALL_IN_HAND
				local place = bowler.pose == "throw" and places[math.min(#places, math.floor(time / 1000 * 30 + 0.5) + 1)] or places[1]
				local x, y, z = getPedBonePosition(player, 24)
				if x then
					local _, _, rotation = getElementRotation(player)
					local cos, sin = math.cos(math.rad(rotation)), math.sin(math.rad(rotation))
					bowler.x, bowler.y, bowler.z = x + place[1] * cos - place[2] * sin, y + place[1] * sin + place[2] * cos, z + place[3]
					setElementPosition(bowler.ball, bowler.x, bowler.y, bowler.z)
				end
			end
		end
	end
end)

---- Throws

local function finishThrow(lane)
	local shown = lane.play
	if not shown then
		return
	end
	lane.play = nil
	destroy(shown.ball)
	destroy(shown.sweep)
	if isElement(shown.rollSound) then
		stopSound(shown.rollSound)
	end
	lane.shown, lane.shownTick = shown.state, getTickCount()
	showPins(lane)
	change(lane)
end

local function startThrow(lane, state)
	finishThrow(lane)
	local throw = state.throw
	local record = { sounds = {} }
	local result = Bowling.simulate(throw.pins, throw.shot, record)
	table.sort(record.sounds, function(a, b)
		return a[1] < b[1]
	end)
	lane.play = {
		startTick = getTickCount(), state = state, record = record, result = result, player = throw.player, color = throw.color, nextSound = 1,
		pinSoundTick = 0, before = Bowling.unpackPins(throw.pins), after = Bowling.unpackPins(result.pins), standing = Bowling.unpackPins(state.pins),
		isNewRack = #state.pins == 30, axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
	}
	BowlingView.setPose(throw.player, "throw", throw.color)
end

-- Where the ball of a throw is: x, y, z on the lane, or nothing before it leaves the hand
function BowlingView.getBall(shown)
	return shown.x, shown.y, shown.z
end

local function rollBall(shown, x, y)
	local moveX, moveY = x - (shown.x or x), y - (shown.y or y)
	local way = math.sqrt(moveX * moveX + moveY * moveY)
	if way < 0.0004 or way > 1 then
		return
	end
	local axisX, axisY = -moveY / way, moveX / way
	local cos, sin = math.cos(way / R), math.sin(way / R)
	for _, axis in ipairs(shown.axes) do
		local a, b, c = axis[1], axis[2], axis[3]
		local along = (axisX * a + axisY * b) * (1 - cos)
		axis[1], axis[2], axis[3] = a * cos + axisY * c * sin + axisX * along, b * cos - axisX * c * sin + axisY * along, c * cos + (axisX * b - axisY * a) * sin
	end
end

local function moveBall(lane, shown, time)
	if not shown.ball then
		-- it leaves the hand
		local bowler = bowlers[shown.player]
		if bowler and bowler.x then
			local originX, originY, originZ = Bowling.toWorld(lane.number, 0, 0)
			shown.handX, shown.handY, shown.handZ = bowler.x - originX, bowler.y - originY, bowler.z - originZ - R
			dropBall(bowler)
		end
		shown.ball = Hall.placeThing("bowl_ball_" .. shown.color, Hall.X, Hall.Y, Hall.Z + HIDDEN, FOLDER, TEXTURES)
		shown.rollSound = play("roll", lane, 0, 0, 0, true)
	end
	local list = shown.record.ball
	local frame = math.min(#list / 3 - 1, time * 100)
	local index = math.floor(frame)
	local part = frame - index
	local x, y, z = list[index * 3 + 1], list[index * 3 + 2], list[index * 3 + 3]
	if list[index * 3 + 4] then
		x, y, z = x + (list[index * 3 + 4] - x) * part, y + (list[index * 3 + 5] - y) * part, z + (list[index * 3 + 6] - z) * part
	end
	if shown.handX and time < 0.16 then -- down from the hand to the lane
		local fall = time / 0.16
		x, y, z = shown.handX + (x - shown.handX) * fall, shown.handY + (y - shown.handY) * fall, shown.handZ * (1 - fall * fall)
	elseif not shown.hasLanded then
		shown.hasLanded = true
		play("drop", lane, x, y, 0.7)
	end
	rollBall(shown, x, y)
	shown.x, shown.y, shown.z = x, y, z
	local worldX, worldY, worldZ = Bowling.toWorld(lane.number, x, y, z + R)
	local axes = shown.axes
	setElementMatrix(shown.ball, {
		{ axes[1][1], axes[1][2], axes[1][3], 0 }, { axes[2][1], axes[2][2], axes[2][3], 0 }, { axes[3][1], axes[3][2], axes[3][3], 0 }, { worldX, worldY, worldZ, 1 },
	})
	if isElement(shown.rollSound) then
		local isRolling = shown.hasLanded and y < Bowling.DECK_END
		setElementPosition(shown.rollSound, worldX, worldY, worldZ)
		setSoundVolume(shown.rollSound, isRolling and 0.55 or 0)
	end
end

local function movePins(shown, lane, time)
	for number, list in pairs(shown.record.pins) do
		local frame = math.min(#list / 6 - 1, math.floor(time * 100) - list.first)
		if frame >= 0 then
			local index = frame * 6
			shown.lying = shown.lying or {}
			shown.lying[number] = { list[index + 1], list[index + 2], list[index + 3], list[index + 4], list[index + 5], list[index + 6] }
			leanPin(lane, number, unpack(shown.lying[number]))
		end
	end
end

local function playSounds(lane, shown, time, now)
	local sounds = shown.record.sounds
	while sounds[shown.nextSound] and sounds[shown.nextSound][1] <= time do
		local _, kind, strength = unpack(sounds[shown.nextSound])
		shown.nextSound = shown.nextSound + 1
		if kind ~= "pins" then
			play(kind, lane, shown.x, shown.y, kind == "pit" and 0.35 + 0.5 * strength or 0.8)
		elseif not shown.hasCrashed and shown.result.down >= 5 then
			shown.hasCrashed = true
			play("crash", lane, 0, Bowling.FIRST_PIN, 0.5 + 0.05 * shown.result.down)
		elseif now - shown.pinSoundTick >= PIN_SOUND_GAP then
			shown.pinSoundTick = now
			play("pin" .. math.random(3), lane, 0, Bowling.FIRST_PIN, 0.25 + 0.75 * strength)
		end
	end
end

local function glide(time, from, to)
	local part = math.max(0, math.min(1, (time - from) / (to - from)))
	return part * part * (3 - 2 * part)
end

-- The machine: the board comes down, the standing pins go up, the others are swept away, the pins come down again
local function clear(lane, shown, time)
	if not shown.sweep then
		shown.sweep = Hall.placeThing("bowl_sweep", Hall.X, Hall.Y, Hall.Z + HIDDEN, FOLDER, TEXTURES)
		play("machine", lane, 0, Bowling.FIRST_PIN, 0.6)
	end
	local sweepY = SWEEP_FRONT + (SWEEP_BACK - SWEEP_FRONT) * (glide(time, 0.75, 1.35) - glide(time, 1.35, 1.75))
	local height = SWEEP_TOP * (1 - glide(time, 0, 0.35) + glide(time, 2.3, 2.6))
	if shown.sweep then
		setElementPosition(shown.sweep, Bowling.toWorld(lane.number, 0, sweepY, height))
	end
	local up, down = LIFT * glide(time, 0.35, 0.75), LIFT * (1 - glide(time, 1.75, 2.3))
	for number = 1, 10 do
		local spot = shown.after[number]
		local coming = shown.standing[number]
		if time > 1.7 then
			if coming then
				placePin(lane, number, coming[1], coming[2], FLOOR + down)
			else
				hidePin(lane, number)
			end
		elseif spot then
			placePin(lane, number, spot[1], spot[2], FLOOR + up)
		elseif shown.lying and shown.lying[number] then
			local lying = shown.lying[number]
			local y = math.max(lying[2], time > 0.75 and time < 1.36 and sweepY + 0.09 or 0)
			if y > Bowling.DECK_END + 0.08 or lying.isGone then
				lying.isGone = true
				hidePin(lane, number)
			else
				lying[2] = y
				leanPin(lane, number, unpack(lying))
			end
		else
			hidePin(lane, number)
		end
	end
end

addEventHandler("onClientPreRender", root, function()
	if not isThere then
		return
	end
	local now = getTickCount()
	for _, lane in ipairs(lanes) do
		local shown = lane.play
		if shown then
			local time = (now - shown.startTick - Bowling.RUN_TIME) / 1000
			if time >= 0 then
				local length = shown.result.time
				if time <= length + 0.05 then
					moveBall(lane, shown, time)
					movePins(shown, lane, time)
					playSounds(lane, shown, time, now)
				elseif time <= length + Bowling.CLEAR_TIME / 1000 then
					if not shown.isCleared then
						shown.isCleared = true
						destroy(shown.ball)
						if isElement(shown.rollSound) then
							stopSound(shown.rollSound)
						end
						lane.announcement = { text = shown.state.message, isGood = shown.state.isGood, tick = now }
						change(lane)
					end
					clear(lane, shown, time - length)
				else
					finishThrow(lane)
				end
			end
		end
	end
end)

---- What the server says

local function update(element)
	local state = getElementData(element, "bowling:state")
	local lane = type(state) == "table" and lanes[state.lane]
	if not lane then
		return
	end
	local isKnown = lane.element == element
	local isNewThrow = isKnown and state.throw and state.number > (lane.lastThrow or 0)
	lane.element, lane.lastThrow = element, state.number
	if isNewThrow and isThere then
		startThrow(lane, state)
	elseif lane.play and isKnown then -- somebody has left, or the game is over: that can wait until the pins have fallen
		lane.play.state = state
	else
		finishThrow(lane)
		local last = isKnown and lane.shown
		local isSameTurn = last and last.phase == state.phase and last.number == state.number and last.players[last.turn] and state.players[state.turn]
			and last.players[last.turn].player == state.players[state.turn].player
		if not isSameTurn then
			lane.shownTick = getTickCount()
		end
		lane.shown = state
		change(lane)
		if isThere then
			showPins(lane)
		end
	end
end

addEventHandler("onClientElementDataChange", root, function(key)
	if key == "bowling:state" and getElementType(source) == "bowlinglane" then
		update(source)
	end
end)

addEventHandler("onClientElementDestroy", root, function()
	if getElementType(source) ~= "bowlinglane" then
		return
	end
	for _, lane in ipairs(lanes) do
		if lane.element == source then
			finishThrow(lane)
			lane.element, lane.shown, lane.lastThrow, lane.announcement = nil, nil, nil, nil
			change(lane)
			if isThere then
				showPins(lane)
			end
		end
	end
end)

-- The own game: its state, lane, and the entry of the player. A game that is over only counts if there's no other one
function BowlingView.getOwn()
	local overLane, overEntry
	for _, lane in ipairs(lanes) do
		for _, entry in ipairs(lane.shown and lane.shown.players or {}) do
			if entry.player == localPlayer and lane.shown.phase ~= "over" then
				return lane.shown, lane, entry
			elseif entry.player == localPlayer then
				overLane, overEntry = lane, entry
			end
		end
	end
	if overLane then
		return overLane.shown, overLane, overEntry
	end
end

-- True if the player can throw now on this lane
function BowlingView.isTurn(lane)
	local state = lane.shown
	local entry = state and state.phase == "playing" and not lane.play and state.players[state.turn]
	return entry and entry.player == localPlayer or false
end

function BowlingView.isThere()
	return isThere
end

---- Coming and going

local function come()
	for _, lane in ipairs(lanes) do
		for number = 1, 10 do
			local spot = Bowling.SPOTS[number]
			local x, y, z = Bowling.toWorld(lane.number, spot[1], spot[2], FLOOR)
			lane.pins[number] = Hall.placeThing("hall_pin", x, y, z)
		end
		showPins(lane)
	end
end

local function go()
	for player in pairs(bowlers) do
		BowlingView.setPose(player, false)
	end
	for _, lane in ipairs(lanes) do
		finishThrow(lane)
		for number = 1, 10 do
			destroy(lane.pins[number])
			lane.pins[number] = nil
		end
	end
end

setTimer(function()
	local isNow = Hall.isThere()
	if isNow ~= isThere then
		isThere = isNow
		if isThere then
			come()
		else
			go()
		end
	end
end, 500, 0)

addEventHandler("onClientPlayerQuit", root, function()
	BowlingView.setPose(source, false)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	hasAnimations = engineLoadIFP("bowling/bowling.ifp", BLOCK) and true or false
	if not hasAnimations then
		outputDebugString("[Bowling] The animations couldn't be loaded.", 2)
	end
	for _, element in ipairs(getElementsByType("bowlinglane")) do
		update(element)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for player in pairs(bowlers) do
		if isElement(player) then
			setPedAnimation(player)
		end
	end
end)
