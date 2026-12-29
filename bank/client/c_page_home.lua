-- The first page: the card, the money, and where it came from and went to in the last weeks

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local CATEGORIES = 5 -- how many are shown, the rest is "Other"
local STEPS = { 1, 2, 5, 10 }

local overview -- what the server sent
local days, sums -- [1 = the oldest day] = { income, spent }, and { income, spent }
local largest -- the highest day of each direction
local categories -- { [false: income, true: spent] = { { name, total }, ... } }
local isSpent = true -- which categories are shown

local function group(isOut)
	local totals, list = {}, {}
	for _, row in ipairs(overview.sums) do
		if row.isOut == isOut then
			totals[row.category] = (totals[row.category] or 0) + row.total
		end
	end
	for name, total in pairs(totals) do
		table.insert(list, { name, total })
	end
	table.sort(list, function(a, b) return a[2] > b[2] or a[2] == b[2] and a[1] < b[1] end)
	while #list > CATEGORIES do
		local last = table.remove(list)
		list[CATEGORIES] = { "Other", list[CATEGORIES][2] + last[2] }
	end
	return list
end

local function load()
	Bank.ask("overview", nil, function(result)
		if not result or not Bank.isShown("home") then
			return
		end
		overview, days, sums, largest = result, {}, { 0, 0 }, { 0, 0 }
		for index = 1, Bank.DAYS do
			days[index] = { 0, 0 }
		end
		for _, row in ipairs(result.sums) do
			local day, side = days[Bank.DAYS - (row.age or 0)], row.isOut and 2 or 1
			if day then
				day[side] = day[side] + row.total
				sums[side] = sums[side] + row.total
				largest[side] = math.max(largest[side], day[side])
			end
		end
		categories = { [false] = group(false), [true] = group(true) }
		Bank.setRequests(Bank.getAccount(), result.requests)
	end)
end

local function getShort(amount)
	if amount >= 1000000 then
		return ("$%gm"):format(amount / 1000000)
	end
	return amount >= 1000 and ("$%gk"):format(amount / 1000) or "$" .. amount
end

-- A round number, so that about three of them are as much as this
local function getStep(amount)
	local size = 10 ^ math.floor(math.log10(math.max(1, amount / 3)))
	for _, factor in ipairs(STEPS) do
		if size * factor * 3 >= amount then
			return size * factor
		end
	end
	return size * 10
end

