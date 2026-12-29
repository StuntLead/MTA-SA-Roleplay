-- Loans: the credit score, a new loan, and the ones that aren't paid back yet

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local LEFT, TOP, HEIGHT, ROW = 272, 66, 392, 76
local SCORES = { { 480, "Low", COLORS.danger }, { 580, "Fair", COLORS.accent }, { 680, "Good", COLORS.good }, { 760, "Very good", COLORS.good }, { 9999, "Excellent", COLORS.good } }
local KINDS = {
	car = { ICONS.car, "The bank pays %d%% of the price when you \"pay by bank\" in a car shop." }, house = { ICONS.home, "The bank pays %d%% of the price when you buy a house via bank." },
	business = { ICONS.shop, "The bank pays %d%% of the price when you buy a business via bank." }, cash = { ICONS.cash, "The money is on your account at once." },
}
-- a part of a round: 240 degrees, open at the bottom
local ARC_X, ARC_Y, ARC_RADIUS, ARC_START, ARC_SIZE = 12, 13, 10, 150, 240

local data -- { score, reasons, loans }
local kind, weeks

local function load()
	Bank.ask("loans", nil, function(result, problem)
		data = result or data
		if problem then
			Bank.notify(problem, true)
		end
	end)
end

local function choose(newKind)
	kind, weeks = newKind, newKind.weeks[2]
	UI.setFieldText("page:amount", "")
end

---- The score

local function getArc(progress)
	local from, to = math.rad(ARC_START), math.rad(ARC_START + ARC_SIZE * progress)
	return ("M%.3f %.3fA%d %d 0 %d 1 %.3f %.3f"):format(ARC_X + ARC_RADIUS * math.cos(from), ARC_Y + ARC_RADIUS * math.sin(from), ARC_RADIUS, ARC_RADIUS, ARC_SIZE * progress > 180 and 1 or 0,
		ARC_X + ARC_RADIUS * math.cos(to), ARC_Y + ARC_RADIUS * math.sin(to))
end

local function drawScore(x, y)
	Bank.drawPanel(x, y, LEFT, HEIGHT, "Your credit score")
	local size = 168
	local left, top = x + (LEFT - size) / 2, y + 40
	local progress = math.max(0.01, (data.score - Bank.SCORE_MIN) / (Bank.SCORE_MAX - Bank.SCORE_MIN))
	local name, color
	for _, entry in ipairs(SCORES) do
		if data.score < entry[1] then
			name, color = entry[2], entry[3]
			break
		end
	end
	UI.icon(getArc(1), left, top, size, COLORS.line)
	UI.icon(getArc(progress), left, top, size, color)
	UI.text(data.score, left, top + 58, size, 46, COLORS.text, 26, "center")
	UI.text(name, left, top + 100, size, 26, color, 12, "center")
	local rowY = top + size + 6
	for _, reason in ipairs(data.reasons) do
		local points = reason[2]
		UI.text(reason[1], x + 20, rowY, LEFT - 90, 24, COLORS.soft, 10)
		UI.text(points > 0 and "+" .. points or points, x + LEFT - 80, rowY, 60, 24, points > 0 and COLORS.text or points < 0 and COLORS.danger or COLORS.disabled, 10, "right")
		rowY = rowY + 24
	end
end

---- A new loan

local function take()
	local amount = Bank.readAmount(UI.getFieldText("page:amount"))
	if not amount then
		return Bank.notify("Type how much you need, for example 50k.", true)
	end
	local rate, total, payment = Bank.getLoanTerms(kind, data.score, amount, weeks)
	local wanted, wantedWeeks = kind, weeks
	Bank.openDialog({
		title = wanted.name .. " loan of " .. Bank.format(amount), button = "Sign", style = "accent",
		text = ("You pay %s each week, %d times, together %s (%.2f%% each week).\n%s\nIf you don't pay, the bank warns you two times. %s"):format(Bank.format(payment), wantedWeeks, Bank.format(total), rate,
			wanted.share and ("Buy something in the next %d days. If it costs less, the loan gets smaller too."):format(Bank.PROMISE_DAYS) or "The money is on your account at once.",
			wanted.share and "Then it takes back what you bought." or "Then it takes the money from your account."),
		run = function()
			Bank.send("loan.take", { kind = wanted.id, amount = amount, weeks = wantedWeeks }, wanted.share and "The bank promises you " .. Bank.format(amount) .. "." or Bank.format(amount) .. " is on your account.", load)
		end,
	})
