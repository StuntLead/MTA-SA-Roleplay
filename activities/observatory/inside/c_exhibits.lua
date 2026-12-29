--[[
	What there is to do inside: prompts at the desks, seats and the big telescope, cards at the things in the museum, the
	scale, the planets that go around the Sun under the ceiling, and the cafe with its window.
]]

local INFO_DISTANCE = 1.95
local SEAT_DISTANCE = 1.15
local SCALE_TIME = 15000

---- Cards in the museum

local EXHIBITS = { -- { x, y, name, text, detail }
	{ -5.6, 18.9, "Rock from the Moon", "It's 3.9 billion years old, and older than almost every stone on Earth. There is no wind up there, so it still has sharp edges.", "Weight: 4 kilograms   |   Please don't lick it" },
	{ 5.6, 18.9, "Rock from Mars", "Nobody has been there to fetch it. Something hit Mars so hard that pieces flew into space, and this one fell down in Bone County.", "The red colour is rust" },
	{ 0, 22.6, "Rocket", "A rocket has to fly at 11 kilometres per second to leave the Earth. In San Andreas, some people use much smaller ones for cars.", "Los Santos to San Fierro in less than a second" },
	{ -5.6, 22.8, "Jetpack", "It was built in Area 69 and has never been seen in public. The engineers say that it's lost, and they don't want to talk about it.", "Flying time: about half a minute, or for ever" },
	{ 5.6, 22.8, "Seat of an astronaut", "At the start of a rocket everything is three times as heavy. Astronauts lie on their backs, so that the blood stays in the head.", "The start takes eight and a half minutes" },
	{ -6.2, 27.6, "Mission control", "In 1969 all computers of the Moon flight together could do less than the phone in your pocket. The radar still works.", "Green: planes   |   Red: nobody knows" },
	{ 5.6, 27.8, "Radio telescope", "It doesn't look, it listens. Black holes, dead stars and the first light of the universe all send radio waves.", "It also gets K-DST quite well" },
	{ 0, 30.4, "An empty case", "It waits for the first meteorite of Los Santos. If one ever comes down here, the observatory wants to have it.", "Keep your eyes on the sky" },
	{ -5.6, 33.4, "Crate from Area 69", "It was found in the desert, and it hums at night. The army says that it's a weather balloon. The box says that nobody should open it.", "Please don't open it" },
}

local function drawCard(name, text, detail)
	local width = SportUI.start()
	local left, top = width / 2 - 350, 880
	SportUI.panel(left, top, 700, 132, 226, SkyView.GOLD, SkyView.SKYBLUE)
	SportUI.text(name, left + 24, top + 10, 460, 38, SkyView.GOLD, 25)
	SportUI.text("Space Museum", left + 460, top + 10, 216, 38, SportUI.GRAY, 14, "right")
	SportUI.text(text, left + 24, top + 48, 652, 46, SportUI.WHITE, 16, "left", "top", true)
	SportUI.text(detail, left + 24, top + 100, 652, 24, SkyView.SKYBLUE, 14)
end

---- The scale

local GRAVITY = { { "Moon", 0.166 }, { "Mars", 0.378 }, { "Venus", 0.905 }, { "Earth", 1 }, { "Saturn", 1.06 }, { "Neptune", 1.14 }, { "Jupiter", 2.53 }, { "Sun", 27.9 } }
local scaleEnd

local function drawScale()
	local weight = tonumber(getElementData(localPlayer, "weight")) or 75
	local width = SportUI.start()
	local left, top = width / 2 - 270, 560
	SportUI.panel(left, top, 540, 440, 236, SkyView.GOLD, SkyView.SKYBLUE)
	SportUI.text("Your weight in space", left + 28, top + 14, 484, 44, SkyView.GOLD, 27)
	for index, place in ipairs(GRAVITY) do
		local y = top + 24 + index * 43
		SportUI.text(place[1], left + 28, y, 130, 36, SportUI.WHITE, 19)
		SportUI.box(left + 150, y + 14, 240, 8, SportUI.WHITE, 24)
		SportUI.box(left + 150, y + 14, 240 * math.min(1, place[2] / 2.6), 8, place[1] == "Earth" and SkyView.GOLD or SkyView.SKYBLUE)
		SportUI.text(string.format("%.0f kg", weight * place[2]), left + 392, y, 120, 36, SportUI.WHITE, 20, "right")
	end
	SportUI.text("On the Moon you could jump over a car.", left + 28, top + 408, 484, 24, SportUI.GRAY, 14)
end

---- The planets under the ceiling. They are drawn as those outside, only small

