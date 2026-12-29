--[[
	"Where do you want to start?": the window after choosing a character. The whole screen shows the chosen place as it is
	now, with a list of all places on the left. s_start_places.lua decides which places are there. Without a choice, for
	example in jail, the character starts right away.

	All positions and sizes are in units of a screen that is 1080 high.
]]

StartPlaces = {}

local FONT = ":vehicle_manager/vehicle-library/segoe.ttf"
local COLORS = {
	panel = { 18, 22, 30 }, hover = { 34, 41, 55 }, line = { 60, 70, 90 }, text = { 236, 240, 246 }, soft = { 164, 174, 191 },
	accent = { 92, 152, 232 }, onAccent = { 10, 18, 32 }, warning = { 236, 180, 92 }, black = { 0, 0, 0 },
}
local ICONS = { -- lines, 24 units wide and high
	last = "M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18M12 7v5l3 2",
	unity = "M7 4h10a2 2 0 0 1 2 2v9a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3V6a2 2 0 0 1 2-2M5 11h14M8 18l-2 3M16 18l2 3M9 14.5h.01M15 14.5h.01",
	airport = "M12 3c1 0 1.5 1 1.5 2.5V10l7 4.5v2l-7-2.2V18l2 1.6V21L12 20l-3.5 1v-1.4l2-1.6v-3.7l-7 2.2v-2l7-4.5V5.5C10.5 4 11 3 12 3z",
	house = "M4 11l8-7 8 7M6 9.5V20h12V9.5M10 20v-6h4v6",
}

local DARK_TIME = 2000 -- until the characters are gone
local ANSWER_TIME = 8000 -- without an answer of the server, the character starts without a choice
local SPAWN_TIME = 12000
local FLY_TIME = 900 -- down to the place at the end
local WARNING_SECONDS = 300

local LEFT, TOP, WIDTH, ROW, GAP, BOTTOM = 72, 226, 480, 78, 10, 190

-- The camera: how far away and how high, from the best to the last try. It looks from the side with the widest free view.
local DISTANCES = { { 23, 10 }, { 13, 6 }, { 7, 3 } }
local FROM_ABOVE = { 18, 45 }
local ANGLES = 24
local LOAD_TIME, SEARCH_TIME, SEARCH_INTERVAL = 350, 1600, 250
local CITY = { 1309.5, -2123.8, 107, 1309.6, -1818.6, 76.2 } -- for places that can't be shown

local screenWidth, screenHeight = guiGetScreenSize()
local scale = math.max(0.6, math.min(1.6, screenHeight / 1080))
local width, height = screenWidth / scale, screenHeight / scale

local asking -- the ID of the character
local isDark, answer
local state -- nothing, "choosing", "flying" or "waiting"
local places, name, awaySeconds, lastPlaceMinutes
local selected, first
local openTick, answerTick, flyTick, lastTick
local camera, nextPlace
local shade -- 0 to 1: how dark the picture of the place is
local fieldOfView
local timers, areas, fonts, shapes = {}, {}, {}, {}
local close

---- Drawing

local function px(value)
	return math.floor(value * scale + 0.5)
end

local function getFont(size)
	fonts[size] = fonts[size] or dxCreateFont(FONT, math.max(7, px(size)), false, "cleartype") or "default-bold"
	return fonts[size]
end

local panelAlpha = 1
local function getColor(color, alpha)
	return tocolor(color[1], color[2], color[3], (alpha or 255) * panelAlpha)
end

