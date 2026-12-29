--[[
	The live screens: the running line of prices (also on the front of the building), the wall of prices, and the news studio.

	Each one is a picture that is drawn again when something has changed, and shown by a shader in place of a texture. They
	exist only while the player is there.
]]

local FONT = ":vehicle_manager/vehicle-library/segoe.ttf"
local CHECK = 1000
local NEWS_TURN, BREAKING_TIME, BELL_TIME = 9000, 45000, 14000
local ROW_LENGTH, ROW_HEIGHT = 2048, 64 -- of the running line, it has four rows
local WHITE, SOFT, GOLD, DARK, UP, DOWN = { 238, 241, 246 }, { 146, 158, 178 }, { 232, 192, 104 }, { 10, 14, 21 }, { 62, 207, 142 }, { 240, 102, 96 }

local SCREENS = {
	ticker = { texture = "sx_ticker", shader = "ticker", width = ROW_LENGTH, height = 4 * ROW_HEIGHT, isOutside = true },
	wall = { texture = "sx_wall", shader = "screen", width = 2048, height = 1024 },
	news = { texture = "sx_news", shader = "screen", width = 1024, height = 576 },
}

local fonts = {}
local breaking, bell -- { item, tick } and { name, tick }
local turn, lastTurn = 1, 0

local function getFont(size)
	fonts[size] = fonts[size] or dxCreateFont(FONT, size, true, "antialiased") or nil
	return fonts[size] or "default-bold"
end

local function color(value, alpha)
	return tocolor(value[1], value[2], value[3], alpha or 255)
end

local function write(text, x, y, width, height, ink, size, align, isWrapped)
	dxDrawText(text, x, y, x + width, y + height, color(ink), 1, getFont(size), align or "left", isWrapped and "top" or "center", isWrapped == true, isWrapped == true)
end

local function measure(text, size)
	return dxGetTextWidth(text, 1, getFont(size))
end

-- A triangle that points up or down
local function drawArrow(x, y, size, isUp, ink)
	for line = 0, size - 1, 2 do
		local width = size * (line + 1) / size
		dxDrawRectangle(x + (size - width) / 2, isUp and y + line * 0.85 or y + (size - line - 2) * 0.85, width, 2, color(ink))
	end
end

local function getInk(change)
	return change >= 0 and UP or DOWN
end

---- The running line

local function drawTicker()
	local market = Exchange.market
	dxDrawRectangle(0, 0, ROW_LENGTH, 4 * ROW_HEIGHT, color({ 6, 8, 12 }))
	local slot = 4 * ROW_LENGTH / #Exchange.BRANDS
	for index, brand in ipairs(Exchange.BRANDS) do
		local change = market.changes[index]
		local ink = getInk(change)
		local price, percent = Exchange.formatPrice(market.prices[index]), ("%.1f%%"):format(math.abs(change))
		local widths = { measure(brand.id, 25), measure(price, 25), 22, measure(percent, 25) }
		local x = (index - 1) * slot + (slot - widths[1] - widths[2] - widths[3] - widths[4] - 34) / 2
		for row = math.floor(x / ROW_LENGTH), math.min(3, math.floor((x + slot) / ROW_LENGTH)) do -- what crosses the end of a row is drawn twice
			local left, top = x - row * ROW_LENGTH, row * ROW_HEIGHT
			write(brand.id, left, top, slot, ROW_HEIGHT, GOLD, 25)
			left = left + widths[1] + 12
			write(price, left, top, slot, ROW_HEIGHT, WHITE, 25)
			left = left + widths[2] + 14
			drawArrow(left, top + 23, 20, change >= 0, ink)
			write(percent, left + widths[3] + 6, top, slot, ROW_HEIGHT, ink, 25)
		end
	end
end

---- The wall of prices

