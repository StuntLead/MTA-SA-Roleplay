--[[
	The deposit box: renting one, and moving things in and out of it.

	The box is only open at the table in the vault. There the page has two sides, the bag and the box. Things are dragged from
	one side to the other, or go there with a click.
]]

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local CELL, GAP, COLUMNS, ROWS = 74, 8, 5, 6
local CLICK_DISTANCE = 8
local REFRESH = 400

local data -- what the server sent: { id, size, paidUntil, isLate, isInVault, weight, count, items }
local isLoaded, isBusy = false, false
local bag, bagTick = {}, 0
local held -- while something is dragged: { item, slot, isIn, x, y, startX, startY, isHeld }
local hovered -- { item, x, y }

local function load()
	Bank.ask("box", nil, function(result, problem)
		data, isLoaded = result or data, true
		if problem then
			Bank.notify(problem, true)
		end
	end)
end

local function update(result)
	isBusy = false
	if result then
		data = result
	end
end

---- Renting

local function rent(size)
	local product, own = Bank.BOXES[size], data.size and Bank.BOXES[data.size]
	Bank.openDialog({
		title = own and "Change to the " .. product.name:lower() .. " box?" or "Rent the " .. product.name:lower() .. " box?", button = own and "Change it" or "Pay " .. Bank.format(product.price),
		text = ("It holds %d kg and costs %s each week. %s"):format(product.weight, Bank.format(product.price), own and (product.price > own.price and "You pay the difference for the weeks that are already paid." or "Your things stay inside.")
			or "The bank takes the rent from your account."),
		run = function() Bank.send("box.rent", { size = size }, own and "Your things are in the new box." or "Here is your box. It's in the vault, behind the round door.", update) end,
	})
end

local function pay()
	Bank.openDialog({
		title = "Pay one week", text = ("One week costs %s."):format(Bank.format(Bank.BOXES[data.size].price)), button = "Pay",
		run = function() Bank.send("box.pay", nil, "Paid. Thank you!", update) end,
	})
end

local function leave()
	Bank.openDialog({
		title = "Give the box back?", text = "It has to be empty. Weeks that you have already paid are not paid back.", button = "Give it back", style = "warn",
		run = function() Bank.send("box.leave", nil, "The box is free again.", update) end,
	})
end

local function drawProducts(x, y, width)
	local each = (width - 40) / 3
	for size, product in ipairs(Bank.BOXES) do
		local left = x + (size - 1) * (each + 20)
		local isOwn = data.size == size
		Bank.drawPanel(left, y, each, 252)
		if isOwn then
			UI.box(left, y, each, 4, COLORS.accent, 255, 2)
		end
		local boxSize = 44 + size * 14
		UI.box(left + each / 2 - 50, y + 18, 100, 100, COLORS.row, 255, 12)
		UI.icon(ICONS.vault, left + each / 2 - boxSize / 2, y + 68 - boxSize / 2, boxSize, isOwn and COLORS.accent or COLORS.soft)
		UI.text(product.name .. " box", left, y + 126, each, 28, COLORS.text, 13, "center")
		UI.text(("%d kg, %s a week"):format(product.weight, Bank.format(product.price)), left, y + 154, each, 24, COLORS.soft, 10, "center")
		UI.button(isOwn and "This is yours" or data.size and "Change to this" or "Rent it", left + 20, y + 194, each - 40, 42, function() rent(size) end, not data.size and "accent" or nil, isOwn or data.isLate)
	end
end

local function drawContract(area)
	local y = area.y + 74
	if data.id then
		Bank.drawPanel(area.x, y, area.width, 176)
		UI.box(area.x + 24, y + 24, 70, 70, COLORS.accent, 45, 14)
		UI.icon(ICONS.vault, area.x + 38, y + 38, 42, COLORS.accent)
		UI.text("Box " .. data.id, area.x + 114, y + 22, 300, 34, COLORS.text, 17)
		UI.text(data.count == 0 and "It is empty." or ("%d things inside, %.1f of %d kg"):format(data.count, data.weight, Bank.BOXES[data.size].weight), area.x + 114, y + 56, 400, 24, COLORS.soft, 11)
		UI.text(data.isLate and "The rent isn't paid. The box is closed until you pay, nothing is lost." or "Paid until " .. Bank.getDate(data.paidUntil), area.x + 114, y + 80, 560, 24, data.isLate and COLORS.danger or COLORS.soft, 11)
		UI.button("Pay one week", area.x + 24, y + 116, 170, 42, pay, data.isLate and "accent" or nil)
		UI.button("Give it back", area.x + 206, y + 116, 150, 42, leave, "danger")
		if not data.isInVault then
			UI.text("To open it, go through the round door to the table.", area.x + 380, y + 116, area.width - 400, 42, COLORS.accent, 11, "right")
		end
		y = y + 196
	else
		UI.text("Nobody can rob a deposit box, not even when the bank is robbed.", area.x, y, area.width, 28, COLORS.text, 12)
		UI.text("You pay each week. If you forget it, the box stays closed until you pay. Nothing inside is lost.", area.x, y + 28, area.width, 26, COLORS.soft, 11)
		y = y + 76
	end
	drawProducts(area.x, y, area.width)
end

---- Moving things

