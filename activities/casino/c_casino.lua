-- The casino around the player: signs above the tables, dealers, the turning wheels, and sitting down at a game.

local PLAY_KEY = "e"
local SIGN_DISTANCE = 14
local DEALER_SKINS = { 171, 172 }
local WHEEL_MODEL, CLICKER_MODEL = 1895, 1898
local WHEELS_CENTER = { 1940.6, 987.4, 992.9, 6 } -- x, y, z, radius of the three wheels of the interior
local WHEEL_TURNS = 5
local TICK_INTERVAL = 45

Screens = {} -- [kind] = { onOpen, onState(old, new), draw, onKey, onClose }, filled by the file of each game
Play = nil -- while playing: { game, seat, state, ends = tick when the phase ends, message, messageTick }

local isInCasino = false
local nearest
local peds, wheels = {}, {} -- wheels[game ID] = { element, clicker, angle, spin }

---- Dealers

-- x, y: next to the middle of the table, turn: which way they look
local DEALER_PLACES = {
	blackjack = { 0, 0.45, 180, "cards_loop" },
	roulette = { 1.45, -0.3, 90, "Roulette_loop" },
	wheel = { 1.35, -0.25, 180, "wof" },
}

local function animateDealer(ped)
	setPedAnimation(ped, "CASINO", peds[ped], -1, true, false, false)
end

