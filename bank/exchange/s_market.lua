--[[
	The prices. Every few seconds each price takes a small random step, and every now and then there is a headline that moves a
	company or a whole sector at once. Steps up and down are equally strong, so nobody can earn money by watching closely, and
	trades of players don't move a price. While the server is off, the prices stand still.

	The clients that show prices (in the building, before it, or in the window) said so with "exchange:listen" and get them all.
]]

local TICK = 15 -- seconds
local POINT = 600 -- seconds between two points that are kept in the database
local DAY_POINTS, WEEK_POINTS = 144, 1008
local HOUR_TICKS = 240
local LINE_STEP = 4 -- the small charts show each fourth point of a day
local PULL = 0.025 -- how much of the way back to the first price it goes on a day
local LOWEST, HIGHEST = 0.05, 20 -- times the first price
local NEWS_MIN, NEWS_MAX = 8 * 60, 20 * 60
local NEWS_KEPT = 40
local SMALL, BIG = { 1.5, 6 }, { 8, 16 } -- percent
local BIG_CHANCE, SECTOR_CHANCE = 0.1, 0.12
local EXCITED_TIME, EXCITED = 600, 1.8 -- after a headline a price moves this much more
local READY_TIME = 4500 -- until the tables are there after the first start

local prices = {} -- by the place in the list of companies, not rounded
local excited = {} -- [index] = until when
local points, ticks = {}, {} -- { time, prices }, the last one is the newest
local news = {} -- { time, brand or sector, text, change }, the first one is the newest
local listeners = {}
local isOpen = false
local nextNews, lastBrand

local function now()
	return getRealTime().timestamp
end

local function round(value)
	return math.floor(value * 100 + 0.5) / 100
end

local function execute(text, ...)
	return dbExec(exports.mysql:getConn("mta"), text, ...)
end

function Exchange.isOpen()
	return isOpen
end

function Exchange.getPrice(index)
	return math.max(0.01, round(prices[index]))
end

local function getPrices()
	local list = {}
	for index in ipairs(Exchange.BRANDS) do
		list[index] = Exchange.getPrice(index)
	end
	return list
end

