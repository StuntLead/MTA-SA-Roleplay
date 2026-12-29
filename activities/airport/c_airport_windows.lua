--[[
	The windows of the airport: the reception (membership and hangars) and the radar in the tower.
]]

AirportWindows = {}

local WIDTH, HEIGHT = 940, 640
local RADAR_WIDTH, RADAR_HEIGHT, RADAR_SIZE = 1180, 720, 560
local RANGES = { 1000, 2500, 6000 } -- metres to the edge of the radar
local ROWS, ROW_HEIGHT = 7, 62
local WARN_COLOR = { 255, 115, 105 }
local GOLD = SportUI.GOLD
local ORDERS = { { "Land", "land" }, { "Take off", "start" }, { "Hold", "hold" }, { "Leave", "leave" } }

local window -- { kind = "reception" or "tower", page, method, hangar, x, y, z }
local traffic, canControl, chosen, range = {}, false, nil, 2
local radar

local function close()
	if not window then
		return
	end
	if window.kind == "tower" then
		VipAirport.send("watch", false)
	end
	window = nil
	showCursor(false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

local function open(kind)
	if window or getElementData(localPlayer, "exclusiveGUI") or AirportShowroom.isOpen() then
		return
	end
	window = { kind = kind, page = 1, method = "bank" }
	window.x, window.y, window.z = getElementPosition(localPlayer)
	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
	return true
end

function AirportWindows.openReception(hangar)
	if open("reception") and hangar then
		window.page, window.hangar = 2, hangar
	end
end

function AirportWindows.openTower()
	if open("tower") then
		traffic, chosen = {}, nil
		radar = radar or dxCreateTexture("airport/pictures/radar.png")
		VipAirport.send("watch", true)
	end
end

local function click(action)
	return function()
		playSoundFrontEnd(41)
		action()
	end
end

---- The reception

local function drawMethod(x, y, width)
	SportUI.text("Pay with", x, y, 120, 44, SportUI.GRAY, 17)
	for index, method in ipairs({ { "Bank", "bank" }, { "Cash", "cash" } }) do
		SportUI.button(method[1], x + 110 + (index - 1) * 150, y, 140, 44, click(function() window.method = method[2] end), window.method == method[2] and "chosen" or nil)
	end
end

local pages = {}

pages[1] = function(x, y, width)
	local ends = VipAirport.getMembership()
	SportUI.box(x, y, width, 74, ends and GOLD or SportUI.WHITE, ends and 34 or 13)
	SportUI.text(ends and "You are a member" or "You are not a member yet", x + 20, y + 8, width - 40, 32, ends and GOLD or SportUI.WHITE, 21)
	SportUI.text(ends and "Paid for " .. VipAirport.formatRest(ends, VipAirport.now()) .. " more" or VipAirport.formatMoney(VipAirport.MEMBER_PRICE) .. " for one week", x + 20, y + 40, width - 40, 26,
		SportUI.GRAY, 16)
	for index, text in ipairs({
		"Go through the security with your guests, and with your weapons", "Free drinks and food in the lounge", "Rent a private hangar",
		"5% off every aircraft in the showroom", "Red carpet, stairs and lights when you land", "Free valet parking",
	}) do
		SportUI.box(x + 4, y + 108 + (index - 1) * 36, 8, 8, GOLD)
		SportUI.text(text, x + 26, y + 96 + (index - 1) * 36, width - 26, 32, SportUI.WHITE, 17)
	end
	drawMethod(x, y + 330, width)
	SportUI.button((ends and "One more week for " or "Become a member for ") .. VipAirport.formatMoney(VipAirport.MEMBER_PRICE), x, y + 392, 430, 54, click(function()
		VipAirport.send("join", window.method)
	end), "main", 19)
	if ends then
		SportUI.button("I lost my card", x + 446, y + 392, 200, 54, click(function() VipAirport.send("card") end))
	end
end

pages[2] = function(x, y, width)
	local isMember = VipAirport.getMembership()
	local hangars = VipAirport.getHangars()
	SportUI.text("Six hangars for one aircraft each. The door only opens for you.", x, y - 8, width, 30, SportUI.GRAY, 16)
	local size = (width - 32) / 3
	for number in ipairs(VipAirport.HANGARS) do
		local left, top = x + (number - 1) % 3 * (size + 16), y + 34 + math.floor((number - 1) / 3) * 132
		local rent, isOwn = hangars[number], VipAirport.isOwnHangar(number)
		local isChosen = window.hangar == number
		local isHovered = SportUI.area(left, top, size, 118, click(function() window.hangar = number end))
		SportUI.box(left, top, size, 118, isOwn and GOLD or SportUI.WHITE, isOwn and 40 or (isHovered or isChosen) and 34 or 14)
		if isChosen then
			SportUI.box(left, top + 115, size, 3, SportUI.BLUE)
		end
		SportUI.text("Hangar " .. number, left + 18, top + 12, size - 36, 34, SportUI.WHITE, 21)
		local text = isOwn and "Yours for " .. VipAirport.formatRest(rent.ends, VipAirport.now()) .. " more" or rent and "Rented" or "Free"
		SportUI.text(text, left + 18, top + 48, size - 36, 28, isOwn and GOLD or rent and SportUI.GRAY or SportUI.GOOD, 17)
	end
	drawMethod(x, y + 330, width)
	local number = window.hangar
	local rent = number and hangars[number]
	if not isMember then
		SportUI.text("Only members can rent a hangar.", x, y + 392, width, 54, WARN_COLOR, 18)
	elseif not number then
		SportUI.text("Click on a hangar.", x, y + 392, width, 54, SportUI.GRAY, 18)
	elseif rent and not VipAirport.isOwnHangar(number) then
		SportUI.text("Hangar " .. number .. " is taken.", x, y + 392, width, 54, WARN_COLOR, 18)
	else
		SportUI.button((rent and "One more week of hangar " or "Rent hangar ") .. number .. " for " .. VipAirport.formatMoney(VipAirport.HANGAR_PRICE), x, y + 392, 470, 54, click(function()
			VipAirport.send("rent", number, window.method)
		end), "main", 19)
	end
end

pages[3] = function(x, y, width)
	for index, line in ipairs({
		{ "Showroom", "In the west part of the building, the door is at the road." }, { "Lounge", "Through the security. Drinks and food are free for members." },
		{ "VIP stands", "The two stands right behind the terminal. Park there after you land." }, { "Fuel and repairs", "East of the tower. Stay in the aircraft, turn the engine off and press E." },
		{ "Helipads", "Three pads in the south-east, behind the fuel stand." }, { "Tower", "The lift is at the back of the tower. Everybody can go up." },
		{ "Pilot license", "Flying without one is reported to the LSPD. The airport faction gives the licenses." },
	}) do
		SportUI.text(line[1], x, y + (index - 1) * 58, 190, 30, GOLD, 18)
		SportUI.text(line[2], x + 196, y + (index - 1) * 58, width - 196, 50, SportUI.WHITE, 17, "left", "top", true)
	end
end

local PAGE_LIST = { "Membership", "Hangars", "Good to know" }

local windows = {}

function windows.reception(screenWidth)
	local x, y = (screenWidth - WIDTH) / 2, (1080 - HEIGHT) / 2
	SportUI.panel(x, y, WIDTH, HEIGHT, 244, GOLD, SportUI.TEAL)
	SportUI.text(VipAirport.NAME, x + 34, y + 18, 600, 44, SportUI.WHITE, 26)
	SportUI.button("Close", x + WIDTH - 154, y + 22, 120, 40, close)
	for index, name in ipairs(PAGE_LIST) do
		SportUI.button(name, x + 34 + (index - 1) * 196, y + 78, 186, 46, click(function() window.page = index end), window.page == index and "chosen" or nil)
	end
	pages[window.page](x + 34, y + 156, WIDTH - 68)
end

---- The tower

local function drawRadar(x, y, screenScale)
	local half = RADAR_SIZE / 2
	local middleX, middleY = x + half, y + half
	SportUI.box(x, y, RADAR_SIZE, RADAR_SIZE, { 4, 16, 18 }, 255)
	if radar then
		dxDrawImage(x * screenScale, y * screenScale, RADAR_SIZE * screenScale, RADAR_SIZE * screenScale, radar, 0, 0, 0, tocolor(255, 255, 255, 110))
	end
	local distance = RANGES[range]
	local scale = half / distance
	local green = { 60, 220, 150 }
	-- the runway lies level on this radar, north is a bit to the right
	SportUI.box(middleX - 282 * scale, middleY - 1.5, 560 * scale, 3, SportUI.WHITE, 220)
	SportUI.text(("%.1f km"):format(distance / 1000), x + 14, y + 8, 120, 26, green, 15)
	for _, aircraft in ipairs(traffic) do
		local left, top = middleX + aircraft.u * scale, middleY - aircraft.v * scale
		if math.abs(aircraft.u) < distance and math.abs(aircraft.v) < distance then
			local color = not aircraft.hasLicense and WARN_COLOR or aircraft.vehicle == chosen and SportUI.GOLD or green
			local angle = math.rad(aircraft.rotation + 90)
			dxDrawLine(left * screenScale, top * screenScale, (left + math.cos(angle) * 20) * screenScale, (top - math.sin(angle) * 20) * screenScale, SportUI.color(color, 200), 2)
			SportUI.box(left - 4, top - 4, 8, 8, color)
			SportUI.text(aircraft.sign, left + 10, top - 20, 160, 20, color, 14)
			SportUI.text(aircraft.height .. " m", left + 10, top - 3, 160, 18, color, 13)
		end
	end
end

function windows.tower(screenWidth, screenScale)
	local x, y = (screenWidth - RADAR_WIDTH) / 2, (1080 - RADAR_HEIGHT) / 2
	SportUI.panel(x, y, RADAR_WIDTH, RADAR_HEIGHT, 246, SportUI.TEAL, SportUI.BLUE)
	SportUI.text("Tower", x + 30, y + 14, 300, 44, SportUI.WHITE, 26)
	local direction, speed = VipAirport.getWind(VipAirport.now())
	SportUI.text(("Wind %03d, %d knots. Landing on runway %s"):format(direction == 0 and 360 or direction, speed, VipAirport.getLandingEnd(VipAirport.now())), x + 160, y + 14, 620, 44,
		SportUI.GRAY, 17)
	SportUI.button("Close", x + RADAR_WIDTH - 150, y + 18, 120, 40, close)
	drawRadar(x + 30, y + 76, screenScale)
	for index, distance in ipairs(RANGES) do
		SportUI.button(("%.1f km"):format(distance / 1000), x + 30 + (index - 1) * 124, y + 650, 114, 42, click(function() range = index end), range == index and "chosen" or nil, 16)
	end
	local isClosed = VipAirport.isRunwayClosed()
	SportUI.text(isClosed and "Runway closed" or "Runway open", x + 414, y + 650, 180, 42, isClosed and WARN_COLOR or SportUI.GOOD, 17, "right")
	local left, width = x + 620, RADAR_WIDTH - 650
	SportUI.text(#traffic == 0 and "No aircraft in the air or on the ground." or "Aircraft with a pilot", left, y + 72, width, 34, SportUI.GRAY, 17)
	for row = 1, math.min(#traffic, ROWS) do
		local aircraft = traffic[row]
		local top = y + 112 + (row - 1) * ROW_HEIGHT
		local isHovered = SportUI.area(left, top, width, ROW_HEIGHT - 8, click(function() chosen = aircraft.vehicle end))
		local isChosen = chosen == aircraft.vehicle
		SportUI.box(left, top, width, ROW_HEIGHT - 8, isChosen and GOLD or SportUI.WHITE, isChosen and 40 or isHovered and 34 or 14)
		SportUI.text(aircraft.sign, left + 14, top + 4, 200, 26, isChosen and GOLD or SportUI.WHITE, 18)
		SportUI.text(aircraft.name .. (aircraft.hasLicense and "" or ", no license"), left + 14, top + 28, 280, 22, aircraft.hasLicense and SportUI.GRAY or WARN_COLOR, 14)
		local distance = math.sqrt(aircraft.u ^ 2 + aircraft.v ^ 2)
		SportUI.text(("%.1f km"):format(distance / 1000), left + width - 170, top + 4, 156, 26, SportUI.WHITE, 17, "right")
		SportUI.text(("%d m high, %d km/h"):format(aircraft.height, aircraft.speed), left + width - 230, top + 28, 216, 22, SportUI.GRAY, 14, "right")
	end
	if not canControl then
		return SportUI.text("Only pilots with a license and the airport faction can talk to the aircraft.", left, y + 600, width, 60, SportUI.GRAY, 16, "left", "center", true)
	end
	local size = (width - 30) / 4
	for index, order in ipairs(ORDERS) do
		SportUI.button(order[1], left + (index - 1) * (size + 10), y + 590, size, 46, click(function()
			if isElement(chosen) then
				VipAirport.send("order", order[2], chosen)
			end
		end), nil, 16)
	end
	SportUI.button(isClosed and "Open the runway" or "Close the runway", left, y + 646, width, 46, click(function() VipAirport.send("runway") end), "main")
end

---- Events

addEvent("airport:traffic", true)
addEventHandler("airport:traffic", resourceRoot, function(list, isAllowed)
	traffic, canControl = list, isAllowed == true
	table.sort(traffic, function(a, b) return a.u ^ 2 + a.v ^ 2 < b.u ^ 2 + b.v ^ 2 end)
end)

addEvent("airport:done", true)
addEventHandler("airport:done", resourceRoot, function()
	playSoundFrontEnd(46)
end)

addEventHandler("onClientRender", root, function()
	if not window then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	if isPedDead(localPlayer) or getDistanceBetweenPoints3D(x, y, z, window.x, window.y, window.z) > 4 then
		return close()
	end
	local width = SportUI.start()
	local _, height = guiGetScreenSize()
	windows[window.kind](width, height / 1080)
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if window and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if window and isDown and key == "escape" then
		cancelEvent()
		close()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, close)
