--[[
	The jet showroom: the three aircraft on display, and the window where one chooses an aircraft and its colors. The chosen
	one stands on the big ring, and the camera turns around it.
]]

AirportShowroom = {}

local PANEL_WIDTH, MARGIN = 470, 40
local SPIN, DRAG = 7, 0.35 -- degrees per second, and for one pixel
local HALL = { -90.8, -59.2, -106.8, -77.2 } -- the camera stays inside
local EYE, LOOK = 4.2, 1.2 -- above the floor
local RING = VipAirport.DISPLAYS[1]
local VIEWS = { [519] = 14, [563] = 13, [511] = 13.5 } -- how far away the camera is
local USUAL_VIEW = 10.5
local DISPLAY_DISTANCE = 130

local shown = {} -- { vehicle, height is set }
local window -- { number, color1, color2, method, vehicle, angle, isDragging, isBusy }

local function makeVehicle(model, u, v, rotation, color1, color2)
	local x, y = VipAirport.toWorld(u, v)
	local vehicle = createVehicle(model, x, y, VipAirport.FLOOR + 2.2, 0, 0, rotation + VipAirport.ANGLE)
	if vehicle then
		setElementData(vehicle, "dbid", -1, false) -- other scripts expect one
		setElementFrozen(vehicle, true)
		setVehicleDamageProof(vehicle, true)
		setVehicleLocked(vehicle, true)
		local first, second = VipAirport.COLORS[color1], VipAirport.COLORS[color2]
		setVehicleColor(vehicle, first[1], first[2], first[3], second[1], second[2], second[3], first[1], first[2], first[3], second[1], second[2], second[3])
	end
	return vehicle
end

-- Puts it on its wheels, as soon as the model is there
local function settle(entry)
	local vehicle = entry.vehicle
	local height = isElementStreamedIn(vehicle) and getElementDistanceFromCentreOfMassToBaseOfModel(vehicle)
	if height and height > 0 then
		local x, y = getElementPosition(vehicle)
		setElementPosition(vehicle, x, y, VipAirport.FLOOR + height)
		entry.isSettled = true
	end
end

local function updateDisplays()
	local u, v = VipAirport.getPlace(localPlayer)
	local isClose = VipAirport.isInWorld(localPlayer) and getDistanceBetweenPoints2D(u, v, -75, -92) < DISPLAY_DISTANCE
	for index, display in ipairs(VipAirport.DISPLAYS) do
		local isWanted = isClose and not (window and index == 1)
		if isWanted and not shown[index] then
			local vehicle = makeVehicle(unpack(display))
			shown[index] = vehicle and { vehicle = vehicle } or nil
		elseif not isWanted and shown[index] then
			destroyElement(shown[index].vehicle)
			shown[index] = nil
		end
		if shown[index] and not shown[index].isSettled then
			settle(shown[index])
		end
	end
end
setTimer(updateDisplays, 500, 0)

---- The window

function AirportShowroom.isOpen()
	return window ~= nil
end

local function removePreview()
	if window.entry then
		destroyElement(window.entry.vehicle)
		window.entry = nil
	end
end

local function showPreview()
	removePreview()
	local aircraft = VipAirport.AIRCRAFT[window.number]
	local vehicle = makeVehicle(aircraft.model, RING[2], RING[3], RING[4], window.color1, window.color2)
	window.entry = vehicle and { vehicle = vehicle } or nil
end

local function close()
	if not window then
		return
	end
	removePreview()
	window = nil
	showCursor(false)
	setElementFrozen(localPlayer, false)
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
	updateDisplays()
end

