--[[
	Playing on the arcade machines. The games are drawn on a picture of 256 x 256 pixels that hangs on the screen of the machine.
	Machines without a player show the title, the best scores and the game played by the machine itself.

	A game: see c_game_monkey.lua. input for its step: x, y = -1, 0 or 1 (y 1 is down), isFiring, pressed = { "left", "fire", ... }
]]

local SIZE = Pixel.SIZE
local STEP = 1000 / 60 -- milliseconds
local MAX_STEPS = 5 -- in one frame, a slow computer makes the game slower then
local SEARCH_INTERVAL, SEARCH_DISTANCE = 1000, 16
local SCORE_INTERVAL = 3000
local ANSWER_TIME = 6000
local READY_TIME, OVER_TIME = 1700, 900 -- before the game starts, before a new coin is possible
local BLOCK, POSE = "verdant_arcade", "arcade_play"
local FILES = "arcade/sounds/"

-- The screen in the machine, in metres from its middle: x, y, z of the upper and the lower edge, the width, the way out of the screen
local SCREENS = {
	[2681] = { x = 0.0425, top = { 0.178, 1.317 }, bottom = { -0.110, 0.954 }, width = 0.463 },
	[2778] = { x = 0.0430, top = { 0.185, 1.317 }, bottom = { -0.104, 0.954 }, width = 0.462 },
}
SCREENS[2872], SCREENS[2779] = SCREENS[2681], SCREENS[2778]
local OUT_Y, OUT_Z = -0.783, 0.622
local GAP = 0.012 -- in front of the glass
local STAND_Y = -0.80
local CAMERA_DISTANCE = 0.62
local SCREEN_PART = 0.86 -- of the height of the player's own screen

-- What a machine without a player shows, one after the other
local SHOW = { { "title", 7000 }, { "scores", 6000 }, { "demo", 16000 } }

local VOLUMES = { shot = 0.25, bullet = 0.3, hit = 0.35, pick = 0.45, switch = 0.4 }
local MUSIC_VOLUME, ENGINE_VOLUME, WATCH_VOLUME = 0.3, 0.16, 0.35
local WATCH_DISTANCE = 9

local machines = {} -- near the player: { object =, name =, model =, x =, y =, z = }
local shows = {} -- [game] = { picture =, demo =, steps =, part =, since = }
local watched = {} -- [player] = { picture =, sound =, drawnTick = }
local own
local shader
local hasAnimations = false
local held = {}

local KEYS = {
	arrow_l = "left", arrow_r = "right", arrow_u = "up", arrow_d = "down", a = "left", d = "right", w = "up", s = "down",
	space = "fire", mouse1 = "fire", lctrl = "fire",
}

---- Machines

local function getWorldPlace(object, x, y, z)
	local matrix = getElementMatrix(object)
	return x * matrix[1][1] + y * matrix[2][1] + z * matrix[3][1] + matrix[4][1], x * matrix[1][2] + y * matrix[2][2] + z * matrix[3][2] + matrix[4][2],
		x * matrix[1][3] + y * matrix[2][3] + z * matrix[3][3] + matrix[4][3]
end

-- Where the picture hangs, and the camera of the player
local function measure(machine)
	local screen, object = SCREENS[machine.model], machine.object
	local topY, topZ = screen.top[1] + OUT_Y * GAP, screen.top[2] + OUT_Z * GAP
	local bottomY, bottomZ = screen.bottom[1] + OUT_Y * GAP, screen.bottom[2] + OUT_Z * GAP
	local middleY, middleZ = (topY + bottomY) / 2, (topZ + bottomZ) / 2
	machine.top = { getWorldPlace(object, screen.x, topY, topZ) }
	machine.bottom = { getWorldPlace(object, screen.x, bottomY, bottomZ) }
	machine.middle = { getWorldPlace(object, screen.x, middleY, middleZ) }
	machine.camera = { getWorldPlace(object, screen.x, middleY + OUT_Y * CAMERA_DISTANCE, middleZ + OUT_Z * CAMERA_DISTANCE) }
	machine.stand = { getWorldPlace(object, screen.x, STAND_Y, 1) }
	machine.width = screen.width
