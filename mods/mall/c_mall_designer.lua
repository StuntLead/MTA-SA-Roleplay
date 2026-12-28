--[[
	Designing and buying a car at Premium Cars: MallDesigner.open(car ID). The car stands on the turning platform and can be
	turned with the mouse. The panel on the right has a page for each kind of choice, and always shows the price.
]]

MallDesigner = {}

local STORE, STAGE = Mall.CAR_STORE, Mall.SHOWROOM.places[1]
local FOV, DISTANCE, SIDE = 50, 6.4, 0.32 -- SIDE: how far the car is left of the middle, because of the panel
local START_YAW, START_PITCH = math.rad(200), 0.16
local MIN_PITCH, MAX_PITCH, MIN_ZOOM, MAX_ZOOM = 0.02, 0.36, 0.6, 1.2
local PANEL_WIDTH, PANEL_HEIGHT, PANEL_MARGIN, CONTENT = 440, 946, 40, 366
local CARS_PER_PAGE, COLORS_PER_ROW = 7, 8
local TINTED = { "vehiclegeneric256", "hotdog92glass128", "okoshko", "@hite" } -- the textures of windows
local TABS = { { "car", "Car" }, { "paint", "Paint" }, { "wheels", "Wheels" }, { "body", "Body" }, { "extras", "Extras" }, { "engine", "Engine" } }
local GOLD, WHITE, GRAY, GOOD, BAD = MallPanel.GOLD, MallPanel.WHITE, MallPanel.GRAY, MallPanel.GOOD, MallPanel.BAD
local line, button = MallPanel.line, MallPanel.button

local view -- while it's open: { car, design, vehicle, tab, yaw, pitch, zoom, options, ... }
local saved -- { car ID, design }, for the next time
local tintShader
local drive -- during a test drive: when it ends
local scale = 1

---- The car on the platform

local function updateLook()
	local vehicle, design = view.vehicle, view.design
	if not vehicle then
		return
	end
	Mall.applyDesign(vehicle, design)
	setVehicleOverrideLights(vehicle, view.tab == "extras" and 2 or 1)
	if setVehiclePlateText then
		setVehiclePlateText(vehicle, design.plate or "PREMIUM")
	end
	tintShader = tintShader or dxCreateShader("mall/files/tint.fx", 1, 100, true, "vehicle")
	for _, texture in ipairs(tintShader and TINTED or {}) do
		engineRemoveShaderFromWorldTexture(tintShader, texture, vehicle)
		if design.hasTint then
			engineApplyShaderToWorldTexture(tintShader, texture, vehicle)
		end
	end
end

local function change(action)
	return function()
		action()
		view.confirming, view.message = nil, nil
		updateLook()
	end
end

-- Which parts fit on this car, by slot
local function readOptions()
	view.options = {}
	local slots = { Mall.WHEEL_SLOT }
	for _, part in ipairs(view.car.hasParts and Mall.CAR_PARTS or {}) do
		table.insert(slots, part[1])
	end
	for _, slot in ipairs(slots) do
		local upgrades = view.vehicle and getVehicleCompatibleUpgrades(view.vehicle, slot) or {}
		if #upgrades > 0 then
			view.options[slot] = upgrades
		end
	end
	for slot in pairs(view.design.parts) do
		if not view.options[slot] then
			view.design.parts[slot] = nil
		end
	end
	view.canTune = exports.vehicle_manager:canVehicleBeTuned(view.car.model)
	view.hasPlate = view.vehicle and exports.vehicle:hasVehiclePlates(view.vehicle)
end

local function setCar(car, design)
	if view.vehicle then
		destroyElement(view.vehicle)
	end
	if not design and view.car and view.car.id ~= car.id then
		view.design.parts, view.design.tuning = {}, {}
	end
	view.car, view.design = car, design or view.design
	view.vehicle = MallShowroom.createCar(car.model, STAGE[1], STAGE[2], STAGE[3], STAGE[4]) or nil
	view.isSettled = false
	view.confirming, view.message = nil, nil
	readOptions()
	if not view.canTune then
		view.design.tuning = {}
	end
	if not view.hasPlate then
		view.design.plate = false
	end
	updateLook()
end

