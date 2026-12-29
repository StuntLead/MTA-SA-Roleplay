-- Taking money out and paying it in, at the counter and at ATMs

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local QUICK = { 500, 1000, 5000, 10000, 50000 }

local isBusy

local function getMaximum(isOut)
	if not isOut then
		return Bank.getCash()
	end
	local card = Bank.getInfo().card
	local money = Bank.getMoney()
	if Bank.isAt("atm") then
		money = math.min(money - Bank.ATM_FEE, card and card.left or money)
	end
	return math.max(0, money)
end

local function run(isOut)
	local id = isOut and "page:out" or "page:in"
	local amount = Bank.readAmount(UI.getFieldText(id))
	if isBusy then
		return
	elseif not amount then
		return Bank.notify("Type an amount, for example 5000 or 5k.", true)
	end
	isBusy = true
	Bank.send(isOut and "cash.out" or "cash.in", { amount = amount }, isOut and Bank.format(amount) .. " is in your hand now." or Bank.format(amount) .. " is on the account now.", function(result)
		isBusy = false
		if result then
			UI.setFieldText(id, "")
		end
	end)
end

local function drawSide(isOut, x, y, width, height, isFocused)
	Bank.drawPanel(x, y, width, height)
	local id = isOut and "page:out" or "page:in"
	UI.text(isOut and "Take out" or "Pay in", x + 24, y + 18, width - 48, 32, COLORS.text, 15)
	UI.text(isOut and "From the account into your hand" or "From your hand to the account", x + 24, y + 48, width - 48, 24, COLORS.soft, 10)
	local text = UI.field(id, x + 24, y + 92, width - 48, 50, { placeholder = "Amount", length = 14, isFocused = isFocused, hint = "$" })
	local maximum = getMaximum(isOut)
	local chipX, chipY = x + 24, y + 158
	for index = 1, #QUICK + 1 do
		local amount = QUICK[index] or maximum
		local label = QUICK[index] and Bank.format(amount) or "All"
		local chipWidth = UI.getTextWidth(label, 10) + 26
		if chipX + chipWidth > x + width - 24 then
			chipX, chipY = x + 24, chipY + 42
		end
		UI.chip(label, chipX, chipY, 32, false, function()
			UI.setFieldText(id, ("%.0f"):format(amount))
		end)
		chipX = chipX + chipWidth + 8
	end
	local amount = Bank.readAmount(text)
	UI.text((isOut and "You can take " or "You have ") .. Bank.format(maximum) .. (isOut and "" or " in your hand"), x + 24, y + height - 122, width - 48, 24, amount and amount > maximum and COLORS.danger or COLORS.soft, 10)
	UI.button((isOut and "Take out" or "Pay in") .. (amount and " " .. Bank.format(amount) or ""), x + 24, y + height - 84, width - 48, 54, function() run(isOut) end, "accent", not amount or amount > maximum or isBusy)
end

Bank.addPage("cash", {
	name = "Cash", icon = ICONS.cash,
	isAllowed = function() return not Bank.isAt("online") end,
	open = function()
		isBusy = false
	end,
	draw = function(area)
		local info = Bank.getInfo()
		Bank.drawTitle(area, "Cash", Bank.format(Bank.getMoney()) .. " on the account of " .. Bank.getAccountName())
		local top, width = area.y + 74, (area.width - 20) / 2
		drawSide(true, area.x, top, width, 390, true)
		if info.canPayIn == false then
			Bank.drawPanel(area.x + width + 20, top, width, 390)
			UI.icon(ICONS.bank, area.x + width * 1.5 - 4, top + 122, 48, COLORS.soft)
			UI.text("This ATM only gives money", area.x + width + 20, top + 186, width, 28, COLORS.text, 12, "center")
			UI.text("Go to the counter of the bank to pay in.", area.x + width + 20, top + 214, width, 24, COLORS.soft, 10, "center")
		else
			drawSide(false, area.x + width + 20, top, width, 390)
		end
		if info.place == "atm" then
			local card = info.card
			local limit = card and Bank.CARDS[card.kind].limit or 0
			UI.text(limit > 0 and ("%s is left on this card. Its limit is %s in %d hours."):format(Bank.format(card.left or limit), Bank.format(limit), Bank.LIMIT_HOURS) or "This card has no limit.",
				area.x, top + 408, area.width, 26, COLORS.soft, 11)
			UI.text("Taking money out here costs " .. Bank.format(Bank.ATM_FEE) .. ". At the counter it is free.", area.x, top + 434, area.width, 26, COLORS.soft, 11)
		end
	end,
	key = function(key)
		if key == "enter" then
			if UI.isFieldFocused("page:out") then
				run(true)
			elseif UI.isFieldFocused("page:in") then
				run(false)
			end
		end
	end,
})