function AirportShowroom.open()
	if window or getElementData(localPlayer, "exclusiveGUI") or isElementFrozen(localPlayer) then
		return
	end
	window = { number = 1, color1 = 2, color2 = 12, method = "bank", angle = 150, tick = getTickCount() }
	showCursor(true)
	setElementFrozen(localPlayer, true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
	updateDisplays()
	showPreview()
end

local function choose(number)
	return function()
		if window.number ~= number then
			window.number = number
			playSoundFrontEnd(41)
			showPreview()
		end
	end
end

local function drawColors(name, key, x, y)
	SportUI.text(name, x, y, 200, 26, SportUI.GRAY, 15)
	for index, color in ipairs(VipAirport.COLORS) do
		local left = x + (index - 1) * 34
		local isHovered = SportUI.area(left, y + 28, 30, 30, function()
			window[key] = index
			local first, second = VipAirport.COLORS[window.color1], VipAirport.COLORS[window.color2]
			if window.entry then
				setVehicleColor(window.entry.vehicle, first[1], first[2], first[3], second[1], second[2], second[3], first[1], first[2], first[3], second[1], second[2], second[3])
			end
		end)
		SportUI.box(left, y + 28, 30, 30, color, (isHovered or window[key] == index) and 255 or 205)
		if window[key] == index then
			SportUI.box(left, y + 61, 30, 3, SportUI.GOLD)
		end
	end
end

local function drawWindow(screenWidth)
	local x, y = screenWidth - PANEL_WIDTH - MARGIN, 90
	local isMember = VipAirport.getMembership()
	SportUI.panel(x, y, PANEL_WIDTH, 900, 236, SportUI.GOLD, SportUI.TEAL)
	SportUI.text("Jet Showroom", x + 26, y + 14, 300, 44, SportUI.WHITE, 26)
	SportUI.button("Close", x + PANEL_WIDTH - 126, y + 18, 100, 38, close)
	for index, aircraft in ipairs(VipAirport.AIRCRAFT) do
		local top = y + 76 + (index - 1) * 50
		local isChosen = window.number == index
		local isHovered = SportUI.area(x + 26, top, PANEL_WIDTH - 52, 44, choose(index))
		SportUI.box(x + 26, top, PANEL_WIDTH - 52, 44, isChosen and SportUI.GOLD or SportUI.WHITE, isChosen and 46 or isHovered and 34 or 13)
		SportUI.text(aircraft.name, x + 42, top, 200, 44, isChosen and SportUI.GOLD or SportUI.WHITE, 18)
		SportUI.text(VipAirport.formatMoney(VipAirport.getPriceFor(aircraft, isMember)), x + 200, top, PANEL_WIDTH - 242, 44, SportUI.WHITE, 17, "right")
	end
	local aircraft = VipAirport.AIRCRAFT[window.number]
	local top = y + 490
	SportUI.text(aircraft.text, x + 26, top, PANEL_WIDTH - 52, 52, SportUI.GRAY, 16, "left", "top", true)
	drawColors("First color", "color1", x + 26, top + 62)
	drawColors("Second color", "color2", x + 26, top + 136)
	SportUI.text("Pay with", x + 26, top + 218, 100, 42, SportUI.GRAY, 16)
	for index, method in ipairs({ { "Bank", "bank" }, { "Cash", "cash" } }) do
		SportUI.button(method[1], x + 126 + (index - 1) * 126, top + 218, 116, 42, function() window.method = method[2] end, window.method == method[2] and "chosen" or nil)
	end
	local price = VipAirport.getPriceFor(aircraft, isMember)
	if window.isAsked then
		SportUI.text("Buy the " .. aircraft.name .. " for " .. VipAirport.formatMoney(price) .. "?", x + 26, top + 268, PANEL_WIDTH - 52, 40, SportUI.WHITE, 18)
		SportUI.button("Yes, buy it", x + 26, top + 312, 200, 52, function()
			if not window.isBusy then
				window.isBusy = true
				VipAirport.send("buy", window.number, window.color1, window.color2, window.method, price)
			end
		end, "main")
		SportUI.button("No", x + 240, top + 312, 120, 52, function() window.isAsked = nil end)
	else
		SportUI.text(isMember and "Members pay 5% less." or "Members get 5% off.", x + 26, top + 268, PANEL_WIDTH - 52, 40, SportUI.GOLD, 16)
		SportUI.button("Buy", x + 26, top + 312, PANEL_WIDTH - 52, 52, function() window.isAsked = true end, "main", 19)
	end
	SportUI.text("Hold the left mouse button to look around", 0, 1010, screenWidth - PANEL_WIDTH - MARGIN, 30, SportUI.WHITE, 16, "center", "center", false, 170)
end

local function moveCamera()
	local tick = getTickCount()
	local cursorX = getCursorPosition()
	local width = guiGetScreenSize()
	cursorX = (cursorX or 0) * width
	if window.isDragging and window.cursorX then
		window.angle = window.angle - (cursorX - window.cursorX) * DRAG
	elseif not window.isDragging then
		window.angle = window.angle + (tick - window.tick) / 1000 * SPIN
	end
	window.cursorX, window.tick = cursorX, tick
	local distance = VIEWS[VipAirport.AIRCRAFT[window.number].model] or USUAL_VIEW
	local angle = math.rad(window.angle)
	local u = math.max(HALL[1], math.min(RING[2] + math.cos(angle) * distance, HALL[2]))
	local v = math.max(HALL[3], math.min(RING[3] + math.sin(angle) * distance, HALL[4]))
	local x, y = VipAirport.toWorld(u, v)
	-- looks a bit to the right of the aircraft, so that it isn't behind the window
	local sideU, sideV = -(RING[3] - v), RING[2] - u
	local length = math.max(1, math.sqrt(sideU ^ 2 + sideV ^ 2))
	local toX, toY = VipAirport.toWorld(RING[2] - sideU / length * distance * 0.22, RING[3] - sideV / length * distance * 0.22)
	setCameraMatrix(x, y, VipAirport.FLOOR + EYE, toX, toY, VipAirport.FLOOR + LOOK, 0, 72)
end

addEventHandler("onClientPreRender", root, function()
	if window then
		if isPedDead(localPlayer) or not VipAirport.isInWorld(localPlayer) then
			return close()
		end
		if window.entry and not window.entry.isSettled then
			settle(window.entry)
		end
		moveCamera()
	end
end)

addEventHandler("onClientRender", root, function()
	if window then
		drawWindow(SportUI.start())
	end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if window and button == "left" then
		window.isDragging = state == "down" and not SportUI.press(x, y)
		if window then
			window.cursorX = nil
		end
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if window and isDown and key == "escape" then
		cancelEvent()
		close()
	end
end)

addEvent("airport:bought", true)
addEventHandler("airport:bought", resourceRoot, function(isSold)
	if window then
		window.isBusy, window.isAsked = nil, nil
		if isSold then
			playSoundFrontEnd(46)
			close()
		end
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, close)