local MIDDLE = { 0, 30.4, 4.55 }
local SUN_SIZE = 0.42
local orbits = {}
local sun

for index, planet in ipairs(Observatory.PLANETS) do
	orbits[index] = {
		name = planet.name, map = planet.map, turn = planet.turn * 1.4, tilt = planet.tilt, rim = planet.rim, hasRing = planet.hasRing,
		radius = planet.radius * 0.17, distance = 0.72 + index * 0.44, time = 26000 * (0.55 + index * 0.55), start = index * 2.1,
	}
end

local function drawOrbits(cameraX, cameraY, cameraZ)
	local x, y, z = Inside.toWorld(unpack(MIDDLE))
	sun = sun or { x = x, y = y, z = z, radius = SUN_SIZE, map = "sun", turn = 14, isSun = true }
	local glow = SkyView.getPicture("glow")
	if glow then
		dxDrawMaterialLine3D(x, y, z + SUN_SIZE * 2.4, x, y, z - SUN_SIZE * 2.4, glow, SUN_SIZE * 4.8, tocolor(255, 180, 80, 170))
	end
	ObservatoryPlace.drawBall(x, y, z, SUN_SIZE, sun, cameraX, cameraY, cameraZ)
	local tick = getTickCount()
	for _, planet in ipairs(orbits) do
		local angle = tick / planet.time * 2 * math.pi + planet.start
		planet.x, planet.y, planet.sun = x + math.cos(angle) * planet.distance, y + math.sin(angle) * planet.distance, sun
		dxDrawLine3D(planet.x, planet.y, z + planet.radius, planet.x, planet.y, z + 0.95, tocolor(200, 175, 110, 150), 0.7)
		if planet.hasRing then
			ObservatoryPlace.drawRing(planet, z, cameraX, cameraY, cameraZ, false)
		end
		ObservatoryPlace.drawBall(planet.x, planet.y, z, planet.radius, planet, cameraX, cameraY, cameraZ)
		if planet.hasRing then
			ObservatoryPlace.drawRing(planet, z, cameraX, cameraY, cameraZ, true)
		end
	end
end

---- The window of the cafe shows the city by day or by night

local window, isNightShown

function Inside.addWindow(picture)
	isNightShown = Observatory.isDark((getTime()))
	window = InsidePaint.addPicture(picture, InsidePaint.getTexture(isNightShown and "view_night" or "view_day"))
end

setTimer(function()
	local isNight = Observatory.isDark((getTime()))
	if isElement(window) and isNight ~= isNightShown then
		isNightShown = isNight
		dxSetShaderValue(window, "picture", InsidePaint.getTexture(isNight and "view_night" or "view_day"))
	end
end, 2000, 0)

---- The cafe

local isShopOpen = false