end

local function getPlaying(player)
	local data = getElementData(player, "arcade:playing")
	return type(data) == "table" and data or nil
end

-- The player at a machine, not the local one
local function getUser(machine)
	for player in pairs(watched) do
		local data = isElement(player) and getPlaying(player)
		if data and math.abs(data.x - machine.x) + math.abs(data.y - machine.y) + math.abs(data.z - machine.z) < 0.5 then
			return player, data
		end
	end
	return nil
end

setTimer(function()
	local x, y, z = getElementPosition(localPlayer)
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	local list = {}
	if getElementData(localPlayer, "loggedin") == 1 then
		for _, object in ipairs(getElementsByType("object", root, true)) do
			local model = getElementModel(object)
			local name = Arcade.MODELS[model]
			if name and getElementInterior(object) == interior and getElementDimension(object) == dimension then
				local objectX, objectY, objectZ = getElementPosition(object)
				if getDistanceBetweenPoints3D(x, y, z, objectX, objectY, objectZ) < SEARCH_DISTANCE then
					local machine = { object = object, model = model, name = name, x = objectX, y = objectY, z = objectZ }
					measure(machine)
					table.insert(list, machine)
				end
			end
		end
	end
	machines = list
end, SEARCH_INTERVAL, 0)

---- Sounds

local function play(name, volume)
	local sound = playSound(FILES .. name .. ".wav", false)
	if sound then
		setSoundVolume(sound, volume or VOLUMES[name] or 0.55)
	end
end

local function stopLoops()
	for _, key in ipairs({ "music", "engine" }) do
		if isElement(own[key]) then
			stopSound(own[key])
		end
		own[key] = nil
	end
end

local function startLoops()
	own.music = playSound(FILES .. "music_" .. own.name .. ".wav", true) or nil
	if own.music then
		setSoundVolume(own.music, MUSIC_VOLUME)
	end
	if Arcade.GAMES[own.name].getEngine then
		own.engine = playSound(FILES .. "engine.wav", true) or nil
		if own.engine then
			setSoundVolume(own.engine, ENGINE_VOLUME)
		end
	end
end

---- Stepping up to a machine and going away

local function getPriceText()
	return Hall.isInside(localPlayer) and " ($" .. Arcade.PRICE .. ")" or ""
end

local function insertCoin()
	own.phase, own.since, own.place = "coin", getTickCount(), nil
	triggerServerEvent("arcade:start", resourceRoot, own.name, own.machine.x, own.machine.y, own.machine.z)
end

local function start(machine)
	if own or not isElement(machine.object) or isPedDead(localPlayer) or isPedInVehicle(localPlayer) then
		return
	end
	own = { machine = machine, name = machine.name, alpha = getElementAlpha(localPlayer), passed = 0, pressed = {}, sentScore = 0, sentTick = 0 }
	own.picture = dxCreateRenderTarget(SIZE, SIZE, false) or nil
	if not own.picture then
		own = nil
		outputChatBox("The screen of the machine doesn't work, your video memory is full.", 255, 90, 90)
		return
	end
	held = {}
	shader = shader or dxCreateShader("arcade/crt.fx") or false
	if shader then
		dxSetShaderValue(shader, "gPicture", own.picture)
	end
	local _, _, z = getElementPosition(localPlayer)
	local _, _, rotation = getElementRotation(machine.object)
	setElementPosition(localPlayer, machine.stand[1], machine.stand[2], z)
	setElementRotation(localPlayer, 0, 0, rotation, "default", true)
	toggleAllControls(false, true, false)
	setElementFrozen(localPlayer, true)
	setElementAlpha(localPlayer, 0)
	Hall.setQuiet(true)
	insertCoin()
