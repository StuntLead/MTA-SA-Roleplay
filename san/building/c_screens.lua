--[[
	The live screens: the TV news, the walls of monitors, the weather, the stock prices and the city map.

	Each kind is one picture that is drawn again and again while a group (see c_paint.lua) shows it, on one screen or on many.
]]

SanScreens = {}

local FONT = ":vehicle_manager/vehicle-library/segoe.ttf"
local MAP, MAP_SIZE = ":gps/map.jpg", 6000 -- meters from side to side
local HEADLINE_TIME, REPORT_EVERY = 9000, 2000
local TILE_WIDTH, TILE_HEIGHT, TILES = 256, 128, 4 -- of the wall of monitors, four times four
local WIDE = 2.6 -- a screen that is so much wider than high shows the wide news
local WHITE, SOFT, RED, DARK, PANEL, GOLD, UP, DOWN =
	{ 240, 243, 248 }, { 150, 163, 184 }, { 206, 36, 46 }, { 11, 15, 24 }, { 22, 29, 44 }, { 232, 192, 104 }, { 62, 207, 142 }, { 240, 102, 96 }

local HEADLINES = { -- title, text. The news of the stock exchange and the weather come between them
	{ "SAN moves into its new tower", "Nine floors, two helipads and one lift. The staff asks for a second coffee machine." },
	{ "Traffic jam at Pershing Square", "Drivers blame the road, the road blames the drivers." },
	{ "Pigeon stops golf match", "It sat on hole seven for two hours. The referee gave it a yellow card." },
	{ "Record heat at Santa Maria Beach", "Ice cream sellers call it the best day of their lives." },
	{ "Man finds his car after three days", "It stood in the same parking lot, one floor lower." },
	{ "City cleans up after the weekend", "Forty bags of rubbish and one sofa came out of Glen Park." },
	{ "Tonight on SAN: Talk of the Town", "Our guests speak about dogs, taxes and dogs that pay taxes." },
}
local WEATHER = { -- [number of the weather] = what it is. The others are sunny
	[4] = "Cloudy", [7] = "Cloudy", [8] = "Stormy", [9] = "Foggy", [12] = "Cloudy", [15] = "Cloudy", [16] = "Rainy", [19] = "Sandstorm", [20] = "Foggy",
}
local PLACES = { { "Downtown", 0 }, { "Vinewood", -1 }, { "Santa Maria", -2 }, { "Los Santos Airport", 1 } }
local DEGREES = { Sunny = 29, Cloudy = 23, Rainy = 18, Stormy = 17, Foggy = 16, Sandstorm = 34 }

local fonts = {}
local screens = {} -- [kind] = { width, height, every, draw, and while it is shown: target, group, lastDraw }
local report
local lastReport = 0

local function getFont(size)
	fonts[size] = fonts[size] or dxCreateFont(FONT, size, true, "antialiased") or nil
	return fonts[size] or "default-bold"
end

local function color(ink, alpha)
	return tocolor(ink[1], ink[2], ink[3], alpha or 255)
end

local function box(x, y, width, height, ink, alpha)
	dxDrawRectangle(x, y, width, height, color(ink, alpha))
end

local function write(text, x, y, width, height, ink, size, align, isWrapped)
	dxDrawText(text, x, y, x + width, y + height, color(ink), 1, getFont(size), align or "left", isWrapped and "top" or "center", true, isWrapped == true)
end

local function drawPicture(name, x, y, width, height, alpha)
	local texture = SanPaint.getTexture(name)
	if texture then
		dxDrawImage(x, y, width, height, texture, 0, 0, 0, tocolor(255, 255, 255, alpha or 255))
	end
end

local function getClock()
	return ("%02d:%02d"):format(getTime())
end

local function getSky()
	return WEATHER[(getWeather())] or "Sunny"
end

local function getDegrees()
	local hour = getTime()
	return DEGREES[getSky()] - math.floor(math.abs(hour - 14) * 0.6)
