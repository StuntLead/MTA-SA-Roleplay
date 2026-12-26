-- The Tesla app: orders the self-driving taxi. The taxi itself is in the gps resource (gps/tesla).

local WIDTH, HEIGHT = 221, 390 -- the phone's screen
local BACKGROUND, CARD, CARD_LIGHT, RED, RED_LIGHT = "FF101012", "FF242429", "FF33333A", "FFD01C24", "FFE8343B"

local screen, view -- the app, and the part of it that changes
local info -- prices and destinations
local price -- of the chosen ride: amount and metres, nil while the server works it out. The amount is false if there is no way.
local status = false -- the ride, false without one
local shown -- what the view was drawn for
local labels = {}
local destination, method = nil, "bank"
local message, isError = nil, false
local isWaiting, isSure = false, false
local loadTimer, sureTimer

-- The map to choose any place, drawn over a box of the phone. Its picture belongs to the gps resource.
local MAP_FILE, MAP_SIZE = ":gps/map.jpg", 1152 -- pixels for 6000 metres
local MAP_TOP, MAP_HEIGHT = 24, 200 -- in the view
local SCREEN_X, SCREEN_Y, HEADER = 22, 83, 60 -- the app in the phone, and its title above the view
local MIN_ZOOM, MAX_ZOOM = WIDTH / MAP_SIZE, 5 -- pixels on the screen for one of the picture
local map = { isOpen = false, u = 0, v = 0, zoom = 1.2 } -- u, v: the place of the picture that is in the middle
local place -- what was chosen on the map

local drawView

local function setColor(image, color)
	guiSetProperty(image, "ImageColours", ("tl:%s tr:%s bl:%s br:%s"):format(color, color, color, color))
end

local function createBox(x, y, width, height, color, parent)
	local box = guiCreateStaticImage(x, y, width, height, "images/white.png", false, parent)
	setColor(box, color)
	return box
end

local function createText(x, y, width, height, text, parent, font, align, r, g, b)
	local label = guiCreateLabel(x, y, width, height, text, false, parent)
	guiSetFont(label, font or "default-normal")
	guiLabelSetHorizontalAlign(label, align or "left", true)
	guiLabelSetColor(label, r or 235, g or 235, b or 240)
	return label
end

-- A box to press, with one or two lines of text
local function createButton(x, y, width, height, text, smallText, color, lightColor, onPress)
	local box = createBox(x, y, width, height, color, view)
	local parts = { box }
	local function add(label)
		guiLabelSetVerticalAlign(label, "center")
		parts[#parts + 1] = label
	end
	if smallText then
		add(createText(0, 4, width, height / 2 - 4, text, box, "default-bold-small", "center"))
		add(createText(0, height / 2, width, height / 2 - 4, smallText, box, "default-small", "center", 175, 175, 185))
	else
		add(createText(0, 0, width, height, text, box, "default-bold-small", "center"))
	end
	for _, part in ipairs(parts) do
		addEventHandler("onClientGUIClick", part, function(button)
			if button == "left" then
				onPress()
			end
		end, false)
		addEventHandler("onClientMouseEnter", part, function()
			setColor(box, lightColor)
		end, false)
		addEventHandler("onClientMouseLeave", part, function()
			setColor(box, color)
		end, false)
	end
	return parts[2]
end

local function getMoney(kind)
	return tonumber(getElementData(localPlayer, kind)) or 0
end

local function formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function shorten(text, length)
	return #text > length and text:sub(1, length - 3) .. "..." or text
end

local function formatDistance(metres)
	if metres >= 1000 then
		return ("%.1f km"):format(metres / 1000)
	end
	return math.floor(metres / 10 + 0.5) * 10 .. " m"
end

local function askPrice()
	price = nil
	if destination == 0 then
		triggerServerEvent("tesla:quote", localPlayer, 0, place.x, place.y, place.z)
	elseif destination then
		triggerServerEvent("tesla:quote", localPlayer, destination)
	end
end

-- The map

local function getMapPlace(x, y)
	return (x + 3000) / 6000 * MAP_SIZE, (3000 - y) / 6000 * MAP_SIZE
end

local function getMapCorner() -- on the screen
	local x, y = guiGetPosition(wPhoneMenu, false)
	return x + SCREEN_X, y + SCREEN_Y + HEADER + MAP_TOP
end

local function getCursor()
	local x, y = getCursorPosition()
	if not x then
		return nil
	end
	local width, height = guiGetScreenSize()
	return x * width, y * height
end

-- Moves the map, but not over its edges
local function setMapPlace(u, v, zoom)
	map.zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, zoom or map.zoom))
	local width, height = WIDTH / map.zoom / 2, MAP_HEIGHT / map.zoom / 2
	map.u = math.max(width, math.min(MAP_SIZE - width, u))
	map.v = math.max(height, math.min(MAP_SIZE - height, v))
