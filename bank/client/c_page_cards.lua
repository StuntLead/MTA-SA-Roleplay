-- The bank card: the three kinds, a new one, locking it and its PIN

local COLORS, ICONS = UI.COLORS, Bank.ICONS

local function getOwnName()
	return tostring(getPlayerName(localPlayer)):gsub("_", " ")
end

local function describe(product)
	return product.limit > 0 and ("%s in %d hours"):format(Bank.format(product.limit), Bank.LIMIT_HOURS) or "No limit"
end

local function orderCard(kind)
	local card, product = Bank.getInfo().card, Bank.CARDS[kind]
	local price = card and card.kind == kind and Bank.COPY_PRICE or product.price
	Bank.openDialog({
		title = (card and card.kind == kind and "A new " or "The ") .. product.name:lower() .. " card",
		text = (price > 0 and "It costs " .. Bank.format(price) .. ". " or "It's free. ") .. (card and "Your old card stops working. " or "") .. "Choose the PIN for ATMs, fuel stations and shops.",
		button = price > 0 and "Pay " .. Bank.format(price) or "Get the card", label = "PIN with 4 digits", placeholder = "Not 0000", length = 4,
		run = function(pin) Bank.send("card.new", { kind = kind, pin = pin }, "Here is your new card.") end,
	})
end

local function changePin()
	Bank.openDialog({
		title = "Change the PIN", text = "Don't tell it to anybody. Whoever has your card and the PIN can take your money.", button = "Save", label = "New PIN with 4 digits", placeholder = "Not 0000", length = 4,
		run = function(pin) Bank.send("card.pin", { pin = pin }, "The new PIN is saved.") end,
	})
end

local function drawOwn(area, card, name)
	Bank.drawCard(area.x, area.y + 74, 380, card.kind, name, card.number, card.isLocked)
	local x, y, width = area.x + 412, area.y + 74, area.width - 412
	UI.text(Bank.CARDS[card.kind].name .. " card", x, y, width, 34, COLORS.text, 16)
	UI.text("Limit at ATMs: " .. describe(Bank.CARDS[card.kind]), x, y + 38, width, 26, COLORS.soft, 11)
	UI.text(card.left and "Left now: " .. Bank.format(card.left) or "You can take out as much as you want.", x, y + 64, width, 26, COLORS.soft, 11)
	if card.isDefaultPin then
		UI.text("Your PIN is 0000. Please change it.", x, y + 92, width, 26, COLORS.danger, 11)
	elseif card.isLocked then
		UI.text("Nobody can use this card until you unlock it.", x, y + 92, width, 26, COLORS.danger, 11)
	end
	local buttonX = x
	if not Bank.isAt("online") then
		UI.button("Change PIN", buttonX, y + 134, 140, 44, changePin)
		buttonX = buttonX + 152
	end
	if not Bank.isAt("atm") then
		UI.button(card.isLocked and "Unlock" or "Lock", buttonX, y + 134, 120, 44, function()
			Bank.send("card.lock", { isLocked = not card.isLocked }, card.isLocked and "The card works again." or "The card is locked.")
		end, card.isLocked and "accent" or nil)
		buttonX = buttonX + 132
	end
	if Bank.isAt("counter") then
		UI.button("Give it back", buttonX, y + 134, 140, 44, function()
			Bank.openDialog({
				title = "Give the card back?", text = "The card stops working and you can't use ATMs any more. Your money stays on the account.", button = "Give it back", style = "warn",
				run = function() Bank.send("card.cancel", nil, "The bank took your card back.") end,
			})
		end, "danger")
	end
	UI.text(Bank.isAt("online") and "Lost your card? Lock it here at once. A new one is at the counter." or Bank.isAt("counter") and "Lost your card? Get a new one below, the old one stops working." or "", x, y + 190, width, 26, COLORS.soft, 10)
end

local function drawProduct(kind, x, y, width)
	local product, card = Bank.CARDS[kind], Bank.getInfo().card
	local isOwn = card and card.kind == kind
	Bank.drawPanel(x, y, width, 300)
	if isOwn then
		UI.box(x, y, width, 4, COLORS.accent, 255, 2)
	end
	Bank.drawCard(x + (width - 190) / 2, y + 22, 190, kind, "")
	UI.text(product.name, x, y + 150, width, 28, COLORS.text, 13, "center")
	UI.text(describe(product), x, y + 178, width, 22, COLORS.soft, 10, "center")
	local isRich = Bank.getMoney() + (Bank.getInfo().savings or 0) >= Bank.WEALTH
	local text = product.price > 0 and Bank.format(product.price) or "Free from " .. Bank.format(Bank.WEALTH) .. " on"
	UI.text(isOwn and "This is your card" or text, x, y + 200, width, 22, isOwn and COLORS.accent or COLORS.soft, 10, "center")
	if Bank.isAt("counter") then
		UI.button(isOwn and "New one, " .. Bank.format(Bank.COPY_PRICE) or "Get this card", x + 20, y + 240, width - 40, 42, function() orderCard(kind) end, not isOwn and "accent" or nil, kind == Bank.BLACK and not isRich)
	else
		UI.text("At the counter of the bank", x, y + 246, width, 26, COLORS.soft, 10, "center")
	end
end

Bank.addPage("cards", {
	name = "Card", icon = ICONS.card,
	isAllowed = function() return not Bank.isFaction() end,
	open = function() end,
	draw = function(area)
		local card = Bank.getInfo().card
		Bank.drawTitle(area, "Bank card", "For ATMs, fuel stations and shops.")
		if card then
			drawOwn(area, card, Bank.isAt("atm") and Bank.getAccountName() or getOwnName())
		else
			UI.icon(ICONS.card, area.x + area.width / 2 - 30, area.y + 130, 60, COLORS.soft)
			UI.text("You have no bank card yet.", area.x, area.y + 204, area.width, 30, COLORS.text, 13, "center")
			UI.text("With a card you get money at every ATM in the city.", area.x, area.y + 234, area.width, 26, COLORS.soft, 11, "center")
		end
		if not Bank.isAt("atm") then
			local width = (area.width - 40) / 3
			for kind = 1, #Bank.CARDS do
				drawProduct(kind, area.x + (kind - 1) * (width + 20), area.y + area.height - 316, width)
			end
		end
	end,
})
