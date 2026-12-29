--[[
	The window of the stock exchange, in the building and on the phone: the market with a chart and trading, the own shares, and
	the news. It is a view of the bank window (Bank.openOther), so dialogs, messages and questions to the server are the same.
]]

local WIDTH, HEIGHT, HEADER, STRIP, SIDE = 1180, 760, 72, 32, 392
local THEME = {
	background = { 12, 17, 26 }, panel = { 19, 26, 38 }, row = { 29, 38, 54 }, hover = { 40, 52, 72 }, line = { 46, 58, 79 }, side = { 8, 12, 19 },
	soft = { 146, 158, 178 }, accent = { 226, 188, 102 }, good = { 62, 207, 142 }, danger = { 240, 102, 96 },
}
local COLORS = UI.COLORS
local LOGO = "M5 5v3M5 15v4M3 8h4v7H3zM12 3v4M12 13v5M10 7h4v6h-4zM19 6v4M19 17v3M17 10h4v7h-4z"
local PAGES = { { "market", "Market" }, { "mine", "My shares" }, { "news", "News" } }
local RANGES = { { "hour", "Hour" }, { "day", "Day" }, { "week", "Week" } }
local ACTIONS = {
	buy = { name = "Buy", button = "Buy", text = "A share pays you a part of its price each week." },
	sell = { name = "Sell", button = "Sell" },
	bet = { name = "Bet on falling", button = "Place the bet", text = "You win what the price loses, and lose what it gains. When it has doubled, the money is gone." },
	close = { name = "End the bet", button = "End the bet" },
}
local STRIP_SPEED, STRIP_SLOT = 46, 178 -- units per second, and for each company

local info -- while it is open
local page, sector, selected = "market", nil, 1
local mine = {} -- [index] = { count, paid, kept, next, betCount, betPaid }
local range, chart = "day", nil -- { times, prices }
local action, isBusy = "buy", false

---- What is known

local function setShares(list)
	mine = {}
	for _, row in ipairs(list or {}) do
		mine[row[1]] = { count = row[2], paid = row[3], kept = row[4], next = row[5], betCount = row[6], betPaid = row[7] }
	end
end

local function getShare(index)
	return mine[index] or { count = 0, paid = 0, kept = 0, next = 0, betCount = 0, betPaid = 0 }
end

local function loadChart()
	chart = nil
	local askedBrand, askedRange = selected, range
	Bank.ask("stock.chart", { brand = selected, range = range }, function(result)
		if result and info and selected == askedBrand and range == askedRange then
			chart = result
		end
	end)
end

local function select(index)
	page, selected = "market", index
	local share = getShare(index)
	if action == "sell" and share.count == 0 or action == "close" and share.betCount == 0 then
		action = "buy"
	end
	UI.setFieldText("page:count", "")
	loadChart()
end

---- Small parts

local function mix(color, background, part)
	return { color[1] * part + background[1] * (1 - part), color[2] * part + background[2] * (1 - part), color[3] * part + background[3] * (1 - part) }
end

local function getInk(change)
	return change >= 0 and COLORS.good or COLORS.danger
end

local function drawBadge(brand, x, y, width, height, size)
	UI.box(x, y, width, height, mix(brand.color, COLORS.panel, 0.42), 255, 6)
	UI.box(x, y + height * 0.2, 3, height * 0.6, brand.color, 255, 1)
	UI.text(brand.id, x + 3, y, width - 3, height, COLORS.text, size, "center")
end

-- The change with a triangle, so that it's clear without the colour. Ends at the right side.
local function drawChange(change, x, y, width, height, size)
	local text = ("%.1f%%"):format(math.abs(change))
	local ink = getInk(change)
	UI.text(text, x, y, width, height, ink, size, "right")
	UI.icon(change >= 0 and "M12 7l7 11H5z" or "M12 18L5 7h14z", x + width - UI.getTextWidth(text, size) - size * 1.7, y + height / 2 - size * 0.75, size * 1.5, ink)
end