end

-- Zooms, and what is under the cursor stays there
local function zoomMap(factor, x, y)
	local left, top = getMapCorner()
	local fromX, fromY = x and x - left - WIDTH / 2 or 0, y and y - top - MAP_HEIGHT / 2 or 0
	local u, v = map.u + fromX / map.zoom, map.v + fromY / map.zoom
	local zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, map.zoom * factor))
	setMapPlace(u - fromX / zoom, v - fromY / zoom, zoom)
end

local function centerMap()
	local x, y = getElementPosition(localPlayer)
	setMapPlace(getMapPlace(x, y))
end

local function drawDot(left, top, x, y, radius, color)
	local u, v = getMapPlace(x, y)
	local dotX, dotY = left + WIDTH / 2 + (u - map.u) * map.zoom, top + MAP_HEIGHT / 2 + (v - map.v) * map.zoom
	if dotX > left + radius + 2 and dotX < left + WIDTH - radius - 2 and dotY > top + radius + 2 and dotY < top + MAP_HEIGHT - radius - 2 then
		dxDrawCircle(dotX, dotY, radius + 2, 0, 360, tocolor(0, 0, 0, 255), tocolor(0, 0, 0, 255), 24, 1, true)
		dxDrawCircle(dotX, dotY, radius, 0, 360, color, color, 24, 1, true)
	end
end

local function renderMap()
	if not isElement(map.box) or not isElement(map.texture) then
		return
	end

	local cursorX, cursorY = getCursor()
	if map.drag then
		local drag = map.drag
		if not cursorX then
			map.drag = nil
		else
			if math.abs(cursorX - drag.x) + math.abs(cursorY - drag.y) > 4 then
				drag.isMoved = true
			end
			if drag.isMoved then
				setMapPlace(drag.u - (cursorX - drag.x) / map.zoom, drag.v - (cursorY - drag.y) / map.zoom)
			end
			if not getKeyState("mouse1") then
				map.drag = nil
				if not drag.isMoved and not map.isAsking then
					local left, top = getMapCorner()
					local u, v = map.u + (drag.x - left - WIDTH / 2) / map.zoom, map.v + (drag.y - top - MAP_HEIGHT / 2) / map.zoom
					map.isAsking = true
					triggerServerEvent("tesla:pick", localPlayer, u / MAP_SIZE * 6000 - 3000, 3000 - v / MAP_SIZE * 6000)
				end
			end
		end
	end

	if isMainMenuActive() or isConsoleActive() then
		return -- it would be drawn over them
	end
	local left, top = getMapCorner()
	local width, height = WIDTH / map.zoom, MAP_HEIGHT / map.zoom
	dxDrawImageSection(left, top, WIDTH, MAP_HEIGHT, map.u - width / 2, map.v - height / 2, width, height, map.texture, 0, 0, 0, tocolor(255, 255, 255, 255), true)
	local x, y = getElementPosition(localPlayer)
	drawDot(left, top, x, y, 4, tocolor(70, 160, 255, 255))
	if place then
		drawDot(left, top, place.x, place.y, 5, tocolor(232, 52, 59, 255))
	end