end

local function release()
	stopLoops()
	destroyElement(own.picture)
	setElementAlpha(localPlayer, own.alpha)
	setElementFrozen(localPlayer, false)
	toggleAllControls(true)
	setCameraTarget(localPlayer)
	Hall.setQuiet(false)
	own = nil
end

local function stop()
	if own.phase == "play" then -- the points so far still count
		triggerServerEvent("arcade:over", resourceRoot, math.floor(own.game.score))
	end
	triggerServerEvent("arcade:leave", resourceRoot)
	release()
end

addEvent("arcade:begin", true)
addEventHandler("arcade:begin", resourceRoot, function(isAllowed)
	if not own or own.phase ~= "coin" then
		if isAllowed then
			triggerServerEvent("arcade:leave", resourceRoot)
		end
	elseif isAllowed then
		own.phase, own.since = "ready", getTickCount()
		own.game = Arcade.GAMES[own.name].create()
		own.sentScore = 0
		play("coin")
		setTimer(function()
			if own and own.phase == "ready" then
				play("ready", 0.4)
			end
		end, 450, 1)
	elseif own.game then
		own.phase = "over"
	else
		stop()
	end
end)

addEvent("arcade:result", true)
addEventHandler("arcade:result", resourceRoot, function(place)
	if own and own.phase == "over" and place then
		own.place = place
		play("win", 0.5)
	end
end)

local function endGame()
	own.phase, own.since = "over", getTickCount()
	stopLoops()
	play("over", 0.5)
	triggerServerEvent("arcade:over", resourceRoot, math.floor(own.game.score))
end

---- Keys

local function isBusyElsewhere()
	return isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() or isCursorShowing()
end

addEventHandler("onClientKey", root, function(key, isDown)
	if not own then
		return
	end
	local name = KEYS[key]
	if name and not isDown then
		held[key] = nil
	end
	if isBusyElsewhere() then
		return
	end
	if name then
		cancelEvent()
		if isDown then
			held[key] = name
			if own.phase == "play" and #own.pressed < 6 then
				table.insert(own.pressed, name)
			end
		end
	elseif key == "backspace" or key == "e" or key == "enter" then
		cancelEvent()
		if not isDown then
			return
		elseif key == "backspace" then
			if own.phase ~= "coin" then
				stop()
			end
		elseif own.phase == "over" and getTickCount() - own.since > OVER_TIME then
			insertCoin()
		end
	end
end)

local function getInput()
	local input = { x = 0, y = 0, isFiring = false, pressed = own.pressed }
	local sides = {}
	for _, name in pairs(held) do
		sides[name] = true
	end
	input.x = (sides.right and 1 or 0) - (sides.left and 1 or 0)
	input.y = (sides.down and 1 or 0) - (sides.up and 1 or 0)
	input.isFiring = sides.fire == true
	return input
end

---- Pictures

local DARK = Pixel.color(0, 0, 0, 175)
local RANK_COLORS = { Pixel.YELLOW, Pixel.WHITE, Pixel.WHITE, Pixel.WHITE, Pixel.WHITE }

local function isBlinking()
	return getTickCount() % 1000 < 620
end

local function shorten(name, length)
	return #name > length and name:sub(1, length - 1) .. "." or name
end

local function drawScores(name, top, place)
	local all = getElementData(resourceRoot, "arcade:records")
	local list = type(all) == "table" and all[name] or {}
	for index = 1, Arcade.MAX_RECORDS do
		local record, y = list[index], top + (index - 1) * 17
		local color = place == index and (isBlinking() and Pixel.PINK or Pixel.WHITE) or RANK_COLORS[index]
		Pixel.text(index .. ".", 22, y, color, 1)
		Pixel.text(record and shorten(record.name, 20) or "-", 42, y, color, 1)
		Pixel.text(record and Pixel.formatScore(record.score) or "", SIZE - 22, y, color, 1, "right")
	end
