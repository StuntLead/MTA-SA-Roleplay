--[[
	Looking through a telescope: at the city, or at night into the sky. In the sky the player searches for the objects of the
	star book. One is found when it stays in the middle for a moment with enough zoom.
]]

Telescope = {}

local TURN = 0.95 -- how fast the mouse turns it, 1 moves the picture as far as the mouse
local ZOOM_STEP = 0.86
local CITY = { fov = 45, minFov = 4, low = -40, high = 40, side = 115 }
local NIGHT = { fov = 50, minFov = 3, strongFov = 0.8, low = 2, high = 87.5 }
local FIND_TIME = 1300 -- milliseconds in the middle
local MIDDLE = 0.17 -- of the height, how far from the middle is enough
local CARD_TIME = 9000
local LIST_LENGTH = 8
local KEYS = { mouse_wheel_up = true, mouse_wheel_down = true, backspace = true, e = true, t = true, c = true, b = true, n = true }

local own -- { number =, telescope =, heading =, height =, fov =, isSky =, x, y, z = the place in the sky }
local target -- { object =, since =, state = "far", "faint", "find" or "known" }
local card -- { object =, tick = }
local hasLines = true
local isAsking = false -- until the server knows about a discovery
local naming -- { edit =, ra =, dec = }

function Telescope.isActive()
	return own ~= nil
end

-- While it shows the sky, nothing of the city is visible
function Telescope.isInSky()
	return own ~= nil and own.isSky
end

-- Where somebody at the big telescope looks: a place in the sky and the zoom
function Telescope.getAim()
	if own and own.isSky and own.telescope.isBig then
		return own.x, own.y, own.z, own.fov
	end
end

local function clamp(value, lowest, highest)
	return math.max(lowest, math.min(highest, value))
end

local function getLimits()
	return own.isSky and NIGHT or CITY
end

local function isStrong()
	return not Observatory.hasDome() or own.telescope.isBig
end

local function getMinFov()
	return own.isSky and isStrong() and NIGHT.strongFov or getLimits().minFov
end

---- Can the sky be seen

local function getSkyProblem()
	if not Observatory.isDark((getTime())) then
		return "The sky is still too bright. Come back between " .. Observatory.OPENS .. ":00 and " .. Observatory.CLOSES .. ":00."
	elseif Observatory.CLOUDS[getWeather()] then
		return "There are clouds in front of the stars. Wait for better weather."
	end
end

---- Turning

local function aimAtSky()
	own.x, own.y, own.z = Sky.fromLocal({ Sky.getAxes(SkyView.getHour()) }, own.heading, own.height)
end

local function turn(right, up)
	local limits = getLimits()
	local factor = own.fov / select(2, guiGetScreenSize()) * TURN
	if own.isSky then -- the telescope follows the stars, so first where it looks now
		own.heading, own.height = Sky.toLocal({ Sky.getAxes(SkyView.getHour()) }, own.x, own.y, own.z)
		factor = factor / math.max(0.12, math.cos(math.rad(own.height)))
		own.heading = (own.heading + right * factor) % 360
		own.height = clamp(own.height + up * own.fov / select(2, guiGetScreenSize()) * TURN, limits.low, limits.high)
		aimAtSky()
	else
		own.side = clamp(own.side + right * factor, -limits.side, limits.side)
		own.heading = (own.middle + own.side) % 360
		own.height = clamp(own.height + up * factor, limits.low, limits.high)
	end
end

-- The big telescope only shows the sky
local function setSky(isSky)
	if own.telescope.isBig and not isSky then
		return
	end
	if isSky then
		local problem = getSkyProblem()
		if problem then
			outputChatBox(problem, 255, 194, 14)
			return
		end
	end
	own.isSky, target, card = isSky, nil, nil
	own.fov = getLimits().fov
	own.height = isSky and 35 or -2
	own.side = 0
	own.heading = own.middle
	if isSky then
		aimAtSky()
	end
	playSoundFrontEnd(41)
end

addEventHandler("onClientCursorMove", root, function(_, _, x, y)
	if own and not isCursorShowing() and not isMTAWindowActive() then
		local width, height = guiGetScreenSize()
		turn(x - math.floor(width / 2), math.floor(height / 2) - y)
	end
end)