-- The average of all companies, 1000 at the beginning
local function getAverage(list)
	local sum = 0
	for index, brand in ipairs(Exchange.BRANDS) do
		sum = sum + list[index] / brand.base
	end
	return math.floor(sum / #Exchange.BRANDS * 10000 + 0.5) / 10
end

---- For the clients

-- What changes all the time: the prices, their change since yesterday in percent, and the same for the average
local function getState()
	local current, old = getPrices(), points[math.max(1, #points - DAY_POINTS + 1)][2]
	local changes = {}
	for index in ipairs(current) do
		changes[index] = math.floor((current[index] / old[index] - 1) * 1000 + 0.5) / 10
	end
	local average = getAverage(current)
	return { prices = current, changes = changes, average = average, averageChange = math.floor((average / getAverage(old) - 1) * 1000 + 0.5) / 10 }
end

-- The last day of each company, for the small charts
local function getLines()
	local lines = {}
	for index in ipairs(Exchange.BRANDS) do
		lines[index] = {}
		for point = math.max(1, #points - DAY_POINTS + 1), #points, LINE_STEP do
			table.insert(lines[index], round(points[point][2][index]))
		end
	end
	return lines
end

local function send(name, ...)
	local players = {}
	for player in pairs(listeners) do
		table.insert(players, player)
	end
	if #players > 0 then
		triggerClientEvent(players, name, resourceRoot, ...)
	end
end

addEvent("exchange:listen", true)
addEventHandler("exchange:listen", resourceRoot, function(isListening)
	listeners[client] = isListening == true or nil
	if listeners[client] and isOpen then
		triggerClientEvent(client, "exchange:state", resourceRoot, getState(), getLines(), news)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	listeners[source] = nil
end)

-- Points for the big chart: times and prices of a company. range: "hour", "day" or "week"
function Exchange.getChart(index, range)
	local list, first, step = points, math.max(1, #points - DAY_POINTS + 1), 1
	if range == "hour" then
		list, first = ticks, 1
	elseif range == "week" then
		first, step = 1, 6
	end
	local chart = { times = {}, prices = {} }
	for number = #list, first, -step do -- so that the newest one is always there
		table.insert(chart.times, 1, list[number][1])
		table.insert(chart.prices, 1, round(list[number][2][index]))
	end
	return chart
end

---- Moving

local function getNormal()
	return math.sqrt(-2 * math.log(1 - math.random())) * math.cos(2 * math.pi * math.random())
end

-- One random step of a price for this many seconds. The average of all possible steps is no change, apart from the slow way back.
local function step(price, brand, seconds, strength)
	local part = seconds / 86400
	local risk = brand.risk / 100 * math.sqrt(part) * strength
	local pull = PULL * part * math.log(brand.base / price)
	price = price * math.exp(risk * getNormal() - risk * risk / 2 + pull)
	return math.max(brand.base * LOWEST, math.min(brand.base * HIGHEST, price))
end

local function change(index, percent)
	local brand = Exchange.BRANDS[index]
	prices[index] = math.max(brand.base * LOWEST, math.min(brand.base * HIGHEST, prices[index] * (1 + percent / 100)))
	excited[index] = now() + EXCITED_TIME
end

local function makeNews()
	local isGood = math.random(2) == 1
	local size = math.random() < BIG_CHANCE and BIG or SMALL
	local percent = (size[1] + math.random() * (size[2] - size[1])) * (isGood and 1 or -1)
	local item = { time = now() }
	if math.random() < SECTOR_CHANCE then
		local sector = Exchange.SECTORS[math.random(#Exchange.SECTORS)]
		percent = math.max(-6, math.min(6, percent)) / 1.5
		for index, brand in ipairs(Exchange.BRANDS) do
			if brand.sector == sector.id then
				change(index, percent)
			end
		end
		item.subject, item.text = sector.id, Exchange.getSectorHeadline(sector, isGood)
	else
		local index
		repeat
			index = math.random(#Exchange.BRANDS)
		until index ~= lastBrand
		lastBrand = index
		change(index, percent)
		item.subject, item.text = Exchange.BRANDS[index].id, Exchange.getHeadline(Exchange.BRANDS[index], isGood)
	end
	item.change = math.floor(percent * 10 + 0.5) / 10
	table.insert(news, 1, item)
	news[NEWS_KEPT + 1] = nil
	execute("INSERT INTO `stock_news` (`time`, `subject`, `text`, `change`) VALUES (?, ?, ?, ?)", item.time, item.subject, item.text, item.change)
	return item
end

local function copyPrices()
	local list = {}
	for index in ipairs(Exchange.BRANDS) do
		list[index] = prices[index]
	end
	return list
end

local function pack(list)
	local named = {}
	for index, brand in ipairs(Exchange.BRANDS) do
		named[brand.id] = math.floor(list[index] * 10000 + 0.5) / 10000
	end
	return toJSON(named, true)
end

local function keepPoint()
	local point = { now(), copyPrices() }
	table.insert(points, point)
	if #points > WEEK_POINTS then
		table.remove(points, 1)
	end
	execute("INSERT IGNORE INTO `stock_history` (`time`, `prices`) VALUES (?, ?)", point[1], pack(point[2]))
end

local function tick()
	if not isOpen then
		return
	end
	local time = now()
	for index, brand in ipairs(Exchange.BRANDS) do
		prices[index] = step(prices[index], brand, TICK, (excited[index] or 0) > time and EXCITED or 1)
	end
	local item
	if time >= nextNews then
		nextNews = time + math.random(NEWS_MIN, NEWS_MAX)
		item = makeNews()
	end
	table.insert(ticks, { time, copyPrices() })
	if #ticks > HOUR_TICKS then
		table.remove(ticks, 1)
	end
	local isPoint = time - points[#points][1] >= POINT
	if isPoint then
		keepPoint()
	end
	send("exchange:state", getState(), isPoint and getLines() or nil)
	if item then
		send("exchange:news", item)
	end
	Exchange.checkBets()
end
setTimer(tick, TICK * 1000, 0)

---- Loading

local function unpackPoint(text)
	local named, list = fromJSON(text or ""), {}
	if type(named) ~= "table" then
		return
	end
	for index, brand in ipairs(Exchange.BRANDS) do
		list[index] = tonumber(named[brand.id]) or brand.base -- a new company starts now
	end
	return list
end

-- The very first start: a week of made up prices, so that the charts aren't empty
local function invent()
	local time, list = now(), {}
	for index, brand in ipairs(Exchange.BRANDS) do
		list[index] = brand.base * (0.85 + math.random() * 0.3)
	end
	for number = WEEK_POINTS, 1, -1 do
		local copy = {}
		for index, brand in ipairs(Exchange.BRANDS) do
			list[index] = step(list[index], brand, POINT, 1.3)
			copy[index] = list[index]
		end
		table.insert(points, { time - number * POINT, copy })
	end
	for first = 1, #points, 100 do
		local marks, values = {}, {}
		for number = first, math.min(#points, first + 99) do
			table.insert(marks, "(?, ?)")
			table.insert(values, points[number][1])
			table.insert(values, pack(points[number][2]))
		end
		execute("INSERT IGNORE INTO `stock_history` (`time`, `prices`) VALUES " .. table.concat(marks, ", "), unpack(values))
	end
end

local function open()
	Bank.start(function()
		local rows = Bank.query("SELECT `time`, `prices` FROM `stock_history` ORDER BY `time` DESC LIMIT " .. WEEK_POINTS)
		local headlines = Bank.query("SELECT `time`, `subject`, `text`, `change` FROM `stock_news` ORDER BY `id` DESC LIMIT " .. NEWS_KEPT)
		if not rows or not headlines or not Exchange.loadShares() then
			return outputDebugString("[EXCHANGE] The tables couldn't be read, so the stock exchange stays closed.", 1)
		end
		for number = #rows, 1, -1 do
			local list = unpackPoint(rows[number].prices)
			if list then
				table.insert(points, { tonumber(rows[number].time), list })
			end
		end
		if #points == 0 then
			invent()
		else
			execute("DELETE FROM `stock_history` WHERE `time` < ?", points[1][1])
		end
		for _, row in ipairs(headlines) do
			table.insert(news, { time = tonumber(row.time), subject = row.subject, text = row.text, change = tonumber(row.change) })
		end
		if #news == NEWS_KEPT then
			execute("DELETE FROM `stock_news` WHERE `time` < ?", news[NEWS_KEPT].time)
		end
		for index, price in ipairs(points[#points][2]) do
			prices[index] = price
		end
		table.insert(ticks, { now(), copyPrices() })
		nextNews = now() + math.random(60, NEWS_MIN)
		isOpen = true
		send("exchange:state", getState(), getLines(), news)
	end)
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(open, READY_TIME, 1)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	if isOpen and now() - points[#points][1] > 60 then
		keepPoint()
	end
end)