-- One bar per day: income goes up, and what was spent goes down
local function drawChart(x, y, width, height)
	Bank.drawPanel(x, y, width, height, "Last 4 weeks")
	if not overview then
		return Bank.drawEmpty("Loading...", x, y, width, height)
	elseif largest[1] + largest[2] == 0 then
		return Bank.drawEmpty("Nothing happened on this account in the last 4 weeks.", x, y, width, height)
	end
	local legend = x + width - 20
	for side = 2, 1, -1 do
		local text = (side == 1 and "In " or "Out ") .. Bank.format(sums[side])
		local textWidth = UI.getTextWidth(text, 10)
		legend = legend - textWidth
		UI.text(text, legend, y + 12, textWidth + 6, 28, COLORS.text, 10)
		legend = legend - 18
		UI.box(legend, y + 20, 12, 12, side == 1 and COLORS.moneyIn or COLORS.moneyOut, 255, 3)
		legend = legend - 20
	end

	local left, top, plotWidth, plotHeight = x + 66, y + 54, width - 86, height - 88
	local scale = plotHeight / (largest[1] + largest[2])
	local zero = top + largest[1] * scale
	local step = getStep(math.max(largest[1], largest[2]))
	for index = -math.floor(largest[2] / step), math.floor(largest[1] / step) do
		local lineY = zero - index * step * scale
		UI.rectangle(left, lineY, plotWidth, 1, index == 0 and COLORS.soft or COLORS.line, index == 0 and 150 or 110)
		UI.text(getShort(math.abs(index * step)), x + 8, lineY - 10, 50, 20, COLORS.soft, 9, "right")
	end

	local slot = plotWidth / Bank.DAYS
	local cursorX = UI.getCursor()
	local isHovered = UI.area(left, top - 8, plotWidth, plotHeight + 16, function() end)
	local hovered = isHovered and math.max(1, math.min(Bank.DAYS, math.floor((cursorX - left) / slot) + 1))
	if hovered then
		UI.rectangle(left + (hovered - 1) * slot, top - 6, slot, plotHeight + 12, COLORS.hover)
	end
	for index, day in ipairs(days) do
		local barX, barWidth = left + (index - 0.5) * slot - 5, 10
		if day[1] > 0 then
			UI.rectangle(barX, zero - math.max(2, day[1] * scale), barWidth, math.max(2, day[1] * scale), COLORS.moneyIn)
		end
		if day[2] > 0 then
			UI.rectangle(barX, zero + 1, barWidth, math.max(2, day[2] * scale), COLORS.moneyOut)
		end
	end
	local now = getRealTime().timestamp
	for index = Bank.DAYS, 1, -7 do
		local text = index == Bank.DAYS and "Today" or Bank.getDate(now - (Bank.DAYS - index) * 86400, true)
		UI.text(text, left + (index - 0.5) * slot - 40, y + height - 30, 80, 20, COLORS.soft, 9, "center")
	end

	if hovered then
		local day = days[hovered]
		local boxX = math.min(left + hovered * slot + 8, x + width - 178)
		if boxX < left + hovered * slot then
			boxX = left + (hovered - 1) * slot - 178
		end
		UI.box(boxX - 1, top - 3, 172, 82, COLORS.line, 255, 9)
		UI.box(boxX, top - 2, 170, 80, COLORS.side, 255, 8)
		UI.text(Bank.getDate(now - (Bank.DAYS - hovered) * 86400, true), boxX + 12, top + 4, 146, 22, COLORS.soft, 10)
		for side = 1, 2 do
			UI.box(boxX + 12, top + 10 + side * 21, 10, 10, side == 1 and COLORS.moneyIn or COLORS.moneyOut, 255, 3)
			UI.text((side == 1 and "In  " or "Out  ") .. Bank.format(day[side]), boxX + 30, top + 4 + side * 21, 134, 22, COLORS.text, 10)
		end
	end
end