local function closeShop()
	if isShopOpen then
		isShopOpen = false
		showCursor(false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function openShop()
	if not isShopOpen and not getElementData(localPlayer, "exclusiveGUI") then
		isShopOpen = true
		showCursor(true)
		setElementData(localPlayer, "exclusiveGUI", true, false)
	end
end

local function drawShop()
	local width = SportUI.start()
	local tall = 150 + #Inside.MENU * 66
	local left, top = width / 2 - 330, 540 - tall / 2
	SportUI.panel(left, top, 660, tall, 240, SkyView.GOLD, SkyView.SKYBLUE)
	SportUI.text("Orbit Cafe", left + 30, top + 16, 400, 44, SkyView.GOLD, 30)
	SportUI.text("Self-service: take it and pay at the machine, in cash.", left + 30, top + 58, 600, 26, SportUI.GRAY, 15)
	for number, offer in ipairs(Inside.MENU) do
		local y = top + 36 + number * 66
		SportUI.box(left + 30, y, 600, 58, SportUI.WHITE, 12)
		SportUI.text(offer.name, left + 48, y + 5, 300, 28, SportUI.WHITE, 19)
		SportUI.text(offer.text, left + 48, y + 31, 390, 22, SportUI.GRAY, 13)
		SportUI.button("Take it for $" .. offer.price, left + 460, y + 9, 156, 40, function()
			triggerServerEvent("observatory:buy", resourceRoot, number)
		end, "gold", 15)
	end
	SportUI.button("Close", left + 260, top + tall - 44, 140, 34, closeShop, nil, 15)
end

addEventHandler("onClientClick", root, function(button, state, x, y)
	if isShopOpen and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if isShopOpen and isDown and (key == "backspace" or key == "escape") and not isChatBoxInputActive() and not isConsoleActive() then
		cancelEvent()
		closeShop()
	end
end)

function Inside.closeWindows()
	closeShop()
	scaleEnd, window = nil, nil
end

addEventHandler("onClientResourceStop", resourceRoot, closeShop)
addEventHandler("onClientPlayerWasted", localPlayer, closeShop)

---- Everything that is drawn

addEventHandler("onClientRender", root, function()
	if not Inside.isShown() or Telescope.isActive() then
		return
	end
	local x, y, z = Inside.toLocal(getElementPosition(localPlayer))
	if y > 10 and y < 40 and math.abs(x) < 9 then
		drawOrbits(getCameraMatrix())
	end
	if isShopOpen then
		if not Inside.isNear(localPlayer, Inside.COUNTER, Inside.COUNTER_REACH) then
			closeShop()
		else
			drawShop()
		end
		return
	elseif StarShow.isSeated() or StarBook.isOpen() or getElementData(localPlayer, "exclusiveGUI") or isPedDead(localPlayer) then
		return
	end
	if scaleEnd then
		if getTickCount() < scaleEnd and Inside.isNear(localPlayer, Inside.SCALE, 1.6) then
			drawScale()
			return
		end
		scaleEnd = nil
	end
	if y < 16 or y > 36 or math.abs(x) > 8 then
		return
	end
	local best, card
	for _, exhibit in ipairs(EXHIBITS) do
		local distance = getDistanceBetweenPoints2D(x, y, exhibit[1], exhibit[2])
		if distance < INFO_DISTANCE and (not best or distance < best) then
			best, card = distance, exhibit
		end
	end
	if card then
		drawCard(card[3], card[4], card[5])
	end
end)

---- Prompts

local function getPrompt(place, height, text, radius, action)
	local x, y, z = Inside.toWorld(place[1], place[2], height)
	return { x, y, z, text = text, radius = radius, action = action }
end

local function getFreeSeat(x, y)
	local taken = {}
	for _, player in ipairs(getElementsByType("player", root, true)) do
		local number = getElementData(player, "observatory:seat")
		if number and getElementDimension(player) == getElementDimension(localPlayer) then
			taken[number] = true
		end
	end
	local best, seat
	for number, place in ipairs(Inside.SEATS) do
		local distance = getDistanceBetweenPoints2D(x, y, place[1], place[2])
		if not taken[number] and distance < SEAT_DISTANCE and (not best or distance < best) then
			best, seat = distance, number
		end
	end
	return seat
end

ParkPrompt.add(function(worldX, worldY, worldZ)
	if not Inside.isShown() or isShopOpen or StarShow.isSeated() or Telescope.isActive() or StarBook.isOpen() or getElementData(localPlayer, "exclusiveGUI") then
		return nil
	end
	local x, y, z = Inside.toLocal(worldX, worldY, worldZ)
	local function isNear(place, reach)
		return getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3]) < reach
	end
	if isNear(Inside.DESK, 2.4) then
		if Inside.isTicketHolder() then
			return nil
		end
		return getPrompt({ -5.2, 4.4 }, 1.5, "Buy a day ticket ($" .. Inside.TICKET_PRICE .. ")", 3, function()
			triggerServerEvent("observatory:buyTicket", resourceRoot)
		end)
	elseif isNear(Inside.CONSOLE, 1.3) and not StarShow.getTime() then
		return getPrompt({ 9.9, 9.1 }, 1.3, "Start the star show", 2, function()
			triggerServerEvent("observatory:startShow", resourceRoot)
		end)
	elseif isNear(Inside.CONTROLS, 1.5) then
		return getPrompt({ -19, 5.6 }, 1.3, "Use the big telescope", 2.4, function()
			triggerServerEvent("observatory:use", resourceRoot, Observatory.BIG_TELESCOPE)
		end)
	elseif isNear(Inside.SCALE, 1.4) and not scaleEnd then
		return getPrompt(Inside.SCALE, 1.6, "Weigh yourself", 2, function()
			scaleEnd = getTickCount() + SCALE_TIME
		end)
	elseif x < -5.4 and x > -8 and y > 37.6 and y < 44.4 then
		return getPrompt({ -7.3, y }, 1.4, "Get something to eat or drink", 3, openShop)
	end
	local seat = x > 8 and getFreeSeat(x, y)
	if seat then
		return getPrompt(Inside.SEATS[seat], 1.2, "Sit down", 2, function()
			triggerServerEvent("observatory:sit", resourceRoot, seat)
		end)
	end
end, true)

-- Nobody can hurt the woman who sells the tickets
addEventHandler("onClientPedDamage", resourceRoot, function()
	if getElementData(source, "name") == Inside.SELLER.name then
		cancelEvent()
	end
end)