local function drawSpark(values, last, x, y, width, height, ink)
	local low, high = last, last
	for _, value in ipairs(values) do
		low, high = math.min(low, value), math.max(high, value)
	end
	local size, step = math.max(high - low, high * 0.002), width / math.max(1, #values)
	for number = 1, #values, 2 do
		local following = values[number + 2] or last
		UI.line(x + (number - 1) * step, y + height - (values[number] - low) / size * height, x + math.min(#values, number + 1) * step, y + height - (following - low) / size * height, ink, 1.6)
	end
end

local function signed(amount)
	return (amount > 0 and "+" or "") .. Bank.format(amount)
end

---- The top of the window

local function drawStrip(x, y)
	UI.rectangle(x, y, WIDTH, STRIP, COLORS.side)
	local market, count = Exchange.market, #Exchange.BRANDS
	local shift = getTickCount() / 1000 * STRIP_SPEED % (count * STRIP_SLOT)
	for index, brand in ipairs(Exchange.BRANDS) do
		local left = (index - 1) * STRIP_SLOT - shift
		if left < -STRIP_SLOT then
			left = left + count * STRIP_SLOT
		end
		local part = math.min(1, (left - 6) / 70, (WIDTH - left - STRIP_SLOT + 10) / 70)
		if part > 0 then -- it fades at both ends
			local change = market.changes[index]
			UI.text(brand.id, x + left, y, 60, STRIP, mix(COLORS.accent, COLORS.side, part), 9)
			UI.text(Exchange.formatPrice(market.prices[index]), x + left + 42, y, 70, STRIP, mix(COLORS.text, COLORS.side, part), 9)
			UI.text(Exchange.formatChange(change), x + left + 98, y, 60, STRIP, mix(getInk(change), COLORS.side, part), 9)
		end
	end
end

local function drawHeader(x, y)
	UI.icon(LOGO, x + 24, y + 17, 38, COLORS.accent)
	UI.text("LSX", x + 74, y + 13, 90, 28, COLORS.text, 16)
	UI.text("Stock exchange", x + 74, y + 38, 140, 20, COLORS.soft, 9)
	local left = x + 216
	for _, item in ipairs(PAGES) do
		local width = UI.getTextWidth(item[2], 12) + 40
		local isMarked = page == item[1]
		local isHovered = UI.area(left, y + 16, width, 40, function()
			UI.removeFields("page:")
			page = item[1]
			if page == "market" and not chart then
				loadChart()
			end
		end)
		if isMarked or isHovered then
			UI.box(left, y + 16, width, 40, isMarked and COLORS.row or COLORS.panel, 255, 10)
		end
		UI.text(item[2], left, y + 16, width, 40, isMarked and COLORS.accent or COLORS.soft, 12, "center")
		left = left + width + 6
	end
	local right = x + WIDTH - 76
	UI.text("Bank account", right - 150, y + 14, 150, 20, COLORS.soft, 9, "right")
	UI.text(Bank.format(Bank.getMoney()), right - 190, y + 32, 190, 26, COLORS.text, 13, "right")
	if Exchange.market then
		right = right - 210
		UI.text("All companies", right - 150, y + 14, 150, 20, COLORS.soft, 9, "right")
		drawChange(Exchange.market.averageChange, right - 74, y + 32, 74, 26, 11)
		UI.text(("%.1f"):format(Exchange.market.average), right - 190, y + 32, 112, 26, COLORS.text, 13, "right")
	end
	Bank.drawClose(x + WIDTH - 54, y + 16)
end

---- The market

local function drawBrands(x, y, height)
	local market, left = Exchange.market, x
	local function chip(text, id)
		left = left + UI.chip(text, left, y, 30, sector == id, function()
			sector = id
			UI.scrollTo("brands", 0)
		end) + 7
	end
	chip("All", nil)
	for _, item in ipairs(Exchange.SECTORS) do
		chip(item.short, item.id)
	end
	local shown = {}
	for index, brand in ipairs(Exchange.BRANDS) do
		if not sector or brand.sector == sector then
			table.insert(shown, index)
		end
	end
	UI.list("brands", x, y + 42, SIDE, height - 42, 54, #shown, function(row, rowX, rowY, width)
		local index = shown[row]
		local brand, change, share = Exchange.BRANDS[index], market.changes[index], getShare(index)
		local isHovered = UI.area(rowX, rowY, width, 48, function() select(index) end)
		UI.box(rowX, rowY, width, 48, index == selected and COLORS.row or isHovered and COLORS.hover or COLORS.panel, 255, 9)
		if index == selected then
			UI.box(rowX, rowY + 8, 3, 32, COLORS.accent, 255, 1)
		end
		drawBadge(brand, rowX + 12, rowY + 11, 52, 26, 9)
		local owns = share.count > 0 and share.count .. " shares" or nil
		if share.betCount > 0 then
			owns = (owns and owns .. ", " or "") .. "bet on " .. share.betCount
		end
		UI.text(brand.name, rowX + 74, rowY + 4, 126, 22, COLORS.text, 10)
		UI.text(owns or Exchange.getSector(brand.sector).short, rowX + 74, rowY + 23, 126, 20, owns and COLORS.accent or COLORS.soft, 9)
		drawSpark(Exchange.lines[index] or {}, market.prices[index], rowX + 204, rowY + 13, 66, 22, getInk(change))
		UI.text(Exchange.formatPrice(market.prices[index]), rowX + width - 110, rowY + 4, 98, 22, COLORS.text, 11, "right")
		drawChange(change, rowX + width - 90, rowY + 23, 78, 20, 9)
	end)
end

-- Round numbers for about four lines between these two prices
local function getStep(size)
	local step = 10 ^ math.floor(math.log10(size / 4))
	for _, factor in ipairs({ 1, 2, 2.5, 5, 10 }) do
		if size / (step * factor) <= 5 then
			return step * factor
		end
	end
	return step * 10
end

local function getTimeText(time)
	if range == "week" then
		return Bank.getDate(time)
	end
	local date = getRealTime(time)
	return ("%02d:%02d"):format(date.hour, date.minute)
end

local function drawChart(x, y, width, height)
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	local left = x + 16
	for _, item in ipairs(RANGES) do
		left = left + UI.chip(item[2], left, y + 12, 28, range == item[1], function()
			range = item[1]
			loadChart()
		end) + 6
	end
	if not chart then
		return Bank.drawEmpty("Loading...", x, y, width, height)
	end
	local last = Exchange.market.prices[selected]
	local values = chart.prices
	local count, low, high = #values + 1, last, last
	for _, value in ipairs(values) do
		low, high = math.min(low, value), math.max(high, value)
	end
	local change = (last / values[1] - 1) * 100
	local ink = getInk(change)
	drawChange(change, x + width - 180, y + 12, 160, 28, 12)
	local space = math.max((high - low) * 0.08, high * 0.004)
	low, high = math.max(0, low - space), high + space
	local plotX, plotY, plotWidth, plotHeight = x + 18, y + 54, width - 96, height - 88
	local function getX(number)
		return plotX + (number - 1) / (count - 1) * plotWidth
	end
	local function getY(value)
		return plotY + plotHeight - (value - low) / (high - low) * plotHeight
	end
	local step = getStep(high - low)
	for number = math.ceil(low / step), math.floor(high / step) do
		local lineY = getY(number * step)
		UI.rectangle(plotX, lineY, plotWidth, 1, COLORS.line, 110)
		UI.text(step < 1 and Exchange.formatPrice(number * step) or Bank.format(number * step), plotX + plotWidth + 8, lineY - 10, 66, 20, COLORS.soft, 9)
	end
	for number = 1, count - 1 do
		local from, to = getY(values[number]), getY(values[number + 1] or last)
		local middle = (from + to) / 2
		UI.fill(getX(number), middle, getX(number + 1), plotY + plotHeight, ink, 24)
		UI.line(getX(number), from, getX(number + 1), to, ink, 2)
	end
	UI.circle(getX(count), getY(last), 4.5, COLORS.panel)
	UI.circle(getX(count), getY(last), 3.5, ink)
	local now = getRealTime().timestamp
	for place = 0, 2 do
		local number = math.floor(1 + place * (count - 1) / 2 + 0.5)
		UI.text(place == 2 and "Now" or getTimeText(chart.times[number] or now), getX(number) - (place == 0 and 0 or place == 1 and 60 or 120), y + height - 30, 120, 20, COLORS.soft, 9, place == 0 and "left" or place == 1 and "center" or "right")
	end

	local cursorX = UI.getCursor()
	if UI.area(plotX, plotY - 6, plotWidth, plotHeight + 12, function() end) then
		local number = math.max(1, math.min(count, math.floor((cursorX - plotX) / plotWidth * (count - 1) + 1.5)))
		local value, pointX = values[number] or last, getX(number)
		UI.rectangle(pointX, plotY, 1, plotHeight, COLORS.soft, 120)
		UI.circle(pointX, getY(value), 5, COLORS.panel)
		UI.circle(pointX, getY(value), 4, COLORS.text)
		local boxX = pointX + 12 + 150 > plotX + plotWidth and pointX - 162 or pointX + 12
		UI.box(boxX, plotY + 4, 150, 50, COLORS.hover, 255, 8)
		UI.text(Exchange.formatPrice(value), boxX + 12, plotY + 6, 126, 24, COLORS.text, 12)
		UI.text(chart.times[number] and getTimeText(chart.times[number]) or "Now", boxX + 12, plotY + 28, 126, 20, COLORS.soft, 9)
	end
end

-- The most shares that are possible now
local function getMaximum()
	local share, price = getShare(selected), Exchange.market.prices[selected]
	if action == "sell" then
		return share.count
	elseif action == "close" then
		return share.betCount
	end
	local room = math.min(Exchange.LIMIT - share.paid - share.betPaid, math.floor(Bank.getMoney() / (1 + Exchange.FEE / 100)))
	local count = math.max(0, math.floor(room / price))
	while count > 0 and (Exchange.getCost(count, price) > room or Exchange.getCost(count, price) + Exchange.getFee(Exchange.getCost(count, price)) > Bank.getMoney()) do
		count = count - 1
	end
	return count
end

local function trade()
	local count = Bank.readAmount(UI.getFieldText("page:count"))
	if isBusy then
		return
	elseif not count then
		return Bank.notify("How many shares?", true)
	end
	isBusy = true
	local done, brand = action, Exchange.BRANDS[selected]
	Bank.send("stock.trade", { brand = selected, action = action, count = count }, nil, function(result)
		isBusy = false
		if not result then
			return
		end
		setShares(result.shares)
		UI.setFieldText("page:count", "")
		local text
		if done == "buy" then
			text = ("You have bought %d shares of %s."):format(count, brand.name)
		elseif done == "bet" then
			text = ("Your bet is placed: %s has to fall."):format(brand.name)
		else
			text = ("You got %s. That is %s."):format(Bank.format(result.money), result.profit > 0 and "a profit of " .. Bank.format(result.profit) or result.profit < 0 and "a loss of " .. Bank.format(-result.profit) or "what you had put in")
		end
		Bank.notify(text, result.profit ~= nil and result.profit < 0)
		if getShare(selected).count == 0 and action == "sell" or getShare(selected).betCount == 0 and action == "close" then
			action = "buy"
		end
	end)
end

local function drawTrade(x, y, width, height)
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	local share, price, left = getShare(selected), Exchange.market.prices[selected], x + 16
	for _, id in ipairs({ "buy", "sell", "bet", "close" }) do
		if id ~= "sell" and id ~= "close" or id == "sell" and share.count > 0 or id == "close" and share.betCount > 0 then
			left = left + UI.chip(ACTIONS[id].name, left, y + 14, 30, action == id, function()
				action = id
				UI.setFieldText("page:count", "")
			end) + 7
		end
	end
	local maximum = getMaximum()
	UI.text("How many shares", x + 18, y + 54, 200, 20, COLORS.soft, 9)
	local text = UI.field("page:count", x + 16, y + 76, 150, 42, { placeholder = "0", length = 9 })
	left = x + 176
	for _, part in ipairs({ { "1/4", 0.25 }, { "1/2", 0.5 }, { "Max", 1 } }) do
		left = left + UI.chip(part[1], left, y + 82, 30, false, function()
			UI.setFieldText("page:count", tostring(math.max(math.min(1, maximum), math.floor(maximum * part[2]))))
		end) + 6
	end
	UI.text(maximum > 0 and "At most " .. maximum or action == "buy" and "No money or limit reached" or "", left + 6, y + 82, x + width - left - 16, 30, COLORS.soft, 9)

	local count = Bank.readAmount(text) or 0
	local isOut = action == "buy" or action == "bet"
	local amount = isOut and Exchange.getCost(count, price) or action == "sell" and Exchange.getValue(count, price)
		or Exchange.getBetValue(count, share.betCount > 0 and share.betPaid * count / share.betCount or 0, price)
	local fee = Exchange.getFee(amount)
	local rowY = y + 130
	for _, row in ipairs({ { "Fee, 1%", Bank.format(fee) }, { isOut and "You pay" or "You get", Bank.format(isOut and amount + fee or amount - fee) } }) do
		UI.text(row[1], x + 18, rowY, 90, 24, COLORS.soft, 10)
		UI.text(row[2], x + 104, rowY, 160, 24, COLORS.text, row[1]:sub(1, 3) == "You" and 14 or 10, "right")
		rowY = rowY + 26
	end
	UI.button(ACTIONS[action].button, x + width - 172, y + 134, 156, 44, trade, "accent", isBusy or count < 1 or count > maximum)
	if ACTIONS[action].text then
		UI.lines(ACTIONS[action].text, x + 18, y + 190, width - 36, 2, COLORS.soft, 9)
	end
end

local function drawOwned(x, y, width, height)
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	local brand, share, price = Exchange.BRANDS[selected], getShare(selected), Exchange.market.prices[selected]
	UI.text("What you have", x + 18, y + 12, width - 36, 26, COLORS.soft, 11)
	local rowY = y + 44
	local function row(name, text, ink)
		UI.text(name, x + 18, rowY, width - 130, 22, COLORS.soft, 10)
		UI.text(text, x + 100, rowY, width - 118, 22, ink or COLORS.text, 10, "right")
		rowY = rowY + 24
	end
	if share.count == 0 and share.betCount == 0 then
		UI.lines("Nothing yet. You can put up to " .. Bank.format(Exchange.LIMIT) .. " into this company.", x + 18, rowY, width - 36, 3, COLORS.soft, 10)
		rowY = rowY + 72
		row("Payout each week", ("%.1f%% of the price"):format(brand.payout))
	end
	if share.count > 0 then
		local value = Exchange.getValue(share.count, price)
		row(share.count .. " shares", Bank.format(value))
		row("Profit", signed(value - share.paid), getInk(value - share.paid))
		row("Payout, " .. Bank.getDate(share.next, true), Bank.format(share.kept * price * brand.payout / 100))
	end
	if share.betCount > 0 then
		local value = Exchange.getBetValue(share.betCount, share.betPaid, price)
		row("Bet on " .. share.betCount, Bank.format(value))
		row("Profit of the bet", signed(value - share.betPaid), getInk(value - share.betPaid))
	end
	local put = share.paid + share.betPaid
	UI.text(("%s of %s"):format(Bank.format(put), Bank.format(Exchange.LIMIT)), x + 18, y + height - 48, width - 36, 20, COLORS.soft, 9)
	UI.box(x + 18, y + height - 24, width - 36, 8, COLORS.row, 255, 4)
	if put > 0 then
		UI.rectangle(x + 20, y + height - 23, math.max(3, (width - 40) * math.min(1, put / Exchange.LIMIT)), 6, COLORS.accent)
	end
end

local function drawMarket(x, y, width, height)
	drawBrands(x, y, height)
	local left, right = x + SIDE + 18, width - SIDE - 18
	local brand, price, change = Exchange.BRANDS[selected], Exchange.market.prices[selected], Exchange.market.changes[selected]
	drawBadge(brand, left, y + 4, 74, 42, 13)
	UI.text(brand.name, left + 90, y - 2, 330, 32, COLORS.text, 17)
	UI.text(Exchange.getSector(brand.sector).name, left + 90, y + 28, 330, 22, COLORS.soft, 10)
	UI.text(Exchange.formatPrice(price), left + right - 300, y - 4, 300, 34, COLORS.text, 20, "right")
	drawChange(change, left + right - 160, y + 28, 160, 22, 11)
	drawChart(left, y + 60, right, height - 60 - 256)
	drawTrade(left, y + height - 244, 454, 244)
	drawOwned(left + 466, y + height - 244, right - 466, 244)
end

---- The own shares

local function drawTile(title, text, x, y, width, ink)
	UI.box(x, y, width, 84, COLORS.panel, 255, 12)
	UI.text(title, x + 18, y + 12, width - 30, 22, COLORS.soft, 10)
	UI.text(text, x + 18, y + 36, width - 30, 34, ink or COLORS.text, 17)
end

local function drawMine(x, y, width, height)
	local rows, worth, paid, payout = {}, 0, 0, 0
	for index, brand in ipairs(Exchange.BRANDS) do
		local share, price = getShare(index), Exchange.market.prices[index]
		if share.count > 0 then
			local value = Exchange.getValue(share.count, price)
			table.insert(rows, { index = index, text = share.count .. " shares", paid = share.paid, value = value, last = Bank.getDate(share.next, true), action = "sell" })
			worth, paid, payout = worth + value, paid + share.paid, payout + share.kept * price * brand.payout / 100
		end
		if share.betCount > 0 then
			local value = Exchange.getBetValue(share.betCount, share.betPaid, price)
			table.insert(rows, { index = index, text = "Bet on falling, " .. share.betCount, paid = share.betPaid, value = value, last = "", action = "close" })
			worth, paid = worth + value, paid + share.betPaid
		end
	end
	local tile = (width - 48) / 4
	drawTile("Worth now", Bank.format(worth), x, y, tile)
	drawTile("Profit", signed(worth - paid), x + tile + 16, y, tile, getInk(worth - paid))
	drawTile("Next payouts together", Bank.format(payout), x + (tile + 16) * 2, y, tile)
	local left = x + (tile + 16) * 3
	UI.box(left, y, tile, 84, COLORS.panel, 255, 12)
	UI.text("VIP trader floor", left + 18, y + 12, tile - 30, 22, COLORS.soft, 10)
	UI.text(worth >= Exchange.VIP and "You may go in" or Bank.format(Exchange.VIP - worth) .. " missing", left + 18, y + 32, tile - 30, 24, worth >= Exchange.VIP and COLORS.accent or COLORS.text, 11)
	UI.box(left + 18, y + 62, tile - 36, 8, COLORS.row, 255, 4)
	if worth > 0 then
		UI.rectangle(left + 20, y + 63, math.max(3, (tile - 40) * math.min(1, worth / Exchange.VIP)), 6, COLORS.accent)
	end
	y, height = y + 104, height - 104
	if #rows == 0 then
		UI.box(x, y, width, height, COLORS.panel, 255, 12)
		return Bank.drawEmpty("You don't have shares yet. Choose a company on the page \"Market\".", x, y, width, height)
	end
	local columns = { { "Put in", 480 }, { "Worth now", 620 }, { "Profit", 770 }, { "Next payout", 900 } }
	UI.text("Company", x + 18, y, 200, 24, COLORS.soft, 9)
	for _, column in ipairs(columns) do
		UI.text(column[1], x + column[2] - 120, y, 120, 24, COLORS.soft, 9, "right")
	end
	UI.list("mine", x, y + 28, width, height - 28, 60, #rows, function(number, rowX, rowY, rowWidth)
		local row = rows[number]
		local brand = Exchange.BRANDS[row.index]
		UI.box(rowX, rowY, rowWidth, 52, COLORS.panel, 255, 10)
		drawBadge(brand, rowX + 14, rowY + 13, 56, 26, 9)
		UI.text(brand.name, rowX + 84, rowY + 5, 250, 24, COLORS.text, 11)
		UI.text(row.text, rowX + 84, rowY + 26, 250, 20, COLORS.soft, 9)
		local profit = row.value - row.paid
		for column, text in ipairs({ Bank.format(row.paid), Bank.format(row.value), signed(profit), row.last }) do
			UI.text(text, rowX + columns[column][2] - 140, rowY, 140, 52, column == 3 and getInk(profit) or COLORS.text, 11, "right")
		end
		UI.button(row.action == "sell" and "Sell" or "End the bet", rowX + rowWidth - 138, rowY + 8, 124, 36, function()
			select(row.index)
			action = row.action
		end)
	end)
end

---- The news

local function getAge(time)
	local minutes = math.max(0, math.floor((getRealTime().timestamp - time) / 60))
	return minutes < 1 and "Just now" or minutes < 60 and minutes .. " min ago" or minutes < 1440 and math.floor(minutes / 60) .. " h ago" or Bank.getDate(time, true)
end

local function drawNews(x, y, width, height)
	if #Exchange.news == 0 then
		return Bank.drawEmpty("No news yet. The first headline comes soon.", x, y, width, height)
	end
	UI.list("news", x, y, width, height, 66, #Exchange.news, function(number, rowX, rowY, rowWidth)
		local item = Exchange.news[number]
		local name, color, brand = Exchange.getSubject(item.subject)
		local isHovered = brand and UI.area(rowX, rowY, rowWidth, 58, function() select(Exchange.INDEX[brand.id]) end)
		UI.box(rowX, rowY, rowWidth, 58, isHovered and COLORS.hover or COLORS.panel, 255, 10)
		if brand then
			drawBadge(brand, rowX + 14, rowY + 16, 56, 26, 9)
		else
			UI.box(rowX + 14, rowY + 16, 56, 26, color, 255, 6)
			UI.text("ALL", rowX + 14, rowY + 16, 56, 26, COLORS.text, 9, "center")
		end
		UI.text(item.text, rowX + 88, rowY + 7, rowWidth - 220, 26, COLORS.text, 12)
		UI.text(name .. "  -  " .. getAge(item.time), rowX + 88, rowY + 32, rowWidth - 220, 20, COLORS.soft, 9)
		drawChange(item.change, rowX + rowWidth - 130, rowY, 112, 58, 13)
	end)
end

---- The window

local view = {}

function view.draw()
	local window = Bank.getWindow()
	local x, y = window.x, window.y
	UI.rectangle(0, 0, UI.width, UI.height, { 5, 6, 9 }, 90)
	UI.box(x - 1, y - 1, WIDTH + 2, HEIGHT + 2, COLORS.line, 255, 19)
	UI.box(x, y, WIDTH, HEIGHT, COLORS.background, 255, 18)
	drawHeader(x, y)
	if Exchange.market then
		drawStrip(x, y + HEADER)
		local draw = page == "market" and drawMarket or page == "mine" and drawMine or drawNews
		draw(x + 24, y + HEADER + STRIP + 20, WIDTH - 48, HEIGHT - HEADER - STRIP - 40)
	else
		Bank.drawEmpty("Waiting for the prices...", x, y, WIDTH, HEIGHT)
	end
	Bank.drawOverlays(window)
end

function view.key(key)
	if not Bank.useKey(key) and key == "enter" and page == "market" and Exchange.market then
		trade()
	end
end

addEvent("exchange:open", true)
addEventHandler("exchange:open", resourceRoot, function(newInfo)
	newInfo.place = "exchange"
	if not Bank.openOther(view, newInfo) then
		return
	end
	info, isBusy, chart = newInfo, false, nil
	UI.setColors(THEME)
	setShares(newInfo.shares)
	Exchange.setWindowOpen(true)
	page = "market"
	loadChart()
end)

Bank.onClose(function()
	if info then
		info = nil
		Exchange.setWindowOpen(false)
	end
end)

Exchange.onChange(function(what)
	if what == "state" and info and chart and range == "hour" then -- the chart of the hour grows with each new price
		table.insert(chart.times, getRealTime().timestamp)
		table.insert(chart.prices, Exchange.market.prices[selected])
	end
end)

-- A payout, or a bet that is over, changes the shares while the window is open.
setTimer(function()
	if info then
		Bank.ask("stock.mine", nil, function(result)
			setShares(result and result.shares)
		end)
	end
end, 30000, 0)

-- For the phone
function openStocks()
	triggerServerEvent("exchange:visit", resourceRoot, true)
end
