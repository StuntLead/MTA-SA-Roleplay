-- The Dash Cam app: the owner's cars with a dash cam and their recordings. The cameras are in pd-system (pd-system/cams).

local WIDTH, HEIGHT = 221, 390 -- the phone's screen
local SCREEN_X, SCREEN_Y, HEADER = 22, 83, 60 -- the app in the phone, and its title above the view
local BACKGROUND, CARD, CARD_LIGHT, BLUE, BLUE_LIGHT = "FF101012", "FF242429", "FF3A3A42", "FF1E6FD0", "FF3485E8"
local BUTTON, BUTTON_LIGHT, RED, RED_LIGHT = "FF35353D", "FF4A4A55", "FFB3242B", "FFD0343B"
local CARDS_PER_PAGE, CARD_HEIGHT = 3, 76

local screen, view -- the app, and the part of it that changes
local cars, recordings -- nil until the server sent them
local tab, page = "cars", 1
local message, isError = nil, false
local confirmDeleteID
local loadTimer, refreshTimer, messageTimer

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

local function createButton(x, y, width, height, text, color, lightColor, parent, onPress)
	local box = createBox(x, y, width, height, color, parent)
	local label = createText(0, 0, width, height, text, box, "default-bold-small", "center")
	guiLabelSetVerticalAlign(label, "center")
	for _, part in ipairs({ box, label }) do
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
	return label
end

local function shorten(text, length)
	return #text > length and text:sub(1, length - 3) .. "..." or text
end