---- Buying

local function getBalance(method)
	local key = method == "cash" and "money" or method == "bank" and "bankmoney" or "credits"
	return tonumber(getElementData(localPlayer, key)) or 0
end

local function showMessage(text, isGood)
	view.message, view.messageColor = text, isGood and GOOD or BAD
end

local function isPlateFine()
	if view.design.plate and not Mall.isPlate(view.design.plate) then
		showMessage("A number plate has 2 to 8 letters and digits.")
		return false
	end
	return true
end

local function buy(method)
	if view.isWaiting or not isPlateFine() then
		return
	elseif view.confirming ~= method then
		view.confirming, view.message = method, nil
		return
	end
	view.confirming, view.isWaiting = nil, true
	local price, credits = Mall.getDesignPrice(view.car, view.design)
	triggerServerEvent("mall:car:buy", resourceRoot, view.car.id, view.design, method, price, credits)
end

addEvent("mall:car:result", true)
addEventHandler("mall:car:result", resourceRoot, function(isSold, message)
	if isSold then
		saved = nil
		if view then
			view.isSold = true
			MallDesigner.close()
		end
	elseif view then
		view.isWaiting = false
		showMessage(message or "That isn't possible.")
	end
end)

local function startTestDrive()
	if isPlateFine() and getTickCount() > (view.nextTry or 0) then
		view.nextTry = getTickCount() + 3000
		triggerServerEvent("mall:car:startTestDrive", resourceRoot, view.car.id, view.design)
	end
end

local function offer()
	if not isPlateFine() then
		return
	end
	local id, design = view.car.id, view.design
	view.isAsking = true
	MallBags.askCustomer("Show the " .. view.car.name, false, function(name)
		triggerServerEvent("mall:car:offer", resourceRoot, id, design, name)
	end, function()
		if view then
			view.isAsking = false
		end
	end)
end

---- The pages of the panel

-- "Spoiler  < Standard >", with the price below the name
local function drawChoice(title, text, value, price, x, y, width, step)
	local height, size = 40 * scale, 30 * scale
	local half = width * 0.42
	dxDrawRectangle(x, y, width, height, tocolor(255, 255, 255, 14))
	line(title, x + 10 * scale, y + 2 * scale, half, 20 * scale, WHITE)
	line(text, x + 10 * scale, y + 20 * scale, half, 18 * scale, GRAY)
	local left = x + half
	button("<", left, y + 5 * scale, size, size, change(function() step(-1) end))
	button(">", x + width - size - 5 * scale, y + 5 * scale, size, size, change(function() step(1) end))
	line(value, left + size, y, width - half - size * 2 - 5 * scale, height, price and GOLD or WHITE, "center")
end

local pages = {}