end

local function drawSlider(x, y, width, limit, amount)
	local progress = math.max(0, math.min(1, (amount or 0) / limit))
	local isHovered = UI.area(x - 8, y - 6, width + 16, 32, function()
		UI.drag(function(cursorX)
			local value = math.max(1000, math.floor(math.max(0, math.min(1, (cursorX - x) / width)) * limit / 1000 + 0.5) * 1000)
			UI.setFieldText("page:amount", ("%.0f"):format(math.min(limit, value)))
		end)
	end)
	UI.box(x, y + 7, width, 6, COLORS.line, 255, 3)
	UI.rectangle(x, y + 7, width * progress, 6, COLORS.accent)
	UI.box(x + width * progress - 10, y, 20, 20, isHovered and COLORS.text or COLORS.accent, 255, 10)
end

local function drawNew(x, y, width)
	Bank.drawPanel(x, y, width, HEIGHT)
	local each = (width - 40 - 30) / 4
	for index, entry in ipairs(Bank.LOANS) do
		local left = x + 20 + (index - 1) * (each + 10)
		local isMarked = entry == kind
		local isHovered = UI.area(left, y + 18, each, 66, function() choose(entry) end)
		UI.box(left, y + 18, each, 66, isMarked and COLORS.accent or isHovered and COLORS.hover or COLORS.row, 255, 10)
		UI.icon(KINDS[entry.id][1], left + each / 2 - 12, y + 25, 24, isMarked and COLORS.onAccent or COLORS.soft)
		UI.text(entry.name, left, y + 52, each, 24, isMarked and COLORS.onAccent or COLORS.text, 11, "center")
	end
	local left, inner = x + 24, width - 48
	local text = KINDS[kind.id][2]
	UI.text(kind.share and text:format(kind.share * 100) or text, left, y + 94, inner, 26, COLORS.soft, 10)

	local limit = Bank.getLoanLimit(kind, data.score)
	if limit == 0 then
		UI.icon(ICONS.lock, x + width / 2 - 18, y + 180, 36, COLORS.soft)
		UI.text(("This loan needs a credit score of %d. You have %d."):format(kind.score, data.score), x, y + 226, width, 28, COLORS.text, 12, "center")
		return UI.text("Pay on time, save money and spend more time in the city.", x, y + 254, width, 24, COLORS.soft, 10, "center")
	end
	local typed = UI.field("page:amount", left, y + 128, 220, 48, { placeholder = "How much?", length = 14, hint = "$" })
	local amount = Bank.readAmount(typed)
	local isTooMuch = amount and amount > limit
	drawSlider(left + 248, y + 142, inner - 256, limit, amount)
	UI.text("Up to " .. Bank.format(limit), left, y + 180, inner, 24, isTooMuch and COLORS.danger or COLORS.soft, 10)

	UI.text("Pay it back in", left, y + 214, 120, 32, COLORS.soft, 11)
	local chipX = left + 120
	for _, count in ipairs(kind.weeks) do
		chipX = chipX + UI.chip(count .. " weeks", chipX, y + 214, 32, weeks == count, function() weeks = count end) + 8
	end

	local rate, total, payment = Bank.getLoanTerms(kind, data.score, amount or 0, weeks)
	local third = inner / 3
	for index, entry in ipairs({ { "Each week", Bank.format(payment) }, { "Interest each week", ("%.2f%%"):format(rate) }, { "All together", Bank.format(total) } }) do
		UI.text(entry[1], left + (index - 1) * third, y + 262, third - 10, 22, COLORS.soft, 10)
		UI.text(entry[2], left + (index - 1) * third, y + 282, third - 10, 32, COLORS.text, 15)
	end
	local hasOne = false
	for _, loan in ipairs(data.loans) do
		hasOne = hasOne or loan.kind == kind.id
	end
	if hasOne then
		UI.text(("You have a %s loan already. Pay it back first."):format(kind.name:lower()), left, y + HEIGHT - 60, inner, 44, COLORS.soft, 11)
	elseif not Bank.isAt("counter") then
		UI.text("Come to the bank in Rodeo to sign it.", left, y + HEIGHT - 60, inner, 44, COLORS.soft, 11)
	else
		UI.button("Get this loan", left, y + HEIGHT - 64, 200, 46, take, "accent", not amount or isTooMuch)
		UI.lines(("If you don't pay, you get two warnings. Then the bank %s."):format(kind.share and "takes back what you bought" or "takes the money from your account"), left + 220, y + HEIGHT - 61, inner - 220, 2, COLORS.soft, 10)
	end
