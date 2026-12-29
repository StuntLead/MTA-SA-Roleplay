--[[
	At the desk of the hall: the bowling lanes (bowling/c_bowling_desk.lua), which pool tables are free, and the music.
	At the bar: the menu.
]]

local SIZES = { desk = { 980, 640 }, bar = { 700, 560 } }

local window -- "desk" or "bar"
local tab = "bowling" -- or "pool", at the desk

local function close()
	if window then
		window = nil
		showCursor(false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function open(name)
	if window or getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	window = name
	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
end

-- What happens at the table with this number
local function getTable(number)
	local x, y = unpack(Hall.TABLES[number])
	for _, view in pairs(PoolView.views) do
		if view.place.dimension == Hall.DIMENSION and getDistanceBetweenPoints2D(x, y, view.place.x, view.place.y) < 1 then
			local state = view.state
			if not state or state.phase == "over" then
				return "Free", SportUI.GOOD
			end
			local names = {}
			for _, entry in ipairs(state.players) do
				table.insert(names, entry.name)
			end
			local bet = state.bet > 0 and ", bet $" .. exports.global:formatMoney(state.bet) or ""
			if state.phase == "waiting" then
				return table.concat(names, ", ") .. " waits for players" .. bet, SportUI.GOLD
			end
			return table.concat(names, ", ") .. bet, SportUI.PINK
		end
	end
	return "Not there", SportUI.GRAY
end

local function drawTables(x, y)
	SportUI.text("Take a free table and press E at it. $" .. Hall.POOL_PRICE .. " for each game.", x, y - 4, 908, 26, SportUI.GRAY, 16)
	for number = 1, #Hall.TABLES do
		local text, rgb = getTable(number)
		local top = y + 34 + (number - 1) * 52
		SportUI.box(x, top, 908, 46, SportUI.WHITE, 14)
		SportUI.text("Table " .. number, x + 18, top, 120, 46, SportUI.WHITE, 18)
		SportUI.text(text, x + 144, top, 750, 46, rgb, 17)
	end
end

local function drawDesk(x, y)
	SportUI.panel(x, y, 980, 640)
	SportUI.text(Hall.NAME, x + 36, y + 22, 500, 44, SportUI.WHITE, 30)
	SportUI.text(Hall.PEOPLE.desk.name .. ": \"Bowling or pool?\"", x + 36, y + 64, 400, 26, SportUI.GRAY, 16)
	for index, name in ipairs({ "bowling", "pool" }) do
		SportUI.button(index == 1 and "Bowling" or "Pool tables", x + 588 + (index - 1) * 182, y + 32, 174, 44, function()
			tab = name
			playSoundFrontEnd(41)
		end, tab == name and "chosen" or nil)
	end
	if tab == "bowling" then
		BowlingDesk.draw(x + 36, y + 112)
	else
		drawTables(x + 36, y + 112)
	end
	SportUI.button(Hall.isMuted() and "Music on" or "Music off", x + 36, y + 568, 196, 46, Hall.toggleMusic)
	SportUI.button("Close", x + 748, y + 568, 196, 46, close)
end

local function drawBar(x, y)
	SportUI.panel(x, y, 700, 560)
	SportUI.text("The bar", x + 36, y + 22, 500, 44, SportUI.WHITE, 30)
	SportUI.text(Hall.PEOPLE.bar.name .. ": \"What can I get you?\"", x + 36, y + 64, 628, 26, SportUI.GRAY, 16)
	for index, entry in ipairs(Hall.MENU) do
		local left, top = x + 36 + (index - 1) % 3 * 212, y + 108 + math.floor((index - 1) / 3) * 112
		local isHovered = SportUI.area(left, top, 204, 102, function()
			triggerServerEvent("hall:order", resourceRoot, index)
			playSoundFrontEnd(41)
		end)
		SportUI.box(left, top, 204, 102, SportUI.WHITE, isHovered and 34 or 16)
		SportUI.box(left, top + 99, 204, 3, SportUI.PINK, isHovered and 255 or 90)
		SportUI.text(entry.name, left + 16, top + 14, 180, 34, SportUI.WHITE, 21)
		SportUI.text("$" .. entry.price, left + 16, top + 52, 90, 30, SportUI.GOLD, 19)
		if entry.isAlcohol then
			SportUI.text("from " .. Hall.DRINKING_AGE, left + 100, top + 52, 90, 30, SportUI.GRAY, 14, "right")
		end
	end
	SportUI.button("Close", x + 468, y + 488, 196, 46, close)
end

addEventHandler("onClientRender", root, function()
	if not window then
		return
	elseif not Hall.isInside(localPlayer) or isPedDead(localPlayer) then
		close()
		return
	end
	local width, height = unpack(SIZES[window])
	local x, y = (SportUI.start() - width) / 2, (1080 - height) / 2
	if window == "desk" then
		drawDesk(x, y)
	else
		drawBar(x, y)
	end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if window and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if window and isDown and (key == "backspace" or key == "escape") and not isChatBoxInputActive() and not isConsoleActive() then
		cancelEvent()
		close()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, close)

for name, text in pairs({ desk = "Bowling and pool", bar = "Order something" }) do
	local person = Hall.PEOPLE[name]
	ParkPrompt.add(function()
		if window or PoolPlay.isActive() or BowlingPlay.isActive() or not Hall.isInside(localPlayer) or type(getElementData(resourceRoot, "hall:place")) ~= "table" then
			return nil
		end
		return { person.x, person.y, person.z + 0.4, text = text, radius = person.reach, action = function()
			open(name)
		end }
	end, true)
end