end

local function openMap()
	map.isOpen, map.isAsking, map.drag = true, false, nil
	map.texture = dxCreateTexture(MAP_FILE, "argb", true, "clamp")
	map.zoom = 1.2
	if place then
		setMapPlace(getMapPlace(place.x, place.y))
	else
		centerMap()
	end
	addEventHandler("onClientRender", root, renderMap)
end

local function closeMap()
	if map.isOpen then
		map.isOpen, map.drag = false, nil
		removeEventHandler("onClientRender", root, renderMap)
		if isElement(map.texture) then
			destroyElement(map.texture)
		end
	end
end

local function drawMap()
	createText(12, 4, 197, 18, "Click where you want to go", view, "default-bold-small")
	map.box = createBox(0, MAP_TOP, WIDTH, MAP_HEIGHT, CARD, view)
	if not isElement(map.texture) then
		createText(10, 80, 201, 40, "The map is not available right now.", map.box, "default-normal", "center")
	end
	addEventHandler("onClientGUIMouseDown", map.box, function(button)
		local x, y = getCursor()
		if button == "left" and x then
			map.drag = { x = x, y = y, u = map.u, v = map.v }
		end
	end, false)
	addEventHandler("onClientMouseWheel", map.box, function(direction)
		zoomMap(direction > 0 and 1.3 or 1 / 1.3, getCursor())
	end, false)

	local y = MAP_TOP + MAP_HEIGHT + 4
	createButton(12, y, 40, 22, "-", nil, CARD, CARD_LIGHT, function()
		zoomMap(1 / 1.5)
	end)
	createButton(56, y, 40, 22, "+", nil, CARD, CARD_LIGHT, function()
		zoomMap(1.5)
	end)
	createButton(100, y, 109, 22, "Where I am", nil, CARD, CARD_LIGHT, centerMap)

	local text = message or place and shorten(place.name, 60) or "Drag the map to move it. Use the mouse wheel to zoom."
	createText(12, y + 26, 197, 30, text, view, place and not message and "default-bold-small" or "default-small", "center", message and 255 or 235,
		message and 110 or 235, message and 110 or 240)

	createButton(12, HEIGHT - HEADER - 44, 96, 40, "Back", nil, CARD, CARD_LIGHT, function()
		message = nil
		closeMap()
		drawView()
	end)
	local cost = place and (not place.price and "..." or place.price.amount and formatMoney(place.price.amount) .. ", " .. formatDistance(place.price.metres) or "-") or nil
	createButton(113, HEIGHT - HEADER - 44, 96, 40, "Go here", cost, place and RED or CARD, place and RED_LIGHT or CARD, function()
		if place then
			destination, message = 0, nil
			price = place.price -- or it comes in a moment
			closeMap()
			drawView()
		end
	end)
end

-- Ordering