---- Start and end

local function stopNaming()
	if naming then
		if isElement(naming.edit) then
			destroyElement(naming.edit)
		end
		naming = nil
		guiSetInputEnabled(false)
		showCursor(false)
	end
end

function Telescope.stop(isFromServer)
	if not own then
		return
	end
	stopNaming()
	StarBook.close()
	own, target, card, isAsking = nil, nil, nil, false
	setElementFrozen(localPlayer, false)
	toggleAllControls(true)
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
	if not isFromServer then
		triggerServerEvent("observatory:leave", resourceRoot)
	end
end

addEvent("observatory:start", true)
addEventHandler("observatory:start", resourceRoot, function(number)
	if own or getElementData(localPlayer, "exclusiveGUI") then
		triggerServerEvent("observatory:leave", resourceRoot)
		return
	end
	local telescope = Observatory.TELESCOPES[number]
	local heading = Observatory.getHeading(telescope)
	own = { number = number, telescope = telescope, middle = heading, side = 0, heading = heading, height = -2, fov = CITY.fov, isSky = false }
	setElementData(localPlayer, "exclusiveGUI", true, false)
	setElementFrozen(localPlayer, true)
	toggleAllControls(false, true, false)
	local problem = getSkyProblem()
	if not problem then
		setSky(true)
	elseif telescope.isBig then
		outputChatBox(problem, 255, 194, 14)
		Telescope.stop()
	end
end)

addEvent("observatory:stop", true)
addEventHandler("observatory:stop", resourceRoot, function()
	Telescope.stop(true)
end)

addEventHandler("onClientPlayerWasted", localPlayer, function()
	Telescope.stop()
end)

addEventHandler("onClientPlayerDamage", localPlayer, function()
	Telescope.stop()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if own then
		Telescope.stop(true)
	end
end)

---- Naming a star

local function sendName()
	local name = Observatory.checkStarName(guiGetText(naming.edit))
	if not name then
		outputChatBox("The name needs " .. Observatory.NAME_MIN .. " to " .. Observatory.NAME_MAX .. " letters or numbers.", 255, 90, 90)
		return
	end
	triggerServerEvent("observatory:name", resourceRoot, name, naming.ra, naming.dec)
	stopNaming()
end

local function startNaming()
	local found, star = StarBook.getContent()
	if not own.isSky or naming or StarBook.isOpen() then
		return
	elseif star then
		outputChatBox("You have named a star already: " .. star.name .. ".", 255, 194, 14)
		return
	elseif StarBook.count(found) < Sky.COUNT then
		outputChatBox("You can name a star when your star book is full.", 255, 194, 14)
		return
	end
	local width, height = guiGetScreenSize()
	local ra, dec = math.deg(math.atan2(own.y, own.x)) % 360 / 15, math.deg(math.asin(clamp(own.z, -1, 1)))
	naming = { edit = guiCreateEdit(width / 2 - 150, height / 2 + 78, 300, 32, "", false), ra = ra, dec = dec }
	guiEditSetMaxLength(naming.edit, Observatory.NAME_MAX)
	guiSetInputEnabled(true)
	showCursor(true)
	guiBringToFront(naming.edit)
	guiFocus(naming.edit)
	addEventHandler("onClientGUIAccepted", naming.edit, sendName, false)
end

---- Keys

