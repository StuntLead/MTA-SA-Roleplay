-- The live prices on this client. The server sends them only while somebody can see them: in the building, before it, or in the window.

local INTERVAL = 1000
local REPORT_TIME = 15000 -- so long the prices keep coming after somebody asked for a report
local FRONT, FRONT_RANGE = { 1410, -1680 }, 130

Exchange.market = nil -- { prices, changes, average, averageChange }, nothing until the server has answered
Exchange.lines = {} -- the last day of each company
Exchange.news = {} -- the newest first

local listeners = {}
local isWindowOpen, isListening = false, false
local reportedUntil = 0

-- run(what, item): what is "state", or "news" with the new headline
function Exchange.onChange(run)
	table.insert(listeners, run)
end

local function tellAll(what, item)
	for _, run in ipairs(listeners) do
		run(what, item)
	end
end

-- "inside", "street", or nothing when the building is far away
function Exchange.getPlace()
	if Exchange.isInside(localPlayer) then
		return "inside"
	elseif getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0 then
		local x, y = getElementPosition(localPlayer)
		return getDistanceBetweenPoints2D(x, y, FRONT[1], FRONT[2]) <= FRONT_RANGE and "street" or nil
	end
end

local function update()
	local isWanted = getElementData(localPlayer, "loggedin") == 1 and (isWindowOpen or getTickCount() < reportedUntil or Exchange.getPlace() ~= nil)
	if isWanted ~= isListening then
		isListening = isWanted
		triggerServerEvent("exchange:listen", resourceRoot, isWanted)
	end
end
setTimer(update, INTERVAL, 0)

function Exchange.setWindowOpen(isOpen)
	isWindowOpen = isOpen
	update()
end

addEvent("exchange:state", true)
addEventHandler("exchange:state", resourceRoot, function(state, lines, news)
	Exchange.market, Exchange.lines, Exchange.news = state, lines or Exchange.lines, news or Exchange.news
	tellAll("state")
end)

addEvent("exchange:news", true)
addEventHandler("exchange:news", resourceRoot, function(item)
	table.insert(Exchange.news, 1, item)
	tellAll("news", item)
end)

-- The name and the colour of what a headline is about: a company or a sector
function Exchange.getSubject(id)
	local brand = Exchange.BRANDS[Exchange.INDEX[id] or 0]
	if brand then
		return brand.name, brand.color, brand
	end
	local sector = Exchange.getSector(id)
	return sector and sector.name or "The market", { 96, 110, 136 }
end

--Exported
-- The market for the screens of another resource, or nothing until the server has sent it. Ask again within 15 seconds to
-- keep it up to date.
function getStockReport()
	reportedUntil = getTickCount() + REPORT_TIME
	local market = Exchange.market
	if not market then
		return nil
	end
	local report = { average = market.average, change = market.averageChange, companies = {}, news = {} }
	for index, brand in ipairs(Exchange.BRANDS) do
		report.companies[index] = { id = brand.id, name = brand.name, price = Exchange.formatPrice(market.prices[index]), change = market.changes[index], color = brand.color }
	end
	for index = 1, math.min(4, #Exchange.news) do
		report.news[index] = Exchange.news[index].text
	end
	return report
end