local function drawCategories(x, y, width, height)
	Bank.drawPanel(x, y, width, height, isSpent and "Where it went" or "Where it came from")
	local chip = x + width - 116
	chip = chip + UI.chip("Out", chip, y + 13, 26, isSpent, function() isSpent = true end) + 6
	UI.chip("In", chip, y + 13, 26, not isSpent, function() isSpent = false end)
	local list = overview and categories[isSpent]
	if not list then
		return
	elseif #list == 0 then
		return Bank.drawEmpty("Nothing yet", x, y, width, height)
	end
	for index, item in ipairs(list) do
		local top = y + 50 + (index - 1) * 39
		UI.text(item[1], x + 20, top, width - 150, 22, COLORS.text, 10)
		UI.text(Bank.format(item[2]), x + width - 150, top, 130, 22, COLORS.soft, 10, "right")
		UI.rectangle(x + 20, top + 24, width - 40, 6, COLORS.row)
		UI.rectangle(x + 20, top + 24, math.max(3, (width - 40) * item[2] / math.max(1, list[1][2], list[#list][2])), 6, isSpent and COLORS.moneyOut or COLORS.moneyIn)
	end
end

local function drawMoney(area)
	local card, name = Bank.getInfo().card, Bank.getAccountName()
	if Bank.isFaction() then
		UI.box(area.x, area.y, 300, 187, COLORS.panel, 255, 14)
		UI.icon(ICONS.bank, area.x + 24, area.y + 22, 44, COLORS.accent)
		UI.lines(name, area.x + 24, area.y + 100, 256, 2, COLORS.text, 13)
		UI.text("Account of a faction", area.x + 24, area.y + 150, 250, 24, COLORS.soft, 10)
	elseif card then
		Bank.drawCard(area.x, area.y, 300, card.kind, name, card.number, card.isLocked)
	else
		UI.box(area.x, area.y, 300, 187, COLORS.line, 255, 14)
		UI.box(area.x + 1.5, area.y + 1.5, 297, 184, COLORS.background, 255, 13)
		UI.icon(ICONS.card, area.x + 128, area.y + 46, 44, COLORS.soft)
		UI.text("You have no bank card yet", area.x, area.y + 98, 300, 26, COLORS.text, 11, "center")
		UI.text(Bank.isAt("counter") and "Click here to get one" or "You get one at the counter", area.x, area.y + 122, 300, 24, COLORS.soft, 10, "center")
	end
	if not Bank.isFaction() then
		UI.area(area.x, area.y, 300, 187, function() Bank.show("cards") end)
	end

	local x = area.x + 334
	UI.text("On the account", x, area.y + 4, 400, 24, COLORS.soft, 11)
	UI.text(Bank.format(Bank.getMoney()), x, area.y + 28, area.width - 380, 54, COLORS.text, 28)
	UI.text("In your hand: " .. Bank.format(Bank.getCash()), x, area.y + 82, 400, 24, COLORS.soft, 11)
	local buttonX = x
	if Bank.isAt("counter") then
		UI.button("Take out", buttonX, area.y + 138, 130, 46, function() Bank.show("cash", "out") end)
		UI.button("Pay in", buttonX + 142, area.y + 138, 130, 46, function() Bank.show("cash", "in") end)
		buttonX = buttonX + 284
	end
	UI.button("Send money", buttonX, area.y + 138, 160, 46, function() Bank.show("send") end, "accent")
	if Bank.isAt("online") then
		UI.button("Ask for money", buttonX + 172, area.y + 138, 160, 46, function() Bank.show("send", { isAsking = true }) end)
	end
end

local function drawNext(x, y, width, height)
	Bank.drawPanel(x, y, width, height, "Coming up")
	if not overview then
		return
	end
	local top = y + 50
	if overview.requests > 0 then
		local text = overview.requests == 1 and "Somebody asks for money" or overview.requests .. " people ask for money"
		UI.text(text, x + 20, top, width - 40, 24, COLORS.text, 11)
		UI.button("Look at it", x + 20, top + 30, width - 40, 38, function() Bank.show("requests") end, "accent")
		top = top + 86
	end
	if overview.order then
		UI.text(Bank.format(overview.order.amount) .. " to " .. overview.order.name, x + 20, top, width - 40, 24, COLORS.text, 11)
		UI.text("Standing order, " .. Bank.getDate(overview.order.next), x + 20, top + 24, width - 40, 22, COLORS.soft, 10)
	elseif overview.requests == 0 then
		Bank.drawEmpty("Nothing is waiting", x, y, width, height)
	end
end

Bank.addPage("home", {
	name = "Overview", icon = ICONS.home,
	isAllowed = function() return not Bank.isAt("atm") end,
	open = function()
		overview = nil
		load()
	end,
	reload = load,
	draw = function(area)
		drawMoney(area)
		local top, rest = area.y + 208, area.width - 576
		local bottom = top + 266
		local height = area.y + area.height - bottom
		drawCategories(area.x + 576, top, rest, 252)
		Bank.drawPanel(area.x, bottom, 562, height, "Last bookings")
		if overview then
			if #overview.last == 0 then
				Bank.drawEmpty("No bookings yet", area.x, bottom, 562, height)
			end
			for index = 1, math.min(4, #overview.last) do
				Bank.drawBooking(overview.last[index], area.x + 20, bottom + 42 + (index - 1) * 46, 522, 46)
			end
		end
		drawNext(area.x + 576, bottom, rest, height)
		drawChart(area.x, top, 562, 252) -- last, because the hint at the cursor can lie on top of others
	end,
})