addEventHandler("onClientKey", root, function(key, isDown)
	if not own or isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() then
		return
	end
	if naming then
		if isDown and key == "escape" then
			cancelEvent()
			stopNaming()
		end
		return
	end
	if not KEYS[key] and key ~= "escape" then
		return
	end
	cancelEvent()
	if not isDown then
		return
	elseif StarBook.isOpen() then
		if key == "backspace" or key == "escape" or key == "e" or key == "b" then
			StarBook.close()
		end
	elseif key == "mouse_wheel_up" or key == "mouse_wheel_down" then
		own.fov = clamp(own.fov * (key == "mouse_wheel_up" and ZOOM_STEP or 1 / ZOOM_STEP), getMinFov(), getLimits().fov)
	elseif key == "backspace" or key == "escape" or key == "e" then
		Telescope.stop()
	elseif key == "t" then
		setSky(not own.isSky)
	elseif key == "c" then
		hasLines = not hasLines
	elseif key == "b" then
		StarBook.open()
	elseif key == "n" then
		startNaming()
	end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if naming and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

---- Discoveries

-- With how much zoom an object can be found
local function getFindFov(object)
	return object.isStar and 9 or math.max(1.2, SkyView.getSize(object) * 8)
end

local function updateTarget(size)
	local found = StarBook.getContent()
	local axes = SkyView.getAxes()
	local best, bestDistance
	for _, object in ipairs(Sky.OBJECTS) do
		local x, y, z = Sky.getPlace(object, axes, SkyView.getSeconds())
		if x then
			local _, height = Sky.toLocal(axes, x, y, z)
			local screenX, screenY = SkyView.toScreen(x, y, z)
			if screenX and height > 0.5 then
				local width, screenHeight = guiGetScreenSize()
				local distance = getDistanceBetweenPoints2D(screenX, screenY, width / 2, screenHeight / 2)
				if distance < size * MIDDLE and (not best or distance < bestDistance) then
					best, bestDistance = object, distance
				end
			end
		end
	end
	if not best then
		target = nil
		return
	end
	local state = found[best.id] and "known" or best.isFaint and not isStrong() and "faint" or own.fov > getFindFov(best) and "far" or "find"
	if not target or target.object ~= best or target.state ~= state then
		target = { object = best, state = state, since = getTickCount() }
	elseif state == "find" and not isAsking and getTickCount() - target.since > FIND_TIME then
		isAsking = getTickCount()
		triggerServerEvent("observatory:found", resourceRoot, best.id)
	end
	if isAsking and getTickCount() - isAsking > 3000 then -- no answer, try it again
		isAsking = false
		target.since = getTickCount()
	end
end

function Telescope.onFound(object)
	isAsking = false
	if own then
		card = { object = object, tick = getTickCount() }
		playSoundFrontEnd(object.isSecret and 5 or 43)
	end
end

---- The display

local GOLD, BLUE, WHITE, GRAY = SkyView.GOLD, SkyView.SKYBLUE, SportUI.WHITE, SportUI.GRAY

local function drawEyepiece(width)
	local picture = SkyView.getPicture("eyepiece")
	local side = (width - 1080) / 2
	if side > 0 then
		SportUI.box(0, 0, side + 1, 1080, { 4, 5, 9 })
		SportUI.box(width - side - 1, 0, side + 2, 1080, { 4, 5, 9 })
	end
	if picture then
		local screenWidth, height = guiGetScreenSize()
		dxDrawImage((screenWidth - height) / 2, 0, height, height, picture)
	end
end

local function drawCompass(width)
	local middle = width / 2
	local heading = own.heading
	SportUI.box(middle - 210, 26, 420, 34, SportUI.DARK, 170)
	for angle = 0, 345, 15 do
		local away = (angle - heading + 180) % 360 - 180
		if math.abs(away) < 62 then
			local x = middle + away * 3.2
			local isMain = angle % 45 == 0
			if isMain then
				local names = { [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }
				SportUI.text(names[angle], x - 20, 26, 40, 34, angle % 90 == 0 and GOLD or WHITE, 16, "center")
			else
				SportUI.box(x, 40, 1, 7, GRAY, 200)
			end
		end
	end
	SportUI.box(middle - 1, 56, 2, 8, GOLD)
	SportUI.text(string.format("%d° %s", math.floor(math.abs(own.height) + 0.5), own.height >= 0 and "up" or "down"), middle - 100, 62, 200, 24, WHITE, 14, "center")
end

local function drawKeys(width)
	local keys = { { "Mouse", "turn" }, { "Wheel", "zoom" }, { "T", own.isSky and "city" or "night sky" }, { "B", "star book" }, { "Backspace", "leave" } }
	if own.telescope.isBig then
		table.remove(keys, 3)
	end
	if own.isSky then
		table.insert(keys, #keys, { "C", "constellations" })
	end
	local x = 40
	local y = 1080 - 44 - #keys * 30
	for _, key in ipairs(keys) do
		local keyWidth = math.max(26, SportUI.getTextWidth(key[1], 14) + 16)
		SportUI.box(x, y + 3, keyWidth, 22, GOLD, 225)
		SportUI.text(key[1], x, y + 3, keyWidth, 22, SportUI.DARK, 14, "center")
		SportUI.text(key[2], x + keyWidth + 10, y, 200, 28, WHITE, 16)
		y = y + 30
	end
	SportUI.text("Zoom x" .. math.floor(60 / own.fov + 0.5), width - 240, 1010, 200, 30, GOLD, 22, "right")
end

-- What is still missing in the star book and can be seen now
local function drawSearch(width)
	local found = StarBook.getContent()
	local axes = SkyView.getAxes()
	local x, y = width - 330, 40
	SportUI.text("To find tonight", x, y, 300, 30, GOLD, 20)
	SportUI.text(StarBook.count(found) .. " of " .. Sky.COUNT .. " in your star book", x, y + 28, 300, 22, GRAY, 14)
	y = y + 62
	local count, isMore = 0, false
	for _, object in ipairs(Sky.OBJECTS) do
		if not found[object.id] and not object.isSecret and (not object.isFaint or isStrong()) then
			local placeX, placeY, placeZ = Sky.getPlace(object, axes, SkyView.getSeconds())
			local heading, height = 0, -1
			if placeX then
				heading, height = Sky.toLocal(axes, placeX, placeY, placeZ)
			end
			if height > 4 then
				count = count + 1
				if count > LIST_LENGTH then
					isMore = true
					break
				end
				SportUI.text(object.name, x, y, 300, 24, WHITE, 16)
				SportUI.text(string.format("%s, %d° up", Sky.getDirection(heading), height), x, y + 21, 300, 20, BLUE, 13)
				y = y + 48
			end
		end
	end
	if count == 0 then
		SportUI.text(StarBook.count(found) >= Sky.COUNT and "You have seen everything!" or "The others come up later in the night.", x, y, 300, 24, WHITE, 15)
	elseif isMore then
		SportUI.text("and more...", x, y, 300, 22, GRAY, 14)
	end
end

local function drawTarget(width)
	local middle = width / 2
	if not target or card then
		SportUI.box(middle - 9, 539.5, 18, 1, WHITE, 90)
		SportUI.box(middle - 0.5, 531, 1, 18, WHITE, 90)
		return
	end
	local screenWidth, height = guiGetScreenSize()
	local radius = height * MIDDLE
	if target.state == "find" then
		local part = isAsking and 1 or math.min(1, (getTickCount() - target.since) / FIND_TIME)
		dxDrawCircle(screenWidth / 2, height / 2, radius, -90, -90 + 360 * part, tocolor(255, 211, 122, 26), tocolor(255, 211, 122, 26), 48)
		SportUI.text("Hold still...", middle - 200, 548 + 1080 * MIDDLE, 400, 28, GOLD, 18, "center")
	elseif target.state == "far" then
		SportUI.text("There is something. Zoom in!", middle - 200, 548 + 1080 * MIDDLE, 400, 28, GOLD, 18, "center")
	elseif target.state == "faint" then
		SportUI.text("Too weak for this telescope. Try the big one in the dome.", middle - 300, 548 + 1080 * MIDDLE, 600, 28, BLUE, 18, "center")
	end
end

local function drawCard(width)
	local age = getTickCount() - card.tick
	if age > CARD_TIME then
		card = nil
		return
	end
	local alpha = math.min(1, age / 250, (CARD_TIME - age) / 400)
	local object = card.object
	local x, y = width / 2 - 330, 760
	SportUI.panel(x, y, 660, 190, 236 * alpha, GOLD, BLUE)
	local screenWidth, height = guiGetScreenSize()
	local scale = height / 1080
	SkyView.drawObject(object, (x + 95) * scale, (y + 95) * scale, 150 * scale, 255 * alpha)
	SportUI.text(object.isSecret and "What was that?" or "New in your star book", x + 190, y + 16, 440, 22, BLUE, 14, "left", "center", false, 255 * alpha)
	SportUI.text(object.name, x + 190, y + 36, 440, 40, GOLD, 27, "left", "center", false, 255 * alpha)
	SportUI.text(object.fact, x + 190, y + 82, 440, 92, WHITE, 16, "left", "top", true, 255 * alpha)
end

local function drawNaming(width)
	local x, y = width / 2 - 230, 480
	SportUI.panel(x, y, 460, 190, 244, GOLD, BLUE)
	SportUI.text("Name this star", x + 24, y + 14, 412, 40, GOLD, 24)
	SportUI.text("Everybody will see it. You can do this only once.", x + 24, y + 52, 412, 26, GRAY, 15)
	SportUI.button("Cancel", x + 80, y + 140, 140, 36, stopNaming)
	SportUI.button("Give it this name", x + 240, y + 140, 180, 36, sendName, "gold")
end

-- What is in the middle of the picture in the city
local function drawCity(width, x, y, z)
	local heading, height = math.rad(own.heading), math.rad(own.height)
	local frontX, frontY, frontZ = math.cos(height) * math.sin(heading), math.cos(height) * math.cos(heading), math.sin(height)
	if not own.place or getTickCount() - own.placeTick > 200 then
		local isHit, hitX, hitY, hitZ = processLineOfSight(x, y, z, x + frontX * 1500, y + frontY * 1500, z + frontZ * 1500, true, true, false, true, false)
		own.placeTick = getTickCount()
		own.place = isHit and getZoneName(hitX, hitY, hitZ) .. "   |   " .. math.floor(getDistanceBetweenPoints3D(x, y, z, hitX, hitY, hitZ)) .. " m" or ""
	end
	SportUI.text(own.place, width / 2 - 300, 984, 600, 30, WHITE, 18, "center")
end

addEventHandler("onClientPreRender", root, function()
	if not own then
		return
	end
	local telescope = own.telescope
	local heading, height = math.rad(own.heading), math.rad(own.isSky and 0 or own.height)
	local side = math.rad(own.middle)
	own.cameraX, own.cameraY, own.cameraZ = telescope[1] + math.sin(side) * 0.6, telescope[2] + math.cos(side) * 0.6, telescope[3] + Observatory.EYE
	setCameraMatrix(own.cameraX, own.cameraY, own.cameraZ, own.cameraX + math.cos(height) * math.sin(heading) * 100, own.cameraY + math.cos(height) * math.cos(heading) * 100,
		own.cameraZ + math.sin(height) * 100, 0, own.isSky and 60 or own.fov)
end)

addEventHandler("onClientRender", root, function()
	if not own then
		return
	end
	local width = SportUI.start()
	if own.isSky then
		local problem = getSkyProblem()
		if problem then
			outputChatBox(problem, 255, 194, 14)
			if own.telescope.isBig then
				Telescope.stop()
			else
				setSky(false)
			end
			return
		end
		local screenWidth, height = guiGetScreenSize()
		SkyView.draw(own.x, own.y, own.z, own.fov, (screenWidth - height) / 2, 0, height,
			{ found = StarBook.getContent(), named = getElementData(resourceRoot, "observatory:stars"), hasLines = hasLines, isStrong = isStrong() })
		own.heading, own.height = Sky.toLocal(SkyView.getAxes(), own.x, own.y, own.z)
		if own.height < NIGHT.low - 0.5 then -- the stars it follows go down
			own.height = NIGHT.low
			aimAtSky()
		end
		updateTarget(height)
	end
	drawEyepiece(width)
	drawCompass(width)
	drawKeys(width)
	SportUI.text(Observatory.NAME, 40, 34, 400, 36, GOLD, 24)
	SportUI.text(own.telescope.isBig and "The big telescope" or own.isSky and "Night sky" or "City view", 40, 66, 400, 26, WHITE, 16)
	if own.isSky then
		drawSearch(width)
		drawTarget(width)
	else
		drawCity(width, own.cameraX, own.cameraY, own.cameraZ)
	end
	if card then
		drawCard(width)
	end
	if naming then
		drawNaming(width)
	end
end)