function pages.car(x, y, width)
	local cars = Mall.getCars()
	local count = math.max(1, math.ceil(#cars / CARS_PER_PAGE))
	view.page = math.max(1, math.min(count, view.page))
	for row = 1, CARS_PER_PAGE do
		local car = cars[(view.page - 1) * CARS_PER_PAGE + row]
		if car then
			local isSelected = car.id == view.car.id
			local isHovered = MallPanel.area(x, y, width, 40 * scale, function()
				if not isSelected and not view.isWaiting then
					setCar(car)
				end
			end)
			dxDrawRectangle(x, y, width, 40 * scale, isSelected and MallPanel.color(GOLD, 70) or tocolor(255, 255, 255, isHovered and 45 or 14))
			line(car.name, x + 10 * scale, y, width * 0.62, 40 * scale, WHITE)
			line(car.stock > 0 and MallTools.formatMoney(car.price) or "Sold out", x, y, width - 10 * scale, 40 * scale, car.stock > 0 and GRAY or BAD, "right")
		end
		y = y + 45 * scale
	end
	if count > 1 then
		button("<", x, y, 40 * scale, 34 * scale, function() view.page = view.page - 1 end)
		line(("Page %d of %d"):format(view.page, count), x, y, width, 34 * scale, GRAY, "center")
		button(">", x + width - 40 * scale, y, 40 * scale, 34 * scale, function() view.page = view.page + 1 end)
	end
end

function pages.paint(x, y, width)
	local half = (width - 10 * scale) / 2
	for number, name in ipairs({ "Main color", "Second color" }) do
		button(name, x + (number - 1) * (half + 10 * scale), y, half, 36 * scale, function() view.colorNumber = number end, view.colorNumber == number)
	end
	y = y + 52 * scale
	local key, gap = "color" .. view.colorNumber, 8 * scale
	local size = (width - gap * (COLORS_PER_ROW - 1)) / COLORS_PER_ROW
	for index, rgb in ipairs(Mall.CAR_COLORS) do
		local column, row = (index - 1) % COLORS_PER_ROW, math.floor((index - 1) / COLORS_PER_ROW)
		MallPanel.swatch(rgb, x + column * (size + gap), y + row * (size + gap), size, view.design[key] == index, change(function()
			view.design[key] = index
		end))
	end
	line("All colors are in the price. Some cars only have one.", x, y + 4 * (size + gap) + 6 * scale, width, 24 * scale, GRAY)
end

function pages.wheels(x, y, width)
	local upgrades = view.options[Mall.WHEEL_SLOT]
	if not upgrades then
		return line("There are no other wheels for this one.", x, y, width, 40 * scale, GRAY, "center")
	end
	local gap = 8 * scale
	local size = (width - gap * 2) / 3
	local design = view.design
	for index = 0, #upgrades do
		local upgrade = upgrades[index]
		button(upgrade and (Mall.WHEELS[upgrade] or "Style " .. index) or "Standard", x + index % 3 * (size + gap), y + math.floor(index / 3) * 44 * scale, size, 36 * scale, change(function()
			design.parts[Mall.WHEEL_SLOT] = upgrade
		end), design.parts[Mall.WHEEL_SLOT] == upgrade)
	end
	line("New wheels: " .. MallTools.formatMoney(Mall.WHEEL_PRICE), x, y + CONTENT * scale - 34 * scale, width, 24 * scale, GRAY)
end

function pages.body(x, y, width)
	local design, count = view.design, 0
	for _, part in ipairs(Mall.CAR_PARTS) do
		local slot, name, price = unpack(part)
		local upgrades = view.options[slot]
		if upgrades and count < 8 then
			count = count + 1
			local current = 0
			for index, upgrade in ipairs(upgrades) do
				current = design.parts[slot] == upgrade and index or current
			end
			drawChoice(name, MallTools.formatMoney(price), current == 0 and "Standard" or "Style " .. current, current > 0, x, y, width, function(step)
				design.parts[slot] = upgrades[(current + step) % (#upgrades + 1)]
			end)
			y = y + 45 * scale
		end
	end
	if count == 0 then
		line("There are no other body parts for this one.", x, y, width, 40 * scale, GRAY, "center")
	end
end

function pages.extras(x, y, width)
	local design = view.design
	line("Tinted windows", x, y, width, 36 * scale, GOLD)
	line(MallTools.formatMoney(Mall.TINT_PRICE), x + width * 0.42, y, width * 0.25, 36 * scale, GRAY)
	button(design.hasTint and "Yes" or "No", x + width * 0.72, y, width * 0.28, 36 * scale, change(function() design.hasTint = not design.hasTint end), design.hasTint)
	y = y + 60 * scale

	line("Headlights", x, y, width, 24 * scale, GOLD)
	line(MallTools.formatMoney(Mall.LIGHTS_PRICE), x + width * 0.42, y, width * 0.25, 24 * scale, GRAY)
	y = y + 32 * scale
	local gap = 7 * scale
	local size = (width - gap * (#Mall.LIGHT_COLORS - 1)) / #Mall.LIGHT_COLORS
	for index, rgb in ipairs(Mall.LIGHT_COLORS) do
		MallPanel.swatch(rgb, x + (index - 1) * (size + gap), y, size, design.lights == index, change(function() design.lights = index end))
	end
	y = y + size + 28 * scale

	line("Own number plate", x, y, width, 24 * scale, GOLD)
	line(MallTools.formatMoney(Mall.PLATE_PRICE), x + width * 0.42, y, width * 0.25, 24 * scale, GRAY)
	y = y + 32 * scale
	if view.hasPlate then
		guiSetPosition(view.plateEdit, x, y, false)
		guiSetSize(view.plateEdit, width * 0.6, 34 * scale, false)
		line("2 to 8 letters and digits. Empty: the car gets any plate.", x, y + 42 * scale, width, 24 * scale, GRAY)
	else
		line("This one has no number plate.", x, y, width, 24 * scale, GRAY)
	end
end

function pages.engine(x, y, width)
	if not view.canTune then
		return line("There are no tuning parts for this one.", x, y, width, 40 * scale, GRAY, "center")
	end
	local tuning = view.design.tuning
	for _, category in ipairs(Mall.getTuning()) do
		local level = tuning[category.key] or 0
		local part = category.parts[level]
		drawChoice(category.name, part and part.cost .. " GCs" or "", part and part.name or category.stock, part ~= nil, x, y, width, function(step)
			local new = (level + step) % (#category.parts + 1)
			tuning[category.key] = new > 0 and new or nil
		end)
		line(category.info, x + 10 * scale, y + 42 * scale, width - 10 * scale, 22 * scale, GRAY)
		y = y + 76 * scale
	end
	line("These parts are always paid with GCs, like in the tuning shop.", x, y, width, 24 * scale, GRAY)
end

local function drawPanel()
	local screenWidth, screenHeight = guiGetScreenSize()
	scale = MallPanel.start(view.isAsking)
	local car, design = view.car, view.design
	local width, height = PANEL_WIDTH * scale, PANEL_HEIGHT * scale
	local x, y = screenWidth - width - PANEL_MARGIN * scale, (screenHeight - height) / 2
	local left, top, inner = MallPanel.background(STORE, x, y, width, height)
	line(car.name, left, top, inner, 26 * scale, WHITE, "center")
	line(("%d, %s"):format(car.year, car.stock > 0 and car.stock .. " in stock" or "sold out"), left, top + 26 * scale, inner, 24 * scale, car.stock > 0 and GRAY or BAD, "center")
	top = top + 62 * scale

	local gap = 5 * scale
	local size = (inner - gap * (#TABS - 1)) / #TABS
	for index, tab in ipairs(TABS) do
		button(tab[2], left + (index - 1) * (size + gap), top, size, 36 * scale, function()
			view.tab = tab[1]
			updateLook()
		end, view.tab == tab[1])
	end
	top = top + 52 * scale
	guiSetVisible(view.plateEdit, view.tab == "extras" and view.hasPlate and not view.isAsking)
	pages[view.tab](left, top, inner)
	top = top + CONTENT * scale

	local price, credits = Mall.getDesignPrice(car, design)
	local cost = Mall.getPriceInGC(price) + credits
	MallTools.drawText(MallTools.formatMoney(price) .. (credits > 0 and " + " .. credits .. " GC" or ""), left, top, inner, 46 * scale, MallPanel.color(WHITE), math.floor(27 * scale))
	line(price > car.price and ("%s for the car, %s for your design"):format(MallTools.formatMoney(car.price), MallTools.formatMoney(price - car.price)) or "or " .. cost .. " GCs",
		left, top + 46 * scale, inner, 22 * scale, GRAY, "center")
	top = top + 78 * scale

	for _, entry in ipairs({
		{ "cash", "Pay in cash", MallTools.formatMoney(getBalance("cash")) },
		{ "bank", "Pay by bank", MallTools.formatMoney(getBalance("bank")) },
		{ "gc", "Pay " .. cost .. " GCs", getBalance("gc") .. " GCs" },
	}) do
		local method, text, balance = unpack(entry)
		local isConfirming = view.confirming == method
		button(view.isWaiting and "One moment..." or isConfirming and "Click again to buy it" or text, left, top, inner * 0.62, 36 * scale, function() buy(method) end, isConfirming)
		line(balance, left, top, inner, 36 * scale, GRAY, "right")
		top = top + 41 * scale
	end
	local half = view.isStaff and (inner - 10 * scale) / 2 or inner
	button(("Test drive, %d minutes: %s"):format(Mall.TEST_DRIVE_TIME / 60, MallTools.formatMoney(Mall.TEST_DRIVE_PRICE)), left, top + 5 * scale, half, 36 * scale, startTestDrive)
	if view.isStaff then
		button("Show it to a customer", left + half + 10 * scale, top + 5 * scale, half, 36 * scale, offer)
	end
	top = top + 44 * scale
	if view.message then
		dxDrawText(view.message, left, top, left + inner, top + 40 * scale, MallPanel.color(view.messageColor), 1.1 * scale, "default", "center", "center", true, true)
	else
		line("Turn it with the mouse. The wheel zooms.", left, top, inner, 40 * scale, GRAY, "center")
	end
	button("Close (Backspace)", left, y + height - 46 * scale, inner, 32 * scale, MallDesigner.close)
end

---- The camera

local function setCamera()
	local distance = DISTANCE * view.zoom
	local x, y, z = STAGE[1], STAGE[2], STAGE[3] + 0.7
	local side = distance * math.tan(math.rad(FOV / 2)) * SIDE
	local rightX, rightY = -math.sin(view.yaw) * side, math.cos(view.yaw) * side
	local flat = distance * math.cos(view.pitch)
	setCameraMatrix(x + math.cos(view.yaw) * flat + rightX, y + math.sin(view.yaw) * flat + rightY, z + distance * math.sin(view.pitch), x + rightX, y + rightY, z, 0, FOV)
end

local function render()
	if view.vehicle and not view.isSettled then
		view.isSettled = MallShowroom.settle(view.vehicle, STAGE[1], STAGE[2], STAGE[3])
	end
	setCamera()
	drawPanel()
end

local function click(mouseButton, state, x, y)
	if mouseButton ~= "left" then
		return
	elseif state == "up" then
		view.isDragged = false
	elseif not view.isAsking and not MallPanel.press(x, y) and view then
		view.isDragged, view.cursor = true, { x, y }
	end
end

local function moveCursor(_, _, x, y)
	if view.isDragged then
		view.yaw = view.yaw - (x - view.cursor[1]) * 0.006
		view.pitch = math.max(MIN_PITCH, math.min(MAX_PITCH, view.pitch + (y - view.cursor[2]) * 0.003))
		view.cursor = { x, y }
	end
end

local function zoom(key)
	if not view.isAsking then
		view.zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, view.zoom + (key == "mouse_wheel_up" and -0.06 or 0.06)))
	end
end

local function pressBackspace()
	if not view.isAsking then
		MallDesigner.close()
	end
end

local KEYS = { mouse_wheel_up = zoom, mouse_wheel_down = zoom, backspace = pressBackspace }

---- Opening and closing

local function isInShowroom()
	local x, y, z = getElementPosition(localPlayer)
	return getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0 and Mall.getStoreAt(x, y, z, 2) == STORE
end

local function isClosed()
	local element = Mall.getElement(STORE)
	local status = element and getElementData(element, "status")
	return not status or status.locked
end

function MallDesigner.close()
	if not view then
		return
	end
	local old = view
	removeEventHandler("onClientRender", root, render)
	removeEventHandler("onClientClick", root, click)
	removeEventHandler("onClientCursorMove", root, moveCursor)
	for key, handler in pairs(KEYS) do
		unbindKey(key, "down", handler)
	end
	killTimer(old.timer)
	if old.isAsking then
		MallBags.closeDialog()
	end
	saved = not old.isSold and { old.car.id, old.design } or nil
	view = nil
	destroyElement(old.plateEdit)
	guiSetInputMode("allow_binds")
	if old.vehicle then
		destroyElement(old.vehicle)
	end
	MallShowroom.setHidden(false)
	setElementAlpha(localPlayer, old.alpha)
	setCameraTarget(localPlayer)
	MallTools.setCursor("designer", false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

-- id: the car, or nothing for the list. design: from the staff
function MallDesigner.open(id, design)
	if view or getElementData(localPlayer, "exclusiveGUI") then
		return
	elseif isClosed() then
		return outputChatBox("Premium Cars is closed.", 255, 0, 0)
	end
	if not design and saved and (not id or saved[1] == id) and Mall.getCar(saved[1]) then
		id, design = saved[1], saved[2]
	end
	local car = Mall.getCar(id) or Mall.getCars()[1]
	if not car then
		return outputChatBox("There are no cars yet. The leaders of the mall choose them with /mallcars.", 255, 194, 14)
	end
	view = {
		design = design or Mall.createDesign(), tab = id and "paint" or "car", page = 1, colorNumber = 1, yaw = START_YAW, pitch = START_PITCH, zoom = 1,
		alpha = getElementAlpha(localPlayer), isStaff = Mall.isStaffOnDuty(localPlayer),
		plateEdit = guiCreateEdit(0, 0, 200, 30, design and design.plate or "", false),
	}
	guiSetVisible(view.plateEdit, false)
	guiEditSetMaxLength(view.plateEdit, Mall.PLATE_LENGTH)
	addEventHandler("onClientGUIChanged", view.plateEdit, function()
		local text = guiGetText(source):upper():gsub("^%s+", ""):gsub("%s+$", "")
		view.design.plate = text ~= "" and text or false
		view.confirming, view.message = nil, nil
		updateLook()
	end)
	guiSetInputMode("no_binds_when_editing")
	MallShowroom.setHidden(true)
	setCar(car, view.design)
	view.timer = setTimer(function()
		if isPedDead(localPlayer) or getElementData(localPlayer, "loggedin") ~= 1 or not isInShowroom() or isClosed() then
			MallDesigner.close()
		end
	end, 300, 0)
	setElementAlpha(localPlayer, 0) -- only on this screen: they stand between the camera and the car
	setElementData(localPlayer, "exclusiveGUI", true, false)
	MallTools.setCursor("designer", true)
	addEventHandler("onClientRender", root, render)
	addEventHandler("onClientClick", root, click)
	addEventHandler("onClientCursorMove", root, moveCursor)
	for key, handler in pairs(KEYS) do
		bindKey(key, "down", handler)
	end
end

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if view and key == "mall:cars" then
		local car = Mall.getCar(view.car.id)
		if not car then
			MallDesigner.close()
			outputChatBox("This car isn't for sale any more.", 255, 0, 0)
		elseif car.hasParts ~= view.car.hasParts or car.model ~= view.car.model then
			setCar(car, view.design)
		else
			view.car, view.confirming = car, nil
		end
	end
end, false)

-- Somebody of the staff shows a car
addEvent("mall:car:offered", true)
addEventHandler("mall:car:offered", resourceRoot, function(seller, id, design)
	local car = Mall.getCar(id)
	if car then
		outputChatBox(seller .. " shows you the " .. car.name .. ".", 255, 194, 14)
		saved = { id, design }
		if isInShowroom() then
			MallDesigner.open(id, design)
		end
		if not view then
			outputChatBox("Press E at the car to see it.", 255, 194, 14)
		end
	end
end)

---- The test drive

local function endDrive()
	triggerServerEvent("mall:car:endTestDrive", resourceRoot)
end

local function drawDrive()
	local width, height = guiGetScreenSize()
	local left = math.max(0, math.ceil((drive - getTickCount()) / 1000))
	local boxWidth, y = 300, height * 0.05
	dxDrawRectangle((width - boxWidth) / 2, y, boxWidth, 58, tocolor(16, 16, 18, 215))
	dxDrawRectangle((width - boxWidth) / 2, y, boxWidth, 3, MallPanel.color(GOLD))
	dxDrawText(("Test drive %d:%02d"):format(math.floor(left / 60), left % 60), 0, y + 6, width, y + 34, MallPanel.color(left > 20 and WHITE or BAD), 1.6, "default-bold", "center", "center")
	dxDrawText("Backspace: back to the showroom", 0, y + 34, width, y + 54, MallPanel.color(GRAY), 1, "default", "center", "center")
end

-- seconds: false = it's over
addEvent("mall:car:testDrive", true)
addEventHandler("mall:car:testDrive", resourceRoot, function(seconds)
	if drive then
		removeEventHandler("onClientRender", root, drawDrive)
		unbindKey("backspace", "down", endDrive)
		drive = nil
	end
	if seconds then
		MallDesigner.close()
		drive = getTickCount() + seconds * 1000
		addEventHandler("onClientRender", root, drawDrive)
		bindKey("backspace", "down", endDrive)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, MallDesigner.close)