end

---- The own ones

local function pay(loan, isAll)
	local amount = isAll and loan.payoff or loan.payment
	Bank.openDialog({
		title = isAll and "Pay everything back" or "Pay one week", button = "Pay " .. Bank.format(amount),
		text = isAll and ("Then this loan is over. You save %s of interest, because you pay early."):format(Bank.format(loan.remaining - loan.payoff)) or ("%s of %s is left afterwards."):format(Bank.format(loan.remaining - amount), Bank.format(loan.total)),
		run = function() Bank.send("loan.pay", { id = loan.id, isAll = isAll }, isAll and "Paid back. Thank you!" or "Paid. Thank you!", load) end,
	})
end

local function cancel(loan)
	Bank.openDialog({
		title = "Don't need it any more?", text = "The bank forgets its promise. It costs nothing.", button = "End it", style = "warn",
		run = function() Bank.send("loan.cancel", { id = loan.id }, "The promise is over.", load) end,
	})
end

local function drawLoan(loan, x, y, width)
	local product = Bank.getLoanKind(loan.kind)
	local isLate = loan.warnings > 0 or loan.state == "bad"
	Bank.drawPanel(x, y, width, ROW - 8)
	UI.box(x + 16, y + 13, 42, 42, isLate and COLORS.danger or COLORS.accent, 45, 21)
	UI.icon(KINDS[loan.kind][1], x + 26, y + 23, 22, isLate and COLORS.danger or COLORS.accent)
	UI.text(product.name .. " loan" .. (loan.name ~= "" and ", " .. loan.name or ""), x + 72, y + 10, 330, 26, COLORS.text, 12)
	if loan.state == "promise" then
		UI.text(("The bank pays up to %s. Use it until %s."):format(Bank.format(loan.amount), Bank.getDate(loan.next)), x + 72, y + 34, width - 260, 24, COLORS.soft, 10)
		return UI.button("Cancel", x + width - 136, y + 13, 120, 42, function() cancel(loan) end)
	end
	local text = loan.state == "bad" and ("Up to %s is taken each day"):format(Bank.format(loan.payment)) or isLate and ("%s: pay %s until %s"):format(loan.warnings >= Bank.WARNINGS and "LAST WARNING" or "Warning", Bank.format(loan.payment), Bank.getDate(loan.next))
		or ("Next payment: %s on %s"):format(Bank.format(loan.payment), Bank.getDate(loan.next))
	UI.text(text, x + 72, y + 34, 330, 24, isLate and COLORS.danger or COLORS.soft, 10)
	local left, barWidth = x + 416, width - 416 - 268
	UI.text(Bank.format(loan.remaining) .. " left", left, y + 10, barWidth, 26, COLORS.text, 11)
	UI.box(left, y + 42, barWidth, 8, COLORS.line, 255, 4)
	UI.rectangle(left, y + 42, barWidth * (1 - loan.remaining / loan.total), 8, COLORS.good)
	UI.button("Pay a week", x + width - 252, y + 13, 122, 42, function() pay(loan, false) end, isLate and "accent" or nil)
	UI.button("Pay all", x + width - 122, y + 13, 106, 42, function() pay(loan, true) end)
end

Bank.addPage("loans", {
	name = "Loans", icon = ICONS.percent,
	isAllowed = function() return not Bank.isFaction() and not Bank.isAt("atm") end,
	open = function()
		data = nil
		choose(kind or Bank.LOANS[1])
		load()
	end,
	reload = load,
	draw = function(area)
		Bank.drawTitle(area, "Loans", "For a car, a house, a business, or just money.")
		if not data then
			return Bank.drawEmpty("One moment...", area.x, area.y + 60, area.width, 300)
		end
		drawScore(area.x, area.y + TOP)
		drawNew(area.x + LEFT + 18, area.y + TOP, area.width - LEFT - 18)
		local y = area.y + TOP + HEIGHT + 16
		for index, loan in ipairs(data.loans) do
			drawLoan(loan, area.x, y + (index - 1) * ROW, area.width)
		end
		if #data.loans == 0 then
			Bank.drawEmpty("You don't owe anything.", area.x, y, area.width, 120)
		end
	end,
})