end

local function drawCoinText()
	if isBlinking() then
		Pixel.title("Insert coin", SIZE / 2, 226, Pixel.YELLOW, 2)
	end
end

local function drawShow(name, show)
	local info = Arcade.GAMES[name]
	local part = SHOW[show.part][1]
	if part == "title" then
		info.drawTitle(show.steps)
	elseif part == "scores" then
		Pixel.rect(0, 0, SIZE, SIZE, Pixel.color(14, 12, 34))
		Pixel.rect(0, 0, SIZE, 4, Pixel.PINK)
		Pixel.rect(0, SIZE - 4, SIZE, 4, Pixel.BLUE)
		Pixel.title(info.name, SIZE / 2, 28, Pixel.WHITE, 2)
		Pixel.text("Best scores", SIZE / 2, 62, Pixel.PINK, 2, "center")
		drawScores(name, 100)
	else
		show.demo:draw()
	end
	drawCoinText()
end

local function drawOwn()
	local info, now = Arcade.GAMES[own.name], getTickCount()
	if own.phase == "coin" then
		info.drawTitle(math.floor(now / STEP))
		Pixel.title("Please wait", SIZE / 2, 226, Pixel.WHITE, 2)
		return
	end
	own.game:draw()
	if own.phase == "ready" then
		Pixel.rect(0, 92, SIZE, 30 + #info.keys * 18, DARK)
		Pixel.title("Get ready!", SIZE / 2, 100, Pixel.YELLOW, 2)
		for index, key in ipairs(info.keys) do
			Pixel.text(key[1], SIZE / 2 - 8, 106 + index * 16, Pixel.BLUE, 1, "right")
			Pixel.text(key[2], SIZE / 2 + 8, 106 + index * 16, Pixel.WHITE, 1)
		end
	elseif own.phase == "over" then
		Pixel.rect(0, 0, SIZE, SIZE, Pixel.color(6, 5, 18, 222))
		Pixel.title("Game over", SIZE / 2, 26, Pixel.RED, 3)
		Pixel.title(Pixel.formatScore(own.game.score), SIZE / 2, 62, Pixel.YELLOW, 3)
		Pixel.text(own.place == 1 and "New best score!" or own.place and "You're in the list!" or "Best scores", SIZE / 2, 98, own.place and Pixel.PINK or Pixel.GRAY, 1, "center")
		drawScores(own.name, 118, own.place)
		if isBlinking() then
			Pixel.text("E: play again" .. getPriceText(), SIZE / 2, 218, Pixel.WHITE, 1, "center")
		end
		Pixel.text("Backspace: leave", SIZE / 2, 234, Pixel.GRAY, 1, "center")
	elseif isBusyElsewhere() then
		Pixel.rect(0, 0, SIZE, SIZE, DARK)
		Pixel.title("Pause", SIZE / 2, 116, Pixel.WHITE, 3)
	end
end

local function drawWatched(player, data)
	Arcade.GAMES[data.game].drawTitle(math.floor(getTickCount() / STEP))
	Pixel.rect(0, 172, SIZE, 68, DARK)
	Pixel.text("Now playing", SIZE / 2, 180, Pixel.PINK, 1, "center")
	Pixel.text(shorten((getPlayerName(player):gsub("_", " ")), 20), SIZE / 2, 194, Pixel.WHITE, 2, "center")
	Pixel.text(Pixel.formatScore(data.score), SIZE / 2, 216, Pixel.YELLOW, 2, "center")
end

local function drawOn(picture, draw, ...)
	dxSetRenderTarget(picture, true)
	draw(...)
	dxSetRenderTarget()
end

local function hang(machine, material)
	local top, bottom, middle, camera = machine.top, machine.bottom, machine.middle, machine.camera
	dxDrawMaterialLine3D(top[1], top[2], top[3], bottom[1], bottom[2], bottom[3], material, machine.width, Pixel.WHITE, camera[1] * 2 - middle[1], camera[2] * 2 - middle[2],
		camera[3] * 2 - middle[3])
end

---- Every frame

-- Each game has one show for all its machines. Only one of them is drawn in a frame
local function moveShows(passed)
	local names = {}
	for _, machine in ipairs(machines) do
		names[machine.name] = true
	end
	local now = getTickCount()
	local chosen
	for name, info in pairs(Arcade.GAMES) do
		local show = shows[name]
		if not names[name] then
			if show then
				if isElement(show.picture) then
					destroyElement(show.picture)
				end
				shows[name] = nil
			end
		else
			if not show then
				show = { picture = dxCreateRenderTarget(SIZE, SIZE, false) or nil, steps = 0, part = 1, since = now - math.random(0, 5000), passed = 0, drawnTick = 0 }
				shows[name] = show
			end
			if now - show.since > SHOW[show.part][2] then
				show.part, show.since = show.part % #SHOW + 1, now
				if SHOW[show.part][1] == "demo" then
					show.demo = info.create()
				end
			end
			show.passed = math.min(show.passed + passed, MAX_STEPS * STEP)
			while show.passed >= STEP do
				show.passed = show.passed - STEP
				show.steps = show.steps + 1
				if SHOW[show.part][1] == "demo" then
					if show.demo.isOver then
						show.demo = info.create()
					end
					show.demo:update(show.demo:think())
					show.demo.sounds = {}
				end
			end
			if show.picture and (not chosen or show.drawnTick < shows[chosen].drawnTick) then
				chosen = name
			end
		end
	end
	if chosen then
		shows[chosen].drawnTick = now
		drawOn(shows[chosen].picture, drawShow, chosen, shows[chosen])
	end
end

local function moveOwn(passed)
	local now = getTickCount()
	local machine = own.machine
	local x, y, z = getElementPosition(localPlayer)
	if isPedDead(localPlayer) or not isElement(machine.object) or getElementDimension(machine.object) ~= getElementDimension(localPlayer)
		or getElementInterior(machine.object) ~= getElementInterior(localPlayer) or getDistanceBetweenPoints3D(x, y, z, machine.x, machine.y, machine.z) > Arcade.REACH
		or own.phase == "coin" and now - own.since > ANSWER_TIME then
		stop()
		return
	end
	if own.phase == "ready" and now - own.since > READY_TIME then
		own.phase, own.passed, own.pressed = "play", 0, {}
		startLoops()
	elseif own.phase == "play" then
		local game = own.game
		if isBusyElsewhere() then
			held, own.pressed, own.passed = {}, {}, 0
		else
			own.passed = math.min(own.passed + passed, MAX_STEPS * STEP)
			while own.passed >= STEP and not game.isOver do
				own.passed = own.passed - STEP
				game:update(getInput())
				own.pressed = {}
			end
			local isPlayed = {}
			for index, name in ipairs(game.sounds) do
				if not isPlayed[name] then
					isPlayed[name] = true
					play(name)
				end
				game.sounds[index] = nil
			end
			if isElement(own.engine) then
				setSoundSpeed(own.engine, 0.6 + Arcade.GAMES[own.name].getEngine(game) * 1.5)
			end
		end
		if game.isOver then
			endGame()
		elseif now - own.sentTick > SCORE_INTERVAL and math.floor(game.score) ~= own.sentScore then
			own.sentTick, own.sentScore = now, math.floor(game.score)
			triggerServerEvent("arcade:score", resourceRoot, own.sentScore)
		end
	end
	drawOn(own.picture, drawOwn)
	local width, height = guiGetScreenSize()
	local view = math.tan(math.atan(machine.width / 2 / CAMERA_DISTANCE / SCREEN_PART)) * width / height
	setCameraMatrix(machine.camera[1], machine.camera[2], machine.camera[3], machine.middle[1], machine.middle[2], machine.middle[3], 0, math.deg(math.atan(view)) * 2)
	hang(machine, shader or own.picture)
end

addEventHandler("onClientPreRender", root, function(passed)
	if own then
		moveOwn(passed)
		return
	end
	if not machines[1] then
		if next(shows) then
			moveShows(passed) -- throws the pictures away
		end
		return
	end
	moveShows(passed)
	local now = getTickCount()
	for _, machine in ipairs(machines) do
		local player, data = getUser(machine)
		local info = player and watched[player]
		if info then
			info.picture = info.picture or dxCreateRenderTarget(SIZE, SIZE, false) or nil
			if info.picture and now - (info.drawnTick or 0) > 100 then
				info.drawnTick = now
				drawOn(info.picture, drawWatched, player, data)
			end
		end
		local picture = info and info.picture or shows[machine.name] and shows[machine.name].picture
		if picture then
			hang(machine, picture)
		end
	end
end)

---- The others: how they stand there and what one hears

local function animate(player)
	if player ~= localPlayer and isElementStreamedIn(player) then
		if hasAnimations then
			setPedAnimation(player, BLOCK, POSE, -1, true, false, false, false, 250)
		else
			setPedAnimation(player, "CASINO", "slot_wait", -1, true, false, false, false)
		end
	end
end

local function forget(player)
	local info = watched[player]
	if info then
		for _, key in ipairs({ "picture", "sound" }) do
			if isElement(info[key]) then
				destroyElement(info[key])
			end
		end
		watched[player] = nil
		if isElement(player) then
			setPedAnimation(player)
		end
	end
end

local function watch(player)
	local data = player ~= localPlayer and getPlaying(player)
	if not data or not Arcade.GAMES[data.game] then
		forget(player)
	elseif not watched[player] then
		local info = {}
		watched[player] = info
		info.sound = playSound3D(FILES .. "music_" .. data.game .. ".wav", data.x, data.y, data.z + 1, true) or nil
		if info.sound then
			setElementInterior(info.sound, getElementInterior(player))
			setElementDimension(info.sound, getElementDimension(player))
			setSoundMaxDistance(info.sound, WATCH_DISTANCE)
			setSoundMinDistance(info.sound, 1.5)
			setSoundVolume(info.sound, WATCH_VOLUME)
		end
		animate(player)
	end
end

addEventHandler("onClientElementDataChange", root, function(key)
	if key == "arcade:playing" and getElementType(source) == "player" then
		watch(source)
	end
end)

addEventHandler("onClientElementStreamIn", root, function()
	if watched[source] then
		animate(source)
	end
end)

addEventHandler("onClientPlayerQuit", root, function()
	forget(source)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	hasAnimations = engineLoadIFP("arcade/arcade.ifp", BLOCK) and true or false
	if not hasAnimations then
		outputDebugString("[Arcade] The animation couldn't be loaded.", 2)
	end
	for _, player in ipairs(getElementsByType("player")) do
		watch(player)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if own then
		release()
	end
	for player in pairs(watched) do
		if isElement(player) then
			setPedAnimation(player)
		end
	end
end)

ParkPrompt.add(function(x, y, z)
	if own then
		return nil
	end
	local best, bestDistance
	for _, machine in ipairs(machines) do
		local distance = getDistanceBetweenPoints2D(x, y, machine.stand[1], machine.stand[2])
		if distance < 0.9 and math.abs(z - machine.stand[3]) < 1.5 and (not best or distance < bestDistance) and isElement(machine.object) and not getUser(machine) then
			best, bestDistance = machine, distance
		end
	end
	if not best then
		return nil
	end
	return { best.middle[1], best.middle[2], best.middle[3], text = "Play " .. Arcade.GAMES[best.name].name .. getPriceText(), radius = 2.4, action = function()
		start(best)
	end }
end, true)