local function getBag()
	if getTickCount() - bagTick > REFRESH then
		bagTick = getTickCount()
		bag = {}
		for slot, item in ipairs(exports["item-system"]:getItems(localPlayer) or {}) do
			bag[slot] = { item[1], item[2], item[5] }
		end
	end
	return bag
end

local function moveItem(slot, item, isIn)
	if isBusy then
		return
	end
	isBusy, bagTick = true, 0
	Bank.send("box.move", { slot = slot, item = item[1], value = item[2], isIn = isIn }, nil, update)
end

local function drawPicture(item, x, y, alpha)
	UI.image(exports["item-system"]:getImage(item[1], item[2]), x + 11, y + 11, CELL - 22, CELL - 22, 0, nil, alpha)
end

local function drawSide(title, note, items, isIn, x, y, width, height)
	local left, top = x + 16, y + 58
	local cursorX, cursorY = UI.getCursor()
	local isTarget = held and held.isIn ~= isIn and cursorX >= x and cursorX < x + width and cursorY >= y and cursorY < y + height
	if isTarget then
		UI.box(x - 2, y - 2, width + 4, height + 4, COLORS.accent, 255, 13)
	end
	Bank.drawPanel(x, y, width, height)
	UI.text(title, x + 18, y + 12, 200, 30, COLORS.text, 13)
	UI.text(note, x + 18, y + 12, width - 36, 30, COLORS.soft, 10, "right")
	if #items == 0 then
		Bank.drawEmpty("Nothing here", x, y, width, height)
	end
	UI.list(isIn and "bag" or "box", left, top, width - 26, ROWS * (CELL + GAP), CELL + GAP, math.ceil(#items / COLUMNS), function(row, rowX, rowY)
		for column = 1, COLUMNS do
			local slot = (row - 1) * COLUMNS + column
			local item = items[slot]
			if item then
				local cellX = rowX + (column - 1) * (CELL + GAP)
				local isHeld = held and held.isIn == isIn and held.slot == slot
				local isHovered = UI.area(cellX, rowY, CELL, CELL, function(clickX, clickY)
					held = { item = item, slot = slot, isIn = isIn, x = clickX, y = clickY, startX = clickX, startY = clickY, isHeld = true }
					UI.drag(function(dragX, dragY)
						if held then
							held.x, held.y, held.isHeld = dragX, dragY, true
						end
					end)
				end)
				UI.box(cellX, rowY, CELL, CELL, isHovered and COLORS.hover or COLORS.row, isHeld and 110 or 255, 10)
				drawPicture(item, cellX, rowY, isHeld and 70 or 255)
				if isHovered and not held then
					hovered = { item = item, x = cellX + CELL / 2, y = rowY }
				end
			end
		end
	end)
end

local function drawName()
	if not hovered then
		return
	end
	local item = hovered.item
	local name = tostring(exports["item-system"]:getItemName(item[1], item[2], item[3]) or "?")
	local width = math.min(340, UI.getTextWidth(name, 11) + 28)
	UI.rectangle(hovered.x - width / 2, hovered.y - 34, width, 30, COLORS.side, 245)
	UI.text(name, hovered.x - width / 2 + 14, hovered.y - 34, width - 24, 30, COLORS.text, 11)
end

-- The button is up again when nothing has moved "held" since the last frame.
local function drawHeld(boxX)
	if not held then
		return
	elseif held.isHeld then
		held.isHeld = false
		return drawPicture(held.item, held.x - CELL / 2, held.y - CELL / 2, 255)
	end
	local thing = held
	held = nil
	local isClick = math.abs(thing.x - thing.startX) + math.abs(thing.y - thing.startY) < CLICK_DISTANCE
	if isClick or (thing.x >= boxX) == thing.isIn then
		moveItem(thing.slot, thing.item, thing.isIn)
	end
end

local function drawOpen(area)
	local width, height = (area.width - 20) / 2, 584
	local y = area.y + 74
	local boxX = area.x + width + 20
	hovered = nil
	local weight = tonumber(exports["item-system"]:getCarriedWeight(localPlayer)) or 0
	local maximum = tonumber(exports["item-system"]:getMaxWeight(localPlayer)) or 0
	drawSide("In your bag", ("%.1f of %d kg"):format(weight, maximum), getBag(), true, area.x, y, width, height)
	drawSide("In box " .. data.id, ("%.1f of %d kg"):format(data.weight, Bank.BOXES[data.size].weight), data.items, false, boxX, y, width, height)
	drawName()
	drawHeld(boxX - 10)
	UI.text("Drag things to the other side, or click them.", area.x, area.y + area.height - 38, area.width, 30, COLORS.soft, 11)
end

Bank.addPage("vault", {
	name = "Deposit box", icon = ICONS.vault,
	isAllowed = function() return not Bank.isFaction() and Bank.isAt("counter") end,
	open = function()
		data, isLoaded, isBusy, held, bagTick = nil, false, false, nil, 0
		load()
	end,
	draw = function(area)
		local isOpen = data and data.items
		Bank.drawTitle(area, "Deposit box", isOpen and "Paid until " .. Bank.getDate(data.paidUntil) or "Your own steel box in the vault.")
		if not data then
			return Bank.drawEmpty(isLoaded and "The bank has no box for this account." or "One moment...", area.x, area.y + 60, area.width, 300)
		end
		if isOpen then
			drawOpen(area)
		else
			drawContract(area)
		end
	end,
})