local function createDealers()
	for index, game in ipairs(Casino.games) do
		local place = DEALER_PLACES[game.kind]
		if place then
			local x, y = Casino.getOffsetPosition(game, place[1], place[2])
			local ped = createPed(DEALER_SKINS[index % #DEALER_SKINS + 1], x, y, 992.47, (game.rotation + place[3]) % 360)
			if ped then
				setElementInterior(ped, Casino.INTERIOR)
				setElementDimension(ped, Casino.DIMENSION)
				setElementFrozen(ped, true)
				peds[ped] = place[4]
				animateDealer(ped)
				addEventHandler("onClientPedDamage", ped, function() cancelEvent() end)
				addEventHandler("onClientElementStreamIn", ped, function() animateDealer(source) end)
			end
		end
	end
end

---- The wheels of fortune. The ones of the interior can't move, so they are replaced while the player is here.

local PART = 360 / #Casino.WHEEL_PARTS

-- How far a part is from the top of the wheel, clockwise. The parts of the model aren't exactly the same size.
function Casino.getPartAngle(part)
	local angle = 0.9 + (part - 1) * PART
	return angle - 1 - math.cos(math.rad(angle - 150))
end

local function createWheels()
	removeWorldModel(WHEEL_MODEL, WHEELS_CENTER[4], WHEELS_CENTER[1], WHEELS_CENTER[2], WHEELS_CENTER[3], Casino.INTERIOR)
	for _, game in ipairs(Casino.games) do
		if game.kind == "wheel" then
			local x, y = Casino.getOffsetPosition(game, -0.015, -0.1)
			local wheel = { game = game, angle = 0, element = createObject(WHEEL_MODEL, game.x, game.y, game.z, 0, 0, game.rotation),
				clicker = createObject(CLICKER_MODEL, x, y, game.z + 1.03, 0, 0, game.rotation) }
			for _, element in ipairs({ wheel.element, wheel.clicker }) do
				setElementInterior(element, Casino.INTERIOR)
				setElementDimension(element, Casino.DIMENSION)
			end
			wheels[game.id] = wheel
		end
	end
end

-- The part that is at the top now
function Casino.getTopPart(gameID)
	local angle = wheels[gameID] and wheels[gameID].angle or 0
	local top, best = 1, 360
	for part = 1, #Casino.WHEEL_PARTS do
		local distance = math.abs((Casino.getPartAngle(part) + angle + 180) % 360 - 180)
		if distance < best then
			top, best = part, distance
		end
	end
	return top
end

function Casino.isWheelTurning(gameID)
	return wheels[gameID] ~= nil and wheels[gameID].spin ~= nil
end

addEvent("casino:wheel", true)
addEventHandler("casino:wheel", resourceRoot, function(gameID, part)
	local wheel = wheels[gameID]
	if wheel then
		local target = -Casino.getPartAngle(part) + math.random(-20, 20) / 10
		local distance = (target - wheel.angle) % 360 + 360 * WHEEL_TURNS
		wheel.spin = { start = getTickCount(), from = wheel.angle, distance = distance, time = Casino.ROUND.wheel.spin - 1000 }
	end
end)

local function turnWheels()
	for gameID, wheel in pairs(wheels) do
		local spin = wheel.spin
		if spin then
			local progress = math.min(1, (getTickCount() - spin.start) / spin.time)
			local part = Casino.getTopPart(gameID)
			wheel.angle = (spin.from + spin.distance * (1 - (1 - progress) ^ 3)) % 360
			setElementRotation(wheel.element, 0, wheel.angle, wheel.game.rotation)
			if part ~= Casino.getTopPart(gameID) and getTickCount() - (wheel.lastTick or 0) > TICK_INTERVAL then
				wheel.lastTick = getTickCount()
				local sound = playSound3D("casino/files/tick.wav", wheel.game.x, wheel.game.y, wheel.game.z)
				if sound then
					setElementInterior(sound, Casino.INTERIOR)
					setElementDimension(sound, Casino.DIMENSION)
					setSoundMaxDistance(sound, 20)
				end
			end
			if progress == 1 then
				wheel.spin = nil
			end
		end
	end
end

---- Signs

local function getLimitText(game)
	if game.kind == "slots" then
		return ("$%d - $%s"):format(Casino.SLOT_BETS[1], UI.money(Casino.SLOT_BETS[#Casino.SLOT_BETS]))
	end
	return ("$%s - $%s"):format(UI.money(game.limits.min), UI.money(game.limits.max))
end

local function drawText(text, x, y, size, color)
	dxDrawText(text, x + 1, y + 1, x + 1, y + 1, tocolor(0, 0, 0, 200), size, "default-bold", "center", "center")
	dxDrawText(text, x, y, x, y, color, size, "default-bold", "center", "center")
end

local function drawCasino()
	turnWheels()
	if Play then
		return
	end
	local screenWidth, screenHeight = guiGetScreenSize()
	local playerX, playerY = getElementPosition(localPlayer)
	for _, game in ipairs(Casino.games) do
		if game.kind ~= "slots" and getDistanceBetweenPoints2D(playerX, playerY, game.x, game.y) < SIGN_DISTANCE then
			local x, y = getScreenFromWorldPosition(game.x, game.y, game.z + 1.35, 0.1)
			if x then
				drawText(Casino.KINDS[game.kind].name .. (game.isHigh and " - high roller" or ""), x, y - 9, 1.2, game.isHigh and tocolor(255, 194, 14) or tocolor(255, 255, 255))
				drawText(getLimitText(game), x, y + 9, 1, tocolor(200, 200, 200))
			end
		end
	end
	if nearest and not getElementData(localPlayer, "exclusiveGUI") then
		drawText(("Press %s to play: %s (%s)"):format(PLAY_KEY:upper(), Casino.KINDS[nearest.kind].name, getLimitText(nearest)),
			screenWidth / 2, screenHeight * 0.85, 1.5, tocolor(255, 255, 255))
	end
end

---- Playing

local function sitDown()
	if nearest and not Play and not isChatBoxInputActive() and not isConsoleActive() and not guiGetInputEnabled() and not isCursorShowing()
			and not getElementData(localPlayer, "exclusiveGUI") then
		triggerServerEvent("casino:join", resourceRoot, nearest.id)
	end
end

function Casino.standUp()
	triggerServerEvent("casino:leave", resourceRoot)
end

local function drawPlay()
	UI.begin()
	Screens[Play.game.kind].draw()
	if Play.message and getTickCount() - Play.messageTick < 3500 then
		UI.rect(560, 70, 800, 52, tocolor(120, 20, 28, 240))
		UI.text(Play.message, 560, 70, 800, 52, 18, UI.WHITE, "center")
	end
end

local function onKey(key, isPressed)
	if not isPressed or isChatBoxInputActive() or isConsoleActive() then
		return
	end
	if key == "escape" then
		cancelEvent()
		Casino.standUp()
	elseif key == "mouse1" or key == "mouse2" then
		UI.click(key == "mouse2")
	elseif Screens[Play.game.kind].onKey then
		Screens[Play.game.kind].onKey(key)
	end
end

local function close()
	if not Play then
		return
	end
	local screen = Screens[Play.game.kind]
	if screen.onClose then
		screen.onClose()
	end
	Play = nil
	removeEventHandler("onClientRender", root, drawPlay)
	removeEventHandler("onClientKey", root, onKey)
	UI.unload()
	showCursor(false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

addEvent("casino:state", true)
addEventHandler("casino:state", resourceRoot, function(gameID, seat, state)
	local game = Casino.games[gameID]
	local isNew = not Play
	if isNew then
		Play = { game = game, seat = seat, state = state }
		UI.load()
		setElementData(localPlayer, "exclusiveGUI", true, false)
		showCursor(true)
		addEventHandler("onClientRender", root, drawPlay)
		addEventHandler("onClientKey", root, onKey)
	end
	local old = Play.state
	Play.seat, Play.state = seat, state
	Play.ends = getTickCount() + state.left
	local screen = Screens[game.kind]
	if isNew and screen.onOpen then
		screen.onOpen()
	end
	screen.onState(old, state, isNew)
end)

addEvent("casino:message", true)
addEventHandler("casino:message", resourceRoot, function(text)
	if Play then
		Play.message, Play.messageTick = text, getTickCount()
	end
end)

addEvent("casino:left", true)
addEventHandler("casino:left", resourceRoot, close)

---- Coming in and going out

local function goOut()
	isInCasino, nearest = false, nil
	removeEventHandler("onClientRender", root, drawCasino)
	unbindKey(PLAY_KEY, "down", sitDown)
	close()
	restoreWorldModel(WHEEL_MODEL, WHEELS_CENTER[4], WHEELS_CENTER[1], WHEELS_CENTER[2], WHEELS_CENTER[3], Casino.INTERIOR)
	for _, wheel in pairs(wheels) do
		destroyElement(wheel.element)
		destroyElement(wheel.clicker)
	end
	for ped in pairs(peds) do
		if isElement(ped) then
			destroyElement(ped)
		end
	end
	wheels, peds = {}, {}
end

local function comeIn()
	isInCasino = true
	createDealers()
	createWheels()
	addEventHandler("onClientRender", root, drawCasino)
	bindKey(PLAY_KEY, "down", sitDown)
end

local function findNearest()
	nearest = nil
	if Play or isPedDead(localPlayer) or isPedInVehicle(localPlayer) then
		return
	end
	local best = 1
	for _, game in ipairs(Casino.games) do
		local distance = Casino.getDistance(localPlayer, game) / Casino.KINDS[game.kind].reach
		if distance <= best then
			nearest, best = game, distance
		end
	end
end

setTimer(function()
	local isHere = getElementData(localPlayer, "loggedin") == 1 and Casino.isInside(localPlayer)
	if isHere ~= isInCasino then
		if isHere then
			comeIn()
		else
			goOut()
		end
	end
	if isInCasino then
		findNearest()
	end
end, 250, 0)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if isInCasino then
		goOut()
	end
end)