local function drawOrder()
	createText(12, 4, 197, 18, "Where do you want to go?", view, "default-bold-small")
	local y = 24
	local function addChoice(number, name, onPress)
		local isChosen = destination == number
		createButton(12, y, 197, 30, name, nil, isChosen and RED or CARD, isChosen and RED_LIGHT or CARD_LIGHT, onPress)
		y = y + 35
	end
	for number, name in ipairs(info.destinations) do
		addChoice(number, name, function()
			destination, message = number, nil
			askPrice()
			drawView()
		end)
	end
	addChoice(0, destination == 0 and place and shorten(place.name, 30) or "Pick on the map", function()
		message = nil
		openMap()
		drawView()
	end)

	y = y + 4
	createText(12, y, 197, 18, "Pay with", view, "default-bold-small")
	for number, choice in ipairs({ { "bank", "Bank", "bankmoney" }, { "cash", "Cash", "money" } }) do
		local isChosen = method == choice[1]
		createButton(12 + (number - 1) * 101, y + 20, 96, 40, choice[2], formatMoney(getMoney(choice[3])), isChosen and RED or CARD,
			isChosen and RED_LIGHT or CARD_LIGHT, function()
				method, message = choice[1], nil
				drawView()
			end)
	end

	y = y + 68
	local cost = "from " .. formatMoney(info.price)
	if destination then
		cost = not price and "..." or price.amount and formatMoney(price.amount) or "-"
	end
	createText(12, y, 112, 18, price and price.metres and "Price (" .. formatDistance(price.metres) .. ")" or "Price", view, "default-bold-small")
	createText(125, y, 84, 18, cost, view, "default-bold-small", "right")
	local text = message or destination and "The money is taken right away. There is no money back if you cancel or don't get in."
		or formatMoney(info.price) .. " for the first km, then " .. formatMoney(info.kmPrice) .. " for each extra km."
	createText(12, y + 20, 197, 44, text, view, "default-small", "left", isError and message and 255 or 160, isError and message and 110 or 160,
		isError and message and 110 or 170)

	createButton(12, HEIGHT - HEADER - 48, 197, 38, isWaiting and "Ordering..." or "Order", nil, RED, RED_LIGHT, function()
		if isWaiting then
			return
		elseif not destination then
			message, isError = "Choose where you want to go first.", true
		elseif not price then
			return -- it comes in a moment
		else
			isWaiting, message = true, nil
			if destination == 0 then
				triggerServerEvent("tesla:order", localPlayer, 0, method, price.amount, place.x, place.y, place.z)
			else
				triggerServerEvent("tesla:order", localPlayer, destination, method, price.amount)
			end
		end
		drawView()
	end)
end

local function getRideTexts()
	local seconds = status.seconds or 0
	local time = seconds < 50 and "Less than 1 min" or "About " .. math.ceil(seconds / 60) .. " min"
	if status.state == "queued" then
		return "You are in line", status.before == 1 and "1 ride before you" or status.before .. " rides before you",
			"The car comes as soon as it's free. Stay close to where you ordered it."
	elseif status.state == "coming" then
		return "Your car is coming", time, formatDistance(status.metres or 0) .. " away. The red arrow shows where it stops, and the red dot on your map is the car."
	elseif status.state == "waiting" then
		return "Your car is here", ("%d:%02d left"):format(math.floor((status.left or 0) / 60), (status.left or 0) % 60),
			"Get in as a passenger. It leaves shortly after you got in. Friends can get in after you."
	elseif status.state == "riding" then
		return "Enjoy your ride", time, formatDistance(status.metres or 0) .. " to go. The car obeys the speed limits and traffic lights."
	end
	return "You are there", "Get out", "Thank you for riding with us."
end

local function drawRide()
	local title, big, text = getRideTexts()
	labels.title = createText(12, 14, 197, 20, title, view, "default-bold-small", "center")
	labels.big = createText(6, 40, 209, 30, big, view, "clear-normal", "center")
	labels.text = createText(12, 76, 197, 66, text, view, "default-small", "center", 175, 175, 185)

	local card = createBox(12, 150, 197, 58, CARD, view)
	createText(0, 5, 197, 16, "Your destination", card, "default-small", "center", 175, 175, 185)
	createText(4, 21, 189, 32, shorten(status.destination, 56), card, "default-bold-small", "center")

	if status.state ~= "arrived" then
		local isRiding = status.state == "riding"
		local name = isRiding and "Stop here" or "Cancel ride"
		createText(12, HEIGHT - HEADER - 82, 197, 30, isSure and "There is no money back." or "", view, "default-small", "center", 255, 110, 110)
		createButton(12, HEIGHT - HEADER - 48, 197, 38, isSure and "Press again: " .. name or name, nil, isSure and RED or CARD, isSure and RED_LIGHT or CARD_LIGHT, function()
			if isTimer(sureTimer) then
				killTimer(sureTimer)
			end
			if isSure then
				isSure = false
				triggerServerEvent("tesla:cancel", localPlayer)
			else
				isSure = true
				sureTimer = setTimer(function()
					isSure = false
					drawView()
				end, 4000, 1)
			end
			drawView()
		end)
	end