-- Names end with the plate, and that part always stays
local function shortenName(name)
	local car, plate = name:match("^(.-)( %([^()]*%))$")
	if not car then
		return shorten(name, 28)
	end
	return shorten(car, math.max(8, 28 - #plate)) .. plate
end

local function formatDate(timestamp)
	local time = getRealTime(timestamp)
	return ("%02d/%02d/%04d %02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute)
end

local function showMessage(text, isProblem)
	message, isError = text, isProblem
	if isTimer(messageTimer) then
		killTimer(messageTimer)
	end
	messageTimer = text and setTimer(function()
		message = nil
		drawView()
	end, 6000, 1)
end

-- Three small buttons in a row at the bottom of a card
local function createCardButtons(card, buttons)
	for i, button in ipairs(buttons) do
		local isRed = button.isRed
		createButton(6 + (i - 1) * 63, CARD_HEIGHT - 28, 59, 22, button.text, isRed and RED or BUTTON, isRed and RED_LIGHT or BUTTON_LIGHT, card, button.onPress)
	end
end

local function drawCar(card, car)
	createText(8, 4, 184, 16, shortenName(car.name), card, "default-bold-small")
	createText(8, 20, 184, 14, shorten(car.area, 34), card, "default-small", "left", 175, 175, 185)
	createText(8, 33, 184, 14, car.seconds > 1 and ("Recorded %d:%02d"):format(math.floor(car.seconds / 60), car.seconds % 60) or "Nothing recorded yet", card,
		"default-small", "left", 120, 170, 235)
	createCardButtons(card, {
		{ text = "Live", onPress = function() triggerServerEvent("dashcam:live", localPlayer, car.camera) end },
		{ text = "Replay", onPress = function() triggerServerEvent("dashcam:replay", localPlayer, car.camera) end },
		{ text = "Save", onPress = function() triggerServerEvent("dashcam:save", localPlayer, car.camera) end },
	})
end

local function drawRecording(card, recording)
	createText(8, 4, 184, 16, shortenName(recording.name), card, "default-bold-small")
	createText(8, 20, 184, 14, shorten(recording.area, 34), card, "default-small", "left", 175, 175, 185)
	createText(8, 33, 184, 14, formatDate(recording.recorded) .. (recording.isGiven and ", LSPD has it" or ""), card, "default-small", "left", 120, 170, 235)
	local isSure = confirmDeleteID == recording.id
	createCardButtons(card, {
		{ text = "Watch", onPress = function() triggerServerEvent("dashcam:watch", localPlayer, recording.id) end },
		{ text = recording.isGiven and "Given" or "To LSPD", onPress = function() triggerServerEvent("dashcam:give", localPlayer, recording.id) end },
		{ text = isSure and "Sure?" or "Delete", isRed = isSure, onPress = function()
			if isSure then
				confirmDeleteID = nil
				triggerServerEvent("dashcam:delete", localPlayer, recording.id)
			else
				confirmDeleteID = recording.id
				drawView()
			end
		end },
	})
end

function drawView()
	if not isElement(screen) then
		return
	end
	if isElement(view) then
		destroyElement(view)
	end
	view = createBox(0, HEADER, WIDTH, HEIGHT - HEADER, BACKGROUND, screen)

	for i, name in ipairs({ "cars", "recordings" }) do
		local isChosen = tab == name
		createButton(12 + (i - 1) * 100, 0, 97, 24, i == 1 and "My cars" or "Recordings", isChosen and BLUE or CARD, isChosen and BLUE_LIGHT or CARD_LIGHT, view, function()
			tab, page, confirmDeleteID = name, 1, nil
			drawView()
		end)
	end

	local list = tab == "cars" and cars or tab == "recordings" and recordings
	if not list then
		createText(12, 120, 197, 40, message or "Connecting...", view, "default-normal", "center")
		return
	end
	local pages = math.max(1, math.ceil(#list / CARDS_PER_PAGE))
	page = math.max(1, math.min(pages, page))
	if #list == 0 then
		createText(16, 60, 189, 150, tab == "cars" and "None of your cars has a dash cam.\n\nBuy one at an electronics store or a car parts shop, and put it in the inventory of your car."
			or "You have no saved recordings.\n\nAfter something happened, choose your car and press Save. It keeps the last 3 minutes.", view, "default-normal", "center", 190, 190, 200)
	end
	for i = 1, CARDS_PER_PAGE do
		local entry = list[(page - 1) * CARDS_PER_PAGE + i]
		if entry then
			local card = createBox(12, 30 + (i - 1) * (CARD_HEIGHT + 5), 197, CARD_HEIGHT, CARD, view);
			(tab == "cars" and drawCar or drawRecording)(card, entry)
		end
	end

	local y = 30 + CARDS_PER_PAGE * (CARD_HEIGHT + 5)
	if message then
		createText(8, y, 205, 28, message, view, "default-small", "center", isError and 255 or 120, isError and 110 or 230, isError and 110 or 140)
	end
	if pages > 1 then
		y = HEIGHT - HEADER - 24
		createButton(12, y, 40, 20, "<", CARD, CARD_LIGHT, view, function()
			page = page - 1
			drawView()
		end)
		createText(60, y + 3, 101, 16, page .. " / " .. pages, view, "default-small", "center")
		createButton(169, y, 40, 20, ">", CARD, CARD_LIGHT, view, function()
			page = page + 1
			drawView()
		end)
	end
end

-- Opens or closes the app, like the other apps of the phone
function toggleDashCam(state)
	if not state then
		for _, timer in ipairs({ loadTimer or false, refreshTimer or false, messageTimer or false }) do
			if isTimer(timer) then
				killTimer(timer)
			end
		end
		if isElement(screen) then
			destroyElement(screen)
		end
		screen, view, cars, recordings, message, confirmDeleteID = nil, nil, nil, nil, nil, nil
		return
	end
	if not isPhoneGUICreated() or isElement(screen) then
		return
	end
	tab, page = "cars", 1
	screen = createBox(SCREEN_X, SCREEN_Y, WIDTH, HEIGHT, BACKGROUND, wPhoneMenu)
	guiCreateStaticImage(10, 6, 48, 48, "images/dashcam.png", false, screen)
	createText(64, 12, 150, 16, "Dash Cam", screen, "default-bold-small")
	createText(64, 29, 150, 16, "Your car sees everything", screen, "default-small", "left", 175, 175, 185)
	drawView()
	triggerServerEvent("dashcam:open", localPlayer)
	loadTimer = setTimer(function()
		if not cars then
			message = "No connection. Try again later."
			drawView()
		end
	end, 4000, 1)
	refreshTimer = setTimer(function()
		if cars and tab == "cars" then
			triggerServerEvent("dashcam:open", localPlayer)
		end
	end, 10000, 0)
end

addEvent("dashcam:app", true)
addEventHandler("dashcam:app", localPlayer, function(newCars, newRecordings)
	if isElement(screen) then
		cars, recordings = newCars, newRecordings
		drawView()
	end
end)

addEvent("dashcam:answer", true)
addEventHandler("dashcam:answer", localPlayer, function(text, isProblem, isWatching)
	if isWatching then
		triggerServerEvent("phone:applyPhone", localPlayer, "phone_out") -- out of the hand
		hidePhoneGUI()
		setElementData(localPlayer, "exclusiveGUI", true, false) -- of the camera's view, until that ends
	elseif isElement(screen) then
		showMessage(text, isProblem)
		drawView()
	end
end)