end

local function formatChange(change)
	return ("%s%.1f%%"):format(change >= 0 and "+" or "-", math.abs(change))
end

---- The news

local function getHeadline(time)
	local list = { { ("%s in Los Santos"):format(getSky()), ("%d degrees at the moment. More in the weather studio on the second floor."):format(getDegrees()) } }
	for _, text in ipairs(report and report.news or {}) do
		table.insert(list, { "Stock market", text })
	end
	for _, item in ipairs(HEADLINES) do
		table.insert(list, item)
	end
	return list[math.floor(time / HEADLINE_TIME) % #list + 1], time % HEADLINE_TIME / HEADLINE_TIME
end

local function getTicker()
	local parts = { "SAN NEWS" }
	for _, company in ipairs(report and report.companies or {}) do
		table.insert(parts, ("%s %s %s"):format(company.id, company.price, formatChange(company.change)))
	end
	if #parts == 1 then
		for _, item in ipairs(HEADLINES) do
			table.insert(parts, item[1])
		end
	end
	return table.concat(parts, "      ")
end

local function drawNews(width, height, time)
	local item, progress = getHeadline(time)
	drawPicture("city", -30 * progress, 0, width + 30, height)
	box(0, 0, width, height, { 14, 24, 58 }, 120)
	local slide = math.max(0, 1 - progress * 12) ^ 2 * width -- a new headline comes in from the left

	box(28, 24, 150, 58, RED)
	write("SAN", 28, 24, 150, 58, WHITE, 32, "center")
	box(178, 24, 104, 58, WHITE)
	write("NEWS", 178, 24, 104, 58, { 20, 26, 44 }, 20, "center")
	if time % 1600 < 1000 then
		box(width - 262, 45, 16, 16, RED)
	end
	write("LIVE", width - 236, 24, 90, 58, WHITE, 20)
	write(getClock(), width - 170, 24, 142, 58, WHITE, 26, "right")

	local top = height - 260
	box(-slide, top, width - 60, 118, { 246, 247, 250 })
	box(-slide, top, 14, 118, RED)
	write(item[1], 40 - slide, top, width - 130, 118, { 16, 22, 40 }, 40)
	box(-slide, top + 118, width - 130, 72, RED)
	write(item[2], 40 - slide, top + 118, width - 200, 72, WHITE, 19)

	box(0, height - 56, width, 56, { 9, 13, 28 })
	local text = getTicker()
	local length = dxGetTextWidth(text, 1, getFont(20)) + 90
	local x = 20 - time / 12 % length
	while x < width do
		dxDrawText(text, x, height - 56, x + length, height, color(GOLD), 1, getFont(20), "left", "center")
		x = x + length
	end
end

---- The wall of monitors: sixteen small pictures

local BARS = { { 235, 235, 235 }, { 235, 235, 20 }, { 20, 235, 235 }, { 20, 235, 20 }, { 235, 20, 235 }, { 235, 20, 20 }, { 20, 20, 235 } }

local TILE_KINDS = {
	function(x, y, time, number) -- a camera over the city
		drawPicture("city", x - 20 - math.sin(time / 6000 + number) * 20, y - 10, TILE_WIDTH + 40, TILE_HEIGHT + 20)
	end,
	function(x, y) -- the colours that a studio uses to set its screens
		for index, ink in ipairs(BARS) do
			box(x + (index - 1) * TILE_WIDTH / 7, y, TILE_WIDTH / 7 + 1, TILE_HEIGHT, ink)
		end
	end,
	function(x, y, time, number) -- the sound
		for bar = 0, 15 do
			local level = math.abs(math.sin(time / 310 + bar * 1.7 + number) * math.cos(time / 730 + bar))
			box(x + 14 + bar * 14.4, y + 104 - level * 78, 10, level * 78 + 2, level > 0.8 and DOWN or UP)
		end
	end,
	function(x, y, time, number) -- the logo
		drawPicture(number % 2 == 0 and "logo" or "press", x, y, TILE_WIDTH, TILE_HEIGHT)
	end,
}

local function drawMonitors(_, _, time)
	for number = 0, TILES * TILES - 1 do
		local x, y = number % TILES * TILE_WIDTH, math.floor(number / TILES) * TILE_HEIGHT
		box(x, y, TILE_WIDTH, TILE_HEIGHT, DARK)
		TILE_KINDS[(number + math.floor(number / TILES)) % #TILE_KINDS + 1](x, y, time, number)
	end
	for number = 0, TILES * TILES - 1 do -- after the pictures, because the moving ones are bigger than their place
		local x, y = number % TILES * TILE_WIDTH, math.floor(number / TILES) * TILE_HEIGHT
		box(x, y + 104, 92, 24, { 0, 0, 0 }, 190)
		write(number == math.floor(time / 4000) % 16 and "ON AIR" or "CAM " .. number + 1, x + 10, y + 104, 82, 24, number == math.floor(time / 4000) % 16 and DOWN or WHITE, 11)
		box(x, y, TILE_WIDTH, 4, { 0, 0, 0 })
		box(x, y + TILE_HEIGHT - 4, TILE_WIDTH, 4, { 0, 0, 0 })
		box(x, y, 4, TILE_HEIGHT, { 0, 0, 0 })
		box(x + TILE_WIDTH - 4, y, 4, TILE_HEIGHT, { 0, 0, 0 })
	end
end

---- Weather, stock prices and map

local function drawWeather(width, height)
	local sky, degrees = getSky(), getDegrees()
	box(0, 0, width, height, sky == "Sunny" and { 36, 108, 190 } or { 62, 82, 112 })
	box(0, 0, width, 84, { 14, 24, 58 })
	write("SAN WEATHER", 36, 0, 500, 84, WHITE, 28)
	write(getClock(), 0, 0, width - 36, 84, GOLD, 28, "right")
	write(degrees .. "°", 44, 110, 400, 190, WHITE, 100)
	write(sky, 50, 300, 420, 70, WHITE, 34)
	for index, place in ipairs(PLACES) do
		local y = 108 + (index - 1) * 110
		box(width / 2 - 20, y, width / 2 - 16, 98, { 14, 24, 58 }, 150)
		write(place[1], width / 2 + 10, y, 330, 98, WHITE, 24)
		write(degrees + place[2] .. "°", width / 2, y, width / 2 - 60, 98, GOLD, 32, "right")
	end
end

local function drawStocks(width, height)
	box(0, 0, width, height, DARK)
	box(0, 0, width, 78, PANEL)
	write("STOCK EXCHANGE", 32, 0, 600, 78, GOLD, 25)
	if not report then
		write("The market is closed.", 0, 78, width, height - 78, SOFT, 26, "center")
		return
	end
	write(("%.1f  %s"):format(report.average, formatChange(report.change)), 0, 0, width - 32, 78, report.change >= 0 and UP or DOWN, 25, "right")
	local rows = math.ceil(#report.companies / 2)
	local rowHeight = (height - 88) / rows
	for index, company in ipairs(report.companies) do
		local x, y = index <= rows and 16 or width / 2 + 8, 84 + (index - 1) % rows * rowHeight
		box(x, y, width / 2 - 24, rowHeight - 5, PANEL)
		box(x, y, 6, rowHeight - 5, company.color)
		write(company.id, x + 20, y, 120, rowHeight - 5, WHITE, 17)
		write(company.price, x, y, width / 2 - 170, rowHeight - 5, WHITE, 17, "right")
		write(formatChange(company.change), x, y, width / 2 - 40, rowHeight - 5, company.change >= 0 and UP or DOWN, 17, "right")
	end
end

local MAP_WEST, MAP_NORTH, MAP_WIDTH = -60, -1180, 3040

local function drawMap(width, height, time)
	box(0, 0, width, height, DARK)
	local resource = getResourceFromName("gps")
	if resource and getResourceState(resource) == "running" and fileExists(MAP) then
		local pixels = 1152 / MAP_SIZE
		dxDrawImageSection(0, 0, width, height, (MAP_WEST + 3000) * pixels, (3000 - MAP_NORTH) * pixels, MAP_WIDTH * pixels, MAP_WIDTH * pixels * height / width, MAP)
	end
	box(0, 0, width, height, { 10, 18, 44 }, 90)
	local scale = width / MAP_WIDTH
	local x, y = (SanHouse.SITE[1] - MAP_WEST) * scale, (MAP_NORTH - SanHouse.SITE[2]) * scale
	local pulse = time % 1500 / 1500
	box(x - 8 - pulse * 18, y - 8 - pulse * 18, 16 + pulse * 36, 16 + pulse * 36, RED, 150 * (1 - pulse))
	box(x - 8, y - 8, 16, 16, RED)
	write("SAN", x + 16, y - 16, 120, 32, WHITE, 16)
	write("LOS SANTOS", 0, height - 56, width - 24, 50, WHITE, 24, "right")
end

---- Kinds

screens.news = { width = 1024, height = 576, every = 50, draw = drawNews }
screens.wide = { width = 1536, height = 512, every = 50, draw = drawNews }
screens.wall = { width = TILES * TILE_WIDTH, height = TILES * TILE_HEIGHT, every = 80, draw = drawMonitors }
screens.weather = { width = 1024, height = 576, every = 2000, draw = drawWeather }
screens.stock = { width = 1024, height = 576, every = REPORT_EVERY, draw = drawStocks }
screens.map = { width = 1024, height = 340, every = 80, draw = drawMap }

-- How much of the wall of monitors fits on a screen. Each screen starts with another monitor.
local function getMonitors(width, height, number)
	local rows = math.max(1, math.min(TILES, math.floor(height / 0.95 + 0.5)))
	local columns = math.max(1, math.floor(width / (2 * height / rows) + 0.5))
	return { number % TILES / TILES, math.floor(number / 2) % TILES / TILES, columns / TILES, rows / TILES }
end

-- picture: like in SanPaint.addPicture. Returns false if it isn't a live one, or if the graphics card has no room for it.
function SanScreens.add(group, picture)
	local name, width, height = picture[1], picture[5], picture[7] - picture[6]
	if name == "news" and width / height > WIDE then
		name = "wide"
	end
	local screen = screens[name]
	if not screen then
		return false
	end
	if screen.group ~= group then
		screen.target = isElement(screen.target) and screen.target or dxCreateRenderTarget(screen.width, screen.height, false)
		screen.group, screen.lastDraw = group, 0
	end
	if not screen.target then
		return true
	end
	SanPaint.addPicture(group, picture, screen.target, name == "wall" and getMonitors(width, height, #group.pictures) or nil)
	return true
end

function SanScreens.stop(group)
	for _, screen in pairs(screens) do
		if screen.group == group then
			if isElement(screen.target) then
				destroyElement(screen.target)
			end
			screen.target, screen.group = nil, nil
		end
	end
end

local function askForReport(time)
	if time - lastReport < REPORT_EVERY then
		return
	end
	lastReport = time
	local bank = getResourceFromName("bank")
	report = bank and getResourceState(bank) == "running" and exports.bank:getStockReport() or nil
end

addEventHandler("onClientRender", root, function()
	local time, isShown = getTickCount(), false
	for _, screen in pairs(screens) do
		if screen.group and screen.target then
			isShown = true
			if time - screen.lastDraw >= screen.every then
				screen.lastDraw = time
				dxSetRenderTarget(screen.target, true)
				screen.draw(screen.width, screen.height, time)
				dxSetRenderTarget()
			end
		end
	end
	if isShown then
		askForReport(time)
	end
end)

addEventHandler("onClientRestore", root, function()
	for _, screen in pairs(screens) do
		screen.lastDraw = 0
	end
end)