local function getShape(key, w, h, content)
	if shapes[key] == nil then
		shapes[key] = svgCreate and svgCreate(w, h, ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" %s</svg>'):format(w, h, content)) or false
	end
	return shapes[key]
end

local function drawBox(x, y, boxWidth, boxHeight, color, alpha)
	local w, h = px(boxWidth), px(boxHeight)
	local shape = getShape(w .. ":" .. h, w, h, ('><rect width="%d" height="%d" rx="%d" fill="#ffffff"/>'):format(w, h, px(10)))
	if shape then
		dxDrawImage(px(x), px(y), w, h, shape, 0, 0, 0, getColor(color, alpha))
	else
		dxDrawRectangle(px(x), px(y), w, h, getColor(color, alpha))
	end
end

local function drawIcon(path, x, y, size, color)
	local pixels = px(size)
	local shape = getShape(path, pixels, pixels,
		('viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>'):format(path))
	if shape then
		dxDrawImage(px(x), px(y), pixels, pixels, shape, 0, 0, 0, getColor(color))
	end
end

local function drawText(text, x, y, textWidth, size, color, alignX)
	dxDrawText(text, px(x), px(y), px(x + textWidth), px(y), getColor(color), 1, getFont(size), alignX or "left", "center", false)
end

local function drawTextWithShadow(text, y, size, color)
	dxDrawText(text, 0, px(y) + 2, screenWidth - px(LEFT) + 2, px(y) + 2, getColor(COLORS.black, 200), 1, getFont(size), "right", "center")
	dxDrawText(text, 0, px(y), screenWidth - px(LEFT), px(y), getColor(color), 1, getFont(size), "right", "center")
end

local function shorten(text, textWidth, size)
	local font, result, length = getFont(size), text, utf8.len(text) or #text
	while dxGetTextWidth(result, 1, font) > px(textWidth) and length > 1 do
		length = length - 1
		result = utf8.sub(text, 1, length) .. "..."
	end
	return result
end

local function isCursorIn(x, y, areaWidth, areaHeight)
	local cursorX, cursorY = getCursorPosition()
	if not cursorX or state ~= "choosing" or isMTAWindowActive() then
		return false
	end
	cursorX, cursorY = cursorX * width, cursorY * height
	return cursorX >= x and cursorX < x + areaWidth and cursorY >= y and cursorY < y + areaHeight
end

---- The camera

local function getEye(view, angle)
	return view.x + math.cos(angle) * view.distance, view.y + math.sin(angle) * view.distance, view.z + view.height
end

-- The middle of the widest free side, that is usually the street in front of the door. Nothing if every side is free,
-- because then the houses are not loaded yet. The second result is false if no side is free.
local function findAngle(view)
	local free, count = {}, 0
	for index = 0, ANGLES - 1 do
		local x, y, z = getEye(view, index * 2 * math.pi / ANGLES)
		free[index] = isLineOfSightClear(view.x, view.y, view.z + 1, x, y, z, true, false, false, true, false, true)
		count = count + (free[index] and 1 or 0)
	end
	if count == 0 or count == ANGLES then
		return nil, count > 0
	end
	local best, bestLength, length = 0, 0, 0
	for index = 0, ANGLES * 2 - 1 do -- two rounds, because the widest side can go over the end
		length = free[index % ANGLES] and length + 1 or 0
		if length > bestLength then
			best, bestLength = index - (length - 1) / 2, length
		end
	end
	return best * 2 * math.pi / ANGLES, true
end

local function searchAngle(view)
	for _, distance in ipairs(DISTANCES) do
		view.distance, view.height = distance[1], distance[2]
		local angle, isFree = findAngle(view)
		if isFree then
			view.isReady = angle ~= nil and angle == view.foundAngle -- twice the same, so everything is loaded
			view.foundAngle = angle
			view.angle = angle or math.pi / 2
			return
		end
	end
	view.distance, view.height, view.angle = FROM_ABOVE[1], FROM_ABOVE[2], math.pi / 2
end

local function createCamera(place, now)
	local view = place.view
	return view and { x = view.x, y = view.y, z = view.z, distance = DISTANCES[1][1], height = DISTANCES[1][2], angle = math.pi / 2, startTick = now, searchTick = now + LOAD_TIME }
		or { isCity = true, startTick = now }
end

local function moveCamera(now)
	local passed = now - camera.startTick
	if camera.isCity then
		camera.isReady = camera.isReady or passed > LOAD_TIME
		setCameraMatrix(CITY[1], CITY[2], CITY[3], CITY[4], CITY[5], CITY[6], 0, fieldOfView)
		return
	end
	if not camera.isReady and now >= camera.searchTick then
		camera.searchTick = now + SEARCH_INTERVAL
		searchAngle(camera)
		camera.isReady = camera.isReady or passed > SEARCH_TIME
	end
	local angle = camera.angle + math.sin(passed / 9000) * 0.07
	local x, y, z = getEye(camera, angle)
	if state == "flying" then
		local progress = getEasingValue(math.min(1, (now - flyTick) / FLY_TIME), "InQuad")
		x = x + (camera.x + math.cos(angle) * 3 - x) * progress
		y = y + (camera.y + math.sin(angle) * 3 - y) * progress
		z = z + (camera.z + 1.6 - z) * progress
	end
	setCameraMatrix(x, y, z, camera.x, camera.y, camera.z + 1, 0, fieldOfView)
end

---- Choosing

local function getVisibleRows()
	return math.max(1, math.floor((height - TOP - BOTTOM + GAP) / (ROW + GAP)))
end

local function choose(index)
	index = math.max(1, math.min(#places, index))
	if places[index] ~= places[selected] then
		playSoundFrontEnd(1)
		nextPlace = places[index]
	end
	selected = index
	first = math.max(math.min(first, index), index - getVisibleRows() + 1)
end

local function spawn(key)
	state = "waiting"
	shade = 1
	fadeCamera(false, 0, 0, 0, 0)
	triggerServerEvent("accounts:characters:spawn", localPlayer, asking, key)
	table.insert(timers, setTimer(function() -- something went wrong, so back to the characters
		close()
		Characters_showSelection()
	end, SPAWN_TIME, 1))
end

local function start()
	if state == "choosing" then
		state, flyTick = "flying", getTickCount()
		playSoundFrontEnd(11)
	end
end

local function goBack()
	if state == "choosing" then
		close()
		Characters_showSelection()
	end
end

local function getSecondsLeft(place)
	return place.secondsLeft and place.secondsLeft - (getTickCount() - answerTick) / 1000
end

local function removeOldPlace()
	local seconds = getSecondsLeft(places[1])
	if seconds and seconds <= 0 and state == "choosing" then
		local wasSelected = selected == 1
		table.remove(places, 1)
		selected = math.max(1, selected - 1)
		if wasSelected then
			nextPlace = places[1]
		end
		first = 1
		choose(selected)
	end
end

---- The window

local function getAwayText()
	local minutes = math.floor((awaySeconds + (getTickCount() - answerTick) / 1000) / 60)
	local value, unit = minutes, "minute"
	if minutes >= 2880 then
		value, unit = math.floor(minutes / 1440), "day"
	elseif minutes >= 60 then
		value, unit = math.floor(minutes / 60), "hour"
	end
	return value .. " " .. unit .. (value == 1 and "" or "s")
end

local function getStreet(place)
	return place.view and getZoneName(place.view.x, place.view.y, place.view.z)
end

local function getDetail(place)
	local street = getStreet(place)
	if place.kind == "house" and street then
		return place.detail .. " in " .. street
	end
	return place.detail or street or "Somewhere in San Andreas"
end

local function drawPlace(index, y)
	local place, isSelected = places[index], index == selected
	local isHovered = isCursorIn(LEFT, y, WIDTH, ROW)
	drawBox(LEFT, y, WIDTH, ROW, (isSelected or isHovered) and COLORS.hover or COLORS.panel, isSelected and 245 or 215)
	if isSelected then
		dxDrawRectangle(px(LEFT), px(y + 14), px(4), px(ROW - 28), getColor(COLORS.accent))
	end
	drawBox(LEFT + 18, y + 15, 48, 48, isSelected and COLORS.accent or COLORS.line, isSelected and 255 or 150)
	drawIcon(ICONS[place.kind], LEFT + 29, y + 26, 26, isSelected and COLORS.onAccent or COLORS.text)

	local textWidth = WIDTH - 100
	local seconds = getSecondsLeft(place)
	if seconds then
		textWidth = textWidth - 100
		drawText(("%d:%02d left"):format(seconds / 60, seconds % 60), LEFT + WIDTH - 118, y + ROW / 2, 100, 11, seconds < WARNING_SECONDS and COLORS.warning or COLORS.soft, "right")
	end
	drawText(shorten(place.name, textWidth, 13), LEFT + 84, y + 27, textWidth, 13, COLORS.text)
	drawText(shorten(getDetail(place), textWidth, 10), LEFT + 84, y + 52, textWidth, 10, COLORS.soft)
	table.insert(areas, { x = LEFT, y = y, width = WIDTH, height = ROW, place = index, action = function() choose(index) end })
end

local function drawButton(text, x, y, buttonWidth, isMain, action)
	local isHovered = isCursorIn(x, y, buttonWidth, 52)
	if isMain then
		drawBox(x, y, buttonWidth, 52, COLORS.accent, isHovered and 255 or 225)
	else
		drawBox(x, y, buttonWidth, 52, isHovered and COLORS.hover or COLORS.panel, 235)
	end
	drawText(text, x, y + 26, buttonWidth, 12, isMain and COLORS.onAccent or COLORS.text, "center")
	table.insert(areas, { x = x, y = y, width = buttonWidth, height = 52, action = action })
end

local function drawWindow()
	areas = {}
	local side = getShape("side", 64, 8, '><defs><linearGradient id="g"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></linearGradient></defs><rect width="64" height="8" fill="url(#g)"/>')
	if side then
		dxDrawImage(0, 0, px(900), screenHeight, side, 0, 0, 0, getColor(COLORS.black, 205))
	end

	drawText("Welcome back, " .. name, LEFT, 118, WIDTH, 12, COLORS.accent)
	drawText("Where do you want to start?", LEFT, 160, WIDTH, 24, COLORS.text)

	local rows = getVisibleRows()
	for row = 1, math.min(rows, #places) do
		drawPlace(first + row - 1, TOP + (row - 1) * (ROW + GAP))
	end
	if #places > rows then
		local listHeight = rows * (ROW + GAP) - GAP
		dxDrawRectangle(px(LEFT + WIDTH + 12), px(TOP), px(4), px(listHeight), getColor(COLORS.line, 120))
		dxDrawRectangle(px(LEFT + WIDTH + 12), px(TOP + listHeight * (first - 1) / #places), px(4), px(listHeight * rows / #places), getColor(COLORS.soft))
	end

	local y = height - BOTTOM + 34
	drawButton("Start here", LEFT, y, 290, true, start)
	drawButton("Other character", LEFT + 302, y, 178, false, goBack)
	drawText(places[1].kind == "last" and "The last location stays for " .. lastPlaceMinutes .. " minutes after you leave the game."
		or "You were away for " .. getAwayText() .. ". The last location only stays for " .. lastPlaceMinutes .. " minutes.", LEFT, y + 82, WIDTH, 10, COLORS.soft)

	local place = places[selected]
	drawTextWithShadow(place.name, height - 132, 30, COLORS.text)
	drawTextWithShadow(getStreet(place) or getDetail(place), height - 88, 14, COLORS.soft)
end

local function render()
	local now = getTickCount()
	local passed = now - lastTick
	lastTick = now
	if state == "choosing" then
		removeOldPlace()
	end

	if state == "flying" then
		shade = math.max(shade, (now - flyTick - FLY_TIME * 0.35) / (FLY_TIME * 0.6))
		if now - flyTick >= FLY_TIME then
			spawn(places[selected].key)
		end
	elseif nextPlace and state == "choosing" then
		shade = shade + passed / 180
		if shade >= 1 then
			camera, nextPlace = createCamera(nextPlace, now), nil
		end
	elseif camera.isReady and state == "choosing" then
		shade = shade - passed / 400
	end
	shade = math.max(0, math.min(1, shade))
	dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(0, 0, 0, shade * 255))

	panelAlpha = state == "choosing" and math.min(1, (now - openTick) / 400) or state == "flying" and math.max(0, 1 - (now - flyTick) / 300) or 0
	if panelAlpha > 0 then
		drawWindow()
	end
end

local function updateCamera()
	if state == "choosing" or state == "flying" then -- afterwards the server puts the camera behind the character
		moveCamera(getTickCount())
	end
end

local function press(button, buttonState)
	if button == "left" and buttonState == "down" and state == "choosing" then
		for _, area in ipairs(areas) do
			if isCursorIn(area.x, area.y, area.width, area.height) then
				area.action()
				return
			end
		end
	end
end

local function pressTwice(button)
	if button == "left" and state == "choosing" then
		for _, area in ipairs(areas) do
			if area.place and isCursorIn(area.x, area.y, area.width, area.height) then
				start()
				return
			end
		end
	end
end

local function pressKey(key, isPressed)
	if not isPressed or state ~= "choosing" or isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() then
		return
	end
	if key == "arrow_u" then
		choose(selected - 1)
	elseif key == "arrow_d" then
		choose(selected + 1)
	elseif key == "mouse_wheel_up" then
		first = math.max(1, first - 1)
	elseif key == "mouse_wheel_down" then
		first = math.max(1, math.min(#places - getVisibleRows() + 1, first + 1))
	elseif key == "enter" or key == "num_enter" then
		start()
	elseif key == "backspace" then
		goBack()
	end
end

local function open()
	places, name, awaySeconds, lastPlaceMinutes = answer.places, answer.name, answer.away, answer.minutes
	selected, first = 1, 1
	openTick, lastTick = getTickCount(), getTickCount()
	camera, nextPlace, shade = createCamera(places[1], openTick), nil, 1
	fieldOfView = exports.global:getPlayerFov()
	state = "choosing"

	characters_destroyDetailScreen()
	setElementDimension(localPlayer, 0) -- only on this computer, to see what stands in the city
	setElementInterior(localPlayer, 0)
	setCameraInterior(0)
	showCursor(true)
	fadeCamera(true, 0)
	addEventHandler("onClientPreRender", root, updateCamera)
	addEventHandler("onClientRender", root, render)
	addEventHandler("onClientClick", root, press)
	addEventHandler("onClientDoubleClick", root, pressTwice)
	addEventHandler("onClientKey", root, pressKey)
end

function close()
	for _, timer in ipairs(timers) do
		if isTimer(timer) then
			killTimer(timer)
		end
	end
	if state then
		removeEventHandler("onClientPreRender", root, updateCamera)
		removeEventHandler("onClientRender", root, render)
		removeEventHandler("onClientClick", root, press)
		removeEventHandler("onClientDoubleClick", root, pressTwice)
		removeEventHandler("onClientKey", root, pressKey)
	end
	timers, state, asking, isDark, answer = {}, nil, nil, false, nil
end

local function proceed()
	if isDark and answer then
		if answer.places then
			open()
		else
			triggerServerEvent("accounts:characters:spawn", localPlayer, asking)
			close()
		end
	end
end

-- Makes the screen dark and asks the server for the places of this character
function StartPlaces.ask(characterID)
	close()
	asking = characterID
	fadeCamera(false, DARK_TIME / 1000, 0, 0, 0)
	triggerServerEvent("account:start:ask", resourceRoot, characterID)
	timers = {
		setTimer(function()
			isDark = true
			proceed()
		end, DARK_TIME, 1),
		setTimer(function()
			if not state then
				answer = {}
				proceed()
			end
		end, ANSWER_TIME, 1)
	}
end

addEvent("account:start:places", true)
addEventHandler("account:start:places", resourceRoot, function(characterID, list, characterName, away, minutes)
	if characterID == asking and not state then
		answer = { places = list, name = characterName, away = away, minutes = minutes }
		answerTick = getTickCount()
		proceed()
	end
end)

addEventHandler("accounts:characters:spawn", root, function()
	close()
end)

addEventHandler("account:changingchar", root, function()
	close()
end)