end

function drawView()
	if not isElement(screen) then
		return
	end
	if isElement(view) then
		destroyElement(view)
	end
	labels = {}
	view = createBox(0, HEADER, WIDTH, HEIGHT - HEADER, BACKGROUND, screen)
	shown = status and status.state
	if status then
		closeMap()
		drawRide()
	elseif map.isOpen then
		drawMap()
	elseif info then
		drawOrder()
	else
		createText(12, 100, 197, 40, message or "Connecting...", view, "default-normal", "center")
	end
end

-- Opens or closes the app, like the other apps of the phone
function toggleTesla(state)
	if not state then
		closeMap()
		if isTimer(loadTimer) then
			killTimer(loadTimer)
		end
		if isTimer(sureTimer) then
			killTimer(sureTimer)
		end
		if isElement(screen) then
			destroyElement(screen)
		end
		screen, view, isSure, isWaiting, message = nil, nil, false, false, nil
		return
	end
	if not isPhoneGUICreated() or isElement(screen) then
		return
	end
	screen = createBox(SCREEN_X, SCREEN_Y, WIDTH, HEIGHT, BACKGROUND, wPhoneMenu)
	guiCreateStaticImage(10, 6, 48, 48, "images/tesla.png", false, screen)
	createText(64, 12, 150, 16, "Tesla", screen, "default-bold-small")
	createText(64, 29, 150, 16, "Self-driving taxi", screen, "default-small", "left", 175, 175, 185)
	drawView()
	triggerServerEvent("tesla:open", localPlayer)
	loadTimer = setTimer(function()
		if not info then
			message = "No connection. Try again later."
			drawView()
		end
	end, 4000, 1)
end

addEvent("tesla:app", true)
addEventHandler("tesla:app", localPlayer, function(newInfo)
	info = newInfo
	if destination then
		askPrice() -- the player may be somewhere else now
	end
	drawView()
end)

addEvent("tesla:price", true)
addEventHandler("tesla:price", localPlayer, function(number, amount, metres, x, y)
	local newPrice = { amount = amount, metres = metres }
	if number == 0 then
		if not place or getDistanceBetweenPoints2D(place.x, place.y, x, y) > 5 then
			return -- of a place that was clicked before
		end
		place.price = newPrice
	end
	if number == destination then
		price = newPrice
	end
	if not status then
		drawView()
	end
end)

addEvent("tesla:place", true)
addEventHandler("tesla:place", localPlayer, function(newPlace)
	map.isAsking = false
	if map.isOpen then
		if newPlace then
			place = newPlace
			if destination == 0 then
				price = nil -- that was for the place before
			end
		end
		message, isError = not newPlace and "There is no road there. Click closer to a road." or nil, true
		drawView()
	end
end)

addEvent("tesla:status", true)
addEventHandler("tesla:status", localPlayer, function(newStatus)
	local before = status
	status = newStatus
	if not isElement(screen) then
		return
	end
	if status and shown == status.state and isElement(labels.title) then
		-- only the numbers changed
		local title, big, text = getRideTexts()
		guiSetText(labels.title, title)
		guiSetText(labels.big, big)
		guiSetText(labels.text, text)
	elseif status or before or shown then
		isSure = false
		if not status then
			askPrice() -- the ride is over, so the next one starts somewhere else
		end
		drawView()
	end
end)

addEvent("tesla:answer", true)
addEventHandler("tesla:answer", localPlayer, function(problem)
	isWaiting = false
	message, isError = problem or nil, problem and true or false
	drawView()
end)

addEventHandler("onClientResourceStop", root, function(resource)
	if getResourceName(resource) == "gps" then
		info, status = nil, false
		toggleTesla(false)
	end
end)