local function drawLine(values, last, x, y, width, height, ink)
	local low, high = last, last
	for _, value in ipairs(values) do
		low, high = math.min(low, value), math.max(high, value)
	end
	local range, step = math.max(high - low, high * 0.002), width / math.max(1, #values)
	local function getY(value)
		return y + height - (value - low) / range * height
	end
	for number = 1, #values do
		local from, to = getY(values[number]), getY(values[number + 1] or last)
		local left, right = math.floor(x + (number - 1) * step), math.floor(x + number * step)
		dxDrawRectangle(left, (from + to) / 2, right - left, y + height + 10 - (from + to) / 2, color(ink, 26))
		dxDrawLine(x + (number - 1) * step, from, x + number * step, to, color(ink), 3)
	end
end

local function drawWall()
	local market = Exchange.market
	local width, height, top = SCREENS.wall.width, SCREENS.wall.height, 74
	dxDrawRectangle(0, 0, width, height, color(DARK))
	dxDrawRectangle(0, 0, width, top - 6, color({ 18, 25, 37 }))
	dxDrawRectangle(0, top - 8, width, 3, color(GOLD))
	write("LOS SANTOS STOCK EXCHANGE", 28, 0, 1000, top - 8, GOLD, 25)
	local index = ("LSX  %.1f"):format(market.average)
	write(index, 0, 0, width - 230, top - 8, WHITE, 25, "right")
	drawArrow(width - 200, 24, 20, market.averageChange >= 0, getInk(market.averageChange))
	write(("%.1f%%"):format(math.abs(market.averageChange)), width - 170, 0, 160, top - 8, getInk(market.averageChange), 25)

	local cellWidth, cellHeight = width / 5, (height - top) / 4
	for number, brand in ipairs(Exchange.BRANDS) do
		local x, y = (number - 1) % 5 * cellWidth + 6, top + math.floor((number - 1) / 5) * cellHeight + 4
		local right, change = cellWidth - 12, market.changes[number]
		local ink = getInk(change)
		dxDrawRectangle(x, y, right, cellHeight - 8, color({ 18, 24, 35 }))
		dxDrawRectangle(x, y, 7, cellHeight - 8, color(brand.color))
		write(brand.id, x + 22, y + 6, 180, 46, WHITE, 25)
		write(brand.name, x + 22, y + 48, right - 180, 30, SOFT, 13)
		write(Exchange.formatPrice(market.prices[number]), x, y + 6, right - 14, 46, WHITE, 25, "right")
		local percent = ("%.1f%%"):format(math.abs(change))
		write(percent, x, y + 48, right - 14, 32, ink, 17, "right")
		drawArrow(x + right - 14 - measure(percent, 17) - 24, y + 57, 16, change >= 0, ink)
		drawLine(Exchange.lines[number] or {}, market.prices[number], x + 18, y + 96, right - 36, cellHeight - 122, ink)
	end
end

---- The news studio

local function drawBand(title, text)
	dxDrawRectangle(0, 470, 1024, 106, color({ 196, 40, 38 }))
	dxDrawRectangle(0, 470, 1024, 5, color(WHITE))
	write(title, 36, 474, 900, 60, WHITE, 32)
	write(text, 36, 530, 950, 36, { 255, 224, 220 }, 16)
end

local function drawHeader()
	dxDrawRectangle(0, 0, 1024, 60, color({ 8, 11, 18 }))
	dxDrawRectangle(24, 14, 78, 32, color({ 214, 44, 42 }))
	write("LIVE", 24, 14, 78, 32, WHITE, 16, "center")
	write("LSX NEWS", 118, 0, 400, 60, WHITE, 20)
	local hour, minute = getTime()
	write(("%02d:%02d"):format(hour, minute), 700, 0, 296, 60, GOLD, 20, "right")
end

local function drawHeadline(item, isBreaking)
	local name, ink = Exchange.getSubject(item.subject)
	for step = 0, 15 do -- the colour of the company fades to the right
		dxDrawRectangle(step * 64, 60, 64, 410, color({ 14 + ink[1] * 0.4 * (1 - step / 15), 19 + ink[2] * 0.4 * (1 - step / 15), 29 + ink[3] * 0.4 * (1 - step / 15) }))
	end
	write(name, 40, 84, 620, 60, GOLD, 30)
	local percent = ("%.1f%%"):format(math.abs(item.change))
	write(percent, 600, 78, 384, 72, getInk(item.change), 42, "right")
	drawArrow(984 - measure(percent, 42) - 64, 96, 42, item.change >= 0, getInk(item.change))
	write(item.text, 40, 176, 940, 280, WHITE, 36, "left", true)
	local minutes = math.max(0, math.floor((getRealTime().timestamp - item.time) / 60))
	local age = isBreaking and "Just now" or minutes < 60 and minutes .. " minutes ago" or minutes < 2880 and math.floor(minutes / 60) .. " hours ago" or math.floor(minutes / 1440) .. " days ago"
	drawBand(isBreaking and "BREAKING NEWS" or "LATEST NEWS", age .. "  -  Weazel News studio at the Los Santos Stock Exchange")
end

-- The three best and the three worst companies of the day
local function drawWinners()
	local list = {}
	for index in ipairs(Exchange.BRANDS) do
		list[index] = index
	end
	table.sort(list, function(a, b) return Exchange.market.changes[a] > Exchange.market.changes[b] end)
	for side = 0, 1 do
		local x = 36 + side * 490
		write(side == 0 and "UP TODAY" or "DOWN TODAY", x, 76, 460, 50, side == 0 and UP or DOWN, 24)
		for row = 1, 3 do
			local index = side == 0 and list[row] or list[#list + 1 - row]
			local brand, change, y = Exchange.BRANDS[index], Exchange.market.changes[index], 134 + (row - 1) * 108
			dxDrawRectangle(x, y, 462, 96, color({ 22, 29, 42 }))
			dxDrawRectangle(x, y, 7, 96, color(brand.color))
			write(brand.name, x + 24, y + 8, 300, 44, WHITE, 19)
			write(Exchange.formatPrice(Exchange.market.prices[index]), x + 24, y + 50, 240, 36, SOFT, 16)
			local percent = ("%.1f%%"):format(math.abs(change))
			write(percent, x, y, 442, 96, getInk(change), 26, "right")
			drawArrow(x + 442 - measure(percent, 26) - 34, y + 38, 24, change >= 0, getInk(change))
		end
	end
	drawBand("THE MARKET TODAY", ("LSX %.1f points, %s since yesterday"):format(Exchange.market.average, Exchange.formatChange(Exchange.market.averageChange)))
end

local function drawNews()
	dxDrawRectangle(0, 0, 1024, 576, color({ 14, 19, 29 }))
	if bell then
		dxDrawRectangle(0, 60, 1024, 410, color({ 58, 44, 16 }))
		write("THE BELL HAS RUNG", 0, 130, 1024, 90, GOLD, 48, "center")
		write(bell.name, 0, 240, 1024, 70, WHITE, 36, "center")
		write("opens the trading day of Los Santos", 0, 310, 1024, 50, SOFT, 20, "center")
		drawBand("OPENING BELL", "Weazel News studio at the Los Santos Stock Exchange")
	elseif breaking then
		drawHeadline(breaking.item, true)
	elseif turn > 1 and Exchange.news[turn - 1] then
		drawHeadline(Exchange.news[turn - 1])
	else
		drawWinners()
	end
	drawHeader()
end

SCREENS.ticker.draw, SCREENS.wall.draw, SCREENS.news.draw = drawTicker, drawWall, drawNews

---- When they are there

local function destroy(screen)
	for _, part in ipairs({ "effect", "picture" }) do
		if isElement(screen[part]) then
			destroyElement(screen[part])
		end
		screen[part] = nil
	end
end

local function create(screen)
	screen.picture = dxCreateRenderTarget(screen.width, screen.height) or nil
	screen.effect = screen.picture and dxCreateShader("exchange/shaders/" .. screen.shader .. ".fx", 5, 0, false, "world,object") or nil
	if not screen.effect then -- an old graphics card: the pictures of the model stay
		destroy(screen)
		screen.isBroken = true
		return
	end
	dxSetShaderValue(screen.effect, "picture", screen.picture)
	screen.isDirty, screen.isShown = true, false
end

local function refresh(name)
	for key, screen in pairs(SCREENS) do
		screen.isDirty = screen.isDirty or not name or name == key
	end
end

setTimer(function()
	local place = Exchange.market and Exchange.getPlace()
	for _, screen in pairs(SCREENS) do
		local isWanted = place == "inside" or place == "street" and screen.isOutside
		if isWanted and not screen.picture and not screen.isBroken then
			create(screen)
		elseif not isWanted and screen.picture then
			destroy(screen)
		end
	end
	local now = getTickCount()
	if bell and now - bell.tick > BELL_TIME or breaking and now - breaking.tick > BREAKING_TIME then
		bell = bell and now - bell.tick <= BELL_TIME and bell or nil
		breaking = breaking and now - breaking.tick <= BREAKING_TIME and breaking or nil
		lastTurn = 0
	end
	if now - lastTurn > NEWS_TURN then
		turn, lastTurn = turn % 6 + 1, now
		refresh("news")
	end
end, CHECK, 0)

addEventHandler("onClientRender", root, function()
	for _, screen in pairs(SCREENS) do
		if screen.isDirty and screen.picture and Exchange.market then
			screen.isDirty = false
			dxSetRenderTarget(screen.picture, true)
			screen.draw()
			dxSetRenderTarget()
			if not screen.isShown then
				screen.isShown = engineApplyShaderToWorldTexture(screen.effect, screen.texture)
			end
		end
	end
end)

addEventHandler("onClientRestore", root, function()
	refresh()
end)

Exchange.onChange(function(what, item)
	if what == "news" then
		breaking = { item = item, tick = getTickCount() }
		refresh("news")
		if Exchange.getPlace() == "inside" then
			setSoundVolume(playSound("exchange/sounds/news.wav"), 0.5)
		end
	else
		refresh("ticker")
		refresh("wall")
	end
end)

function Exchange.showBell(name)
	bell = { name = name, tick = getTickCount() }
	refresh("news")
end
