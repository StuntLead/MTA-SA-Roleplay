--[[
	The dealerships in the vehicle library: every car dealer with what it sells, and on the left the vehicles that nobody sells.
	A vehicle is dragged to a dealer, which then asks for the price, or back to the left. A click on one at a dealer changes its
	price. The one that is held or looked at turns in 3D: the picture is what the camera of the library sees behind this window.
]]

local UI, COLORS = LibraryUI, LibraryUI.COLORS
local MARGIN, TOP, GAP = 28, 92, 16
local LEFT = UI.width < 1500 and 320 or 380 -- the width of the list on the left
local ROW, HEAD = 50, 62
local SHOP_WIDTH, MAX_COLUMNS = 300, 4 -- a dealer is at least this wide
local FIELD = 42
local MOVE_START = 6 -- so far the cursor has to move until a click becomes dragging
local LOOK_TIME = 250 -- so long the cursor stays on a vehicle until it's shown
local FLASH_TIME, STATUS_TIME, SAVE_TIME = 1200, 7000, 10000
local CARD_WIDTH, CARD_HEIGHT = 240, 176
local NEW_STOCK, NEW_RATE = 5, 50 -- for a vehicle that had none
local PICTURE_WIDTH, PICTURE_SHAPE = 1280, 1.6 -- so wide for its height that no vehicle is cut off

local KINDS = { { "all", "All kinds" }, { "car", "Cars" }, { "motorcycle", "Motorcycles" }, { "bicycle", "Bicycles" }, { "boat", "Boats" }, { "aircraft", "Aircraft" }, { "other", "Trailers, trains" } }
local KIND_OF = {
	Automobile = "car", ["Monster Truck"] = "car", Quad = "car", Bike = "motorcycle", BMX = "bicycle", Boat = "boat", Plane = "aircraft", Helicopter = "aircraft",
}
local STEPS = { -10, -5, 5, 10 } -- percent

-- While the window is open: { free = the list on the left, sold = { [dealer] = list }, held, dialog, shown, undo, pending, ... }
local board
local picture

---- The vehicles

local function getShops()
	return VehicleLibrary.getShops()
end

-- What the server gets. Old entries of the library can have strange numbers.
local function getValues(entry)
	return {
		shop = getShops()[entry.shop] and entry.shop or 0, price = math.max(0, math.floor(entry.price)), stock = math.max(0, math.floor(entry.stock)),
		rate = math.max(0, math.min(100, math.floor(entry.rate))), isEnabled = entry.isEnabled,
	}
end

local function update()
	local words = split(board.search:lower(), " ") or {}
	board.free, board.sold = {}, {}
	for number in ipairs(getShops()) do
		board.sold[number] = {}
	end
	for _, entry in ipairs(VehicleLibrary.getEntries()) do
		if board.sold[entry.shop] then
			table.insert(board.sold[entry.shop], entry)
		end
		local isFound = (board.isAll or entry.shop == 0) and (board.kind == "all" or board.kind == (KIND_OF[getVehicleType(entry.model)] or "other"))
		for _, word in ipairs(words) do
			isFound = isFound and entry.found:find(word, 1, true) ~= nil
		end
		if isFound then
			table.insert(board.free, entry)
		end
	end
	table.sort(board.free, function(a, b)
		if a.name:lower() ~= b.name:lower() then
			return a.name:lower() < b.name:lower()
		end
		return a.id < b.id
	end)
	for _, list in ipairs(board.sold) do
		table.sort(list, function(a, b)
			if a.price ~= b.price then
				return a.price < b.price
			end
			return a.id < b.id
		end)
	end
	if board.dialog and not VehicleLibrary.getEntry(board.dialog.id) then
		board.dialog = nil
	end
end

local function say(text, color)
	board.status, board.statusColor, board.statusEnd = text, color or COLORS.soft, getTickCount() + STATUS_TIME
end

local function show(entry)
	board.shown = entry.id
	LibraryStudio.show(entry.model)
end

local function isSaving()
	return board.pending ~= nil and getTickCount() - board.pending.tick < SAVE_TIME
end

local function save(entry, values, isUndo)
	if isSaving() then
		return
	end
	board.pending = { tick = getTickCount(), old = getValues(entry), isUndo = isUndo }
	triggerServerEvent("vehlib:dealership:set", resourceRoot, entry.id, values)
end

local function takeOut(entry)
	local values = getValues(entry)
	values.shop = 0
	save(entry, values)
end

local function undo()
	local last = table.remove(board.undo)
	local entry = last and VehicleLibrary.getEntry(last.id)
	if entry then
		save(entry, last.values, true)
	end
end

local function hasPlaces(shop)
	return getShops()[shop] ~= nil and #getShops()[shop].spawnpoints > 0
end

addEvent("vehlib:dealership:done", true)
addEventHandler("vehlib:dealership:done", resourceRoot, function(id, values, text)
	if values then
		VehicleLibrary.changeEntry(id, values)
	end
	if not board then
		return
	end
	local pending = board.pending
	board.pending = nil
	UI.playSound(values and true or false)
	if values then
		if pending and not pending.isUndo then
			table.insert(board.undo, { id = id, values = pending.old })
		end
		board.needsRestart = board.needsRestart or hasPlaces(values.shop) or pending ~= nil and hasPlaces(pending.old.shop)
		board.flash = { id = id, tick = getTickCount() }
		board.dialog = nil
		say(text, COLORS.good)
	elseif board.dialog then
		board.dialog.error = text
	else
		say(text, COLORS.danger)
	end
end)

---- The price, the stock and the chance

-- shop: where the vehicle was dropped, or where it already is
local function openDialog(entry, shop)
	local isMoved = entry.shop ~= shop
	local price = entry.price > 0 and ("%.0f"):format(entry.price) or ""
	UI.removeFields("dealer:")
	board.dialog = {
		id = entry.id, shop = shop, isMoved = isMoved, price = price, hasChance = hasPlaces(shop),
		stock = tostring(isMoved and entry.stock <= 0 and NEW_STOCK or entry.stock), rate = tostring(isMoved and entry.rate <= 0 and NEW_RATE or entry.rate),
	}
	show(entry)
end

local function closeDialog()
	board.dialog = nil
end

local function getNumber(text)
	return tonumber((text:gsub("[%$,%s]", "")))
end

local function isBetween(number, lowest, highest)
	return number ~= nil and number >= lowest and number <= highest and number == math.floor(number)
end

local function saveDialog()
	local dialog = board.dialog
	local entry = VehicleLibrary.getEntry(dialog.id)
	local price, stock, rate = getNumber(dialog.price), getNumber(dialog.stock), dialog.hasChance and getNumber(dialog.rate) or entry.rate
	dialog.wrong = not isBetween(price, 1, 2000000000) and "price" or not isBetween(stock, 0, 1000000) and "stock" or not isBetween(rate, 0, 100) and "rate" or nil
	dialog.error = dialog.wrong and ({ price = "The price is a whole number above 0.", stock = "The stock is a whole number, 0 for none.", rate = "The chance is a number from 0 to 100." })[dialog.wrong]
	if dialog.error then
		return UI.playSound(false)
	end
	save(entry, { shop = dialog.shop, price = price, stock = stock, rate = rate, isEnabled = true })
end

local function changePrice(percent)
	local price = getNumber(board.dialog.price)
	if price then
		local step = price >= 10000 and 100 or 1
		UI.setFieldText("dealer:price", ("%.0f"):format(math.max(1, math.floor(price * (100 + percent) / 100 / step + 0.5) * step)))
	end
end

local function drawDialog()
	local dialog = board.dialog
	local entry = VehicleLibrary.getEntry(dialog.id)
	UI.startDialog()
	local width, height = 620, 536
	local x, y = (UI.width - width) / 2, (UI.height - height) / 2
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	x, width = x + 28, width - 56
	if picture then
		UI.picture(picture, x, y + 24, width, 200)
	end
	UI.text(entry.name, x, y + 234, width - 230, 32, COLORS.text, 16)
	UI.text(getShops()[dialog.shop].nicename, x, y + 234, width, 32, COLORS.accent, 13, "right")
	UI.text(dialog.isMoved and "Until now: " .. entry.shopName or ("%d, %s, ID %d"):format(entry.year, entry.gameName, entry.id), x, y + 264, width, 22, COLORS.soft, 10)

	local top = y + 296
	local size = dialog.hasChance and 140 or 170
	local priceWidth = width - (size + 14) * (dialog.hasChance and 2 or 1)
	local left = x
	local function drawField(key, label, fieldWidth, options)
		UI.text(label, left, top, fieldWidth, 20, dialog.wrong == key and COLORS.danger or COLORS.soft, 10)
		options.text, options.error = dialog[key], dialog.wrong == key
		dialog[key] = UI.field("dealer:" .. key, left, top + 22, fieldWidth, FIELD, options)
		left = left + fieldWidth + 14
	end
	local price = getNumber(dialog.price)
	drawField("price", "Price in $", priceWidth, { placeholder = "500000", length = 14, isFocused = true, hint = price and VehicleLibrary.formatMoney(("%.0f"):format(price)) })
	drawField("stock", "In stock", size, { placeholder = "0", length = 7 })
	if dialog.hasChance then
		drawField("rate", "Chance, 0 to 100", size, { placeholder = "0", length = 3 })
	end

	left, top = x, top + 74
	for _, percent in ipairs(STEPS) do
		left = left + UI.chip(("%+d%%"):format(percent), left, top, 30, false, function() changePrice(percent) end) + 8
	end
	local note = dialog.error or not entry.isEnabled and "This vehicle is off. Saving turns it on, also its name and handling."
		or dialog.hasChance and "The higher the chance, the more often it stands at the dealer." or "It's shown in the store in the mall right away."
	UI.text(note, x, top + 34, width, 26, dialog.error and COLORS.danger or COLORS.soft, 10)

	top = y + height - 68
	local isAtDealer = not dialog.isMoved
	local button = isAtDealer and (width - 20) / 3 or (width - 10) / 2
	UI.button("Cancel", x, top, button, 42, closeDialog)
	if isAtDealer then
		UI.button("Take it out", x + button + 10, top, button, 42, function() takeOut(entry) end, "danger", isSaving())
	end
	UI.button(isSaving() and "Saving..." or isAtDealer and "Save" or "Sell it here", x + width - button, top, button, 42, saveDialog, "accent", isSaving())
end

---- Dragging

local function isInside(place, x, y)
	return place ~= nil and x >= place.x and x < place.x + place.width and y >= place.y and y < place.y + place.height
end

-- Returns the dealer at the cursor, 0 for the list on the left, or nothing
local function getTarget(x, y)
	if isInside(board.left, x, y) then
		return 0
	end
	for number, place in ipairs(board.places) do
		if isInside(place, x, y) then
			return number
		end
	end
end

local function canDrop(entry, target)
	if target == nil or target == entry.shop then
		return false
	end
	return target == 0 or board.held.isAllowed[target] == true
end

local function move(x, y)
	local held = board.held
	if not held then
		return
	end
	if not held.isMoving and math.abs(x - held.startX) + math.abs(y - held.startY) > MOVE_START then
		held.isMoving, held.isAllowed = true, {}
		for number in ipairs(getShops()) do
			held.isAllowed[number] = exports["carshop-system"]:canShopSell(number, held.entry.model)
		end
		show(held.entry)
	end
	held.cursorX, held.cursorY = x, y
	held.x, held.y = held.x + (x - held.x) * 0.4, held.y + (y - held.y) * 0.4 -- the card follows a little later
end

local function drop(x, y)
	local held = board.held
	if not held then
		return
	end
	local entry = VehicleLibrary.getEntry(held.entry.id)
	local target = getTarget(x, y)
	if entry and not held.isMoving then
		show(entry)
		if entry.shop > 0 then
			openDialog(entry, entry.shop)
		else
			say("Hold the vehicle with the mouse and drag it to a dealer.")
		end
	elseif entry and canDrop(entry, target) then
		if target == 0 then
			takeOut(entry)
		else
			openDialog(entry, target)
		end
	elseif entry and target and target > 0 and target ~= entry.shop then
		UI.playSound(false)
		say(getShops()[target].nicename .. " can't sell this kind of vehicle.", COLORS.danger)
	end
	board.held = nil
end

local function hold(entry, x, y)
	if isSaving() then
		return
	end
	board.held = { entry = entry, startX = x, startY = y, x = x, y = y, cursorX = x, cursorY = y }
	UI.drag(move, drop)
end

local function drawHeld()
	local held = board.held
	local x = math.max(4, math.min(UI.width - CARD_WIDTH - 4, held.x - CARD_WIDTH / 2))
	local y = math.max(4, math.min(UI.height - CARD_HEIGHT - 4, held.y - 60))
	UI.box(x - 2, y - 2, CARD_WIDTH + 4, CARD_HEIGHT + 4, canDrop(held.entry, getTarget(held.cursorX, held.cursorY)) and COLORS.accent or COLORS.line, 255, 12)
	UI.box(x, y, CARD_WIDTH, CARD_HEIGHT, COLORS.panel, 255, 10)
	if picture then
		UI.picture(picture, x + 8, y + 8, CARD_WIDTH - 16, 112)
	end
	UI.text(held.entry.name, x + 14, y + 122, CARD_WIDTH - 28, 26, COLORS.text, 12)
	UI.text(VehicleLibrary.formatMoney(held.entry.price), x + 14, y + 146, CARD_WIDTH - 28, 22, COLORS.accent, 11)
end

---- The lists

local function drawVehicle(entry, x, y, width, details, color)
	local isHovered = UI.area(x, y, width, ROW - 6, function(cursorX, cursorY) hold(entry, cursorX, cursorY) end)
	local isHeld = board.held and board.held.isMoving and board.held.entry.id == entry.id
	local flash = board.flash and board.flash.id == entry.id and 1 - (getTickCount() - board.flash.tick) / FLASH_TIME or 0
	UI.box(x, y, width, ROW - 6, isHovered and COLORS.hover or COLORS.row, isHeld and 70 or 255)
	if flash > 0 then
		UI.box(x, y, width, ROW - 6, COLORS.accent, 150 * flash)
	end
	if isHeld then
		return
	end
	local price = VehicleLibrary.formatMoney(entry.price)
	UI.text(entry.name, x + 12, y + 3, width - 34 - UI.getTextWidth(price, 11), 22, COLORS.text, 11)
	UI.text(price, x, y + 3, width - 12, 22, COLORS.text, 11, "right")
	UI.text(details, x + 12, y + 23, width - 24, 18, color or COLORS.soft, 9)
	if isHovered then
		board.lookedAt = entry
	end
end

-- Returns what is written below a vehicle at a dealer. If it can't be bought there, the reason is in another color.
local function describe(entry)
	if not entry.isEnabled then
		return "Off, so nobody can buy it", COLORS.danger
	elseif entry.stock <= 0 then
		return "Sold out", COLORS.warning
	elseif not hasPlaces(entry.shop) then
		return ("%d in stock"):format(entry.stock)
	elseif entry.rate <= 0 then
		return "Chance 0, so it never stands there", COLORS.warning
	end
	return ("%d in stock, chance %d"):format(entry.stock, entry.rate)
end

local function drawFrame(place, target)
	local held = board.held
	local isTarget = held and held.isMoving and getTarget(held.cursorX, held.cursorY) == target and canDrop(held.entry, target)
	if isTarget then
		UI.box(place.x - 2, place.y - 2, place.width + 4, place.height + 4, COLORS.accent, 255, 12)
	end
	UI.box(place.x, place.y, place.width, place.height, COLORS.panel, 255, 10)
end

local function drawFree(place)
	board.left = place
	drawFrame(place, 0)
	local x, y, width = place.x + 14, place.y + 14, place.width - 28
	local search = UI.field("board:search", x, y, width, FIELD, { placeholder = "Search: name, year, ID...", length = 60 })
	if search ~= board.search then
		board.search = search
		update()
		UI.scrollTo("dealer:free", 0)
	end
	y = y + FIELD + 12
	local left = x
	for _, isAll in ipairs({ false, true }) do
		left = left + UI.chip(isAll and "All" or "Not for sale", left, y, 30, board.isAll == isAll, function()
			board.isAll = isAll
			update()
			UI.scrollTo("dealer:free", 0)
		end) + 6
	end
	UI.dropdown("kinds", x + width - 150, y - 2, 150, 34, KINDS, board.kind, function(kind)
		board.kind = kind
		update()
		UI.scrollTo("dealer:free", 0)
	end)
	y = y + 46
	local bottom = place.y + place.height - 14
	UI.list("dealer:free", x, y, width, bottom - y, ROW, #board.free, function(index, rowX, rowY, rowWidth)
		local entry = board.free[index]
		drawVehicle(entry, rowX, rowY, rowWidth, ("%d, %s%s%s"):format(entry.year, entry.gameName, entry.shop > 0 and ", " .. entry.shopName or "", entry.isEnabled and "" or ", off"))
	end)
	if #board.free == 0 then
		UI.paragraph("No vehicle fits.", x, y + 30, width, 40, COLORS.soft, 11, "center")
	end
	local held = board.held
	if held and held.isMoving and held.entry.shop > 0 then
		UI.box(place.x, place.y, place.width, place.height, COLORS.background, 215, 10)
		UI.paragraph("Drop it here to take it out of the shop", place.x + 40, place.y + 48, place.width - 80, 60, COLORS.accent, 13, "center")
	end
end

local function drawShop(number, shop, place)
	local list = board.sold[number]
	board.places[number] = place
	drawFrame(place, number)
	local x, width = place.x + 14, place.width - 28
	UI.text(shop.nicename, x, place.y + 8, width - 40, 28, COLORS.text, 13)
	UI.text(tostring(#list), x, place.y + 8, width, 28, COLORS.accent, 13, "right")
	UI.text(#shop.spawnpoints > 0 and ("%d places for vehicles"):format(#shop.spawnpoints) or "In the Verona Mall", x, place.y + 34, width, 18, COLORS.soft, 9)
	UI.list("dealer:" .. number, x, place.y + HEAD, width, place.height - HEAD - 10, ROW, #list, function(index, rowX, rowY, rowWidth)
		drawVehicle(list[index], rowX, rowY, rowWidth, describe(list[index]))
	end)
	local held = board.held
	if held and held.isMoving and number ~= held.entry.shop and not held.isAllowed[number] then
		UI.box(place.x, place.y, place.width, place.height, COLORS.background, 200, 10)
		UI.text("Not for this kind", place.x, place.y + place.height / 2 - 14, place.width, 28, COLORS.soft, 11, "center")
	elseif #list == 0 then
		UI.text("Drop a vehicle here", place.x, place.y + place.height / 2 - 6, place.width, 28, COLORS.soft, 11, "center")
	end
end

local function drawPicture(place)
	local entry = board.shown and VehicleLibrary.getEntry(board.shown)
	UI.box(place.x, place.y, place.width, place.height, COLORS.panel, 255, 10)
	if not entry or not picture then
		return UI.text("Point at a vehicle to see it here", place.x, place.y, place.width, place.height, COLORS.soft, 11, "center")
	end
	local x, width = place.x + 16, place.width - 32
	local height = math.min(place.height - 80, (place.width - 16) / PICTURE_SHAPE)
	UI.picture(picture, place.x + 8, place.y + 8, place.width - 16, height)
	UI.area(place.x + 8, place.y + 8, place.width - 16, height, VehicleLibrary.turnVehicle)
	local y = place.y + height + 14
	UI.text(entry.name, x, y, width, 28, COLORS.text, 13)
	UI.text(("%s, %s"):format(VehicleLibrary.formatMoney(entry.price), entry.shopName), x, y + 28, width, 22, COLORS.accent, 10)
	y = y + 62
	local facts = { { "Year", entry.year }, { "In the game", entry.gameName }, { "Tax", VehicleLibrary.formatMoney(entry.tax) }, { "In stock", entry.stock }, { "Chance", entry.rate } }
	if y + #facts * 26 < place.y + place.height then
		for index, fact in ipairs(facts) do
			UI.text(fact[1], x, y + (index - 1) * 26, width, 24, COLORS.soft, 10)
			UI.text(fact[2], x, y + (index - 1) * 26, width, 24, COLORS.text, 10, "right")
		end
	end
end

---- The window

local function drawTop()
	UI.button("< Library", MARGIN, 26, 110, 38, function() VehicleLibrary.setPage() end)
	UI.text("Dealerships", MARGIN + 128, 22, 260, 32, COLORS.text, 19)
	local right = UI.width - MARGIN - 132
	UI.button("Close (Esc)", right, 26, 132, 38, closeLibrary)
	right = right - 192
	UI.button("Restart shops", right, 26, 182, 38, function()
		triggerServerEvent("vehlib:refreshcarshops", localPlayer)
		board.needsRestart = false
		UI.playSound(true)
		say("The dealers get their vehicles out again.", COLORS.good)
	end, board.needsRestart and "accent" or nil, not board.canRestart)
	right = right - 120
	UI.button("Undo", right, 26, 110, 38, undo, nil, #board.undo == 0 or isSaving())
	local text, color = "Drag a vehicle to a dealer. Click on one there to change its price.", COLORS.soft
	if board.status and getTickCount() < board.statusEnd then
		text, color = board.status, board.statusColor
	elseif board.needsRestart then
		text, color = "The vehicles at the dealers change when the shops restart. That also happens by itself every 10 minutes.", COLORS.warning
	end
	UI.text(text, MARGIN + 128, 52, right - MARGIN - 150, 22, color, 10)
end

local function draw()
	UI.rectangle(0, 0, UI.width, UI.height, COLORS.background, 255)
	board.lookedAt = nil
	drawTop()

	local shops, height = getShops(), UI.height - TOP - MARGIN
	drawFree({ x = MARGIN, y = TOP, width = LEFT, height = height })
	local x = MARGIN + LEFT + GAP
	local room = UI.width - MARGIN - x
	local columns = math.max(1, math.min(MAX_COLUMNS, math.floor((room + GAP) / (SHOP_WIDTH + GAP))))
	local rows = math.ceil((#shops + 1) / columns) -- the picture takes what is left
	local cellWidth, cellHeight = (room - GAP * (columns - 1)) / columns, (height - GAP * (rows - 1)) / rows
	for index = 1, #shops + 1 do
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		local place = { x = x + column * (cellWidth + GAP), y = TOP + row * (cellHeight + GAP), width = cellWidth, height = cellHeight }
		if shops[index] then
			drawShop(index, shops[index], place)
		else
			place.width = UI.width - MARGIN - place.x
			drawPicture(place)
		end
	end

	local look, now = board.lookedAt, getTickCount()
	if look and not board.held and not board.dialog and look.id ~= board.shown then
		if board.lookID ~= look.id then
			board.lookID, board.lookTick = look.id, now
		elseif now - board.lookTick > LOOK_TIME then
			show(look)
		end
	else
		board.lookID = nil
	end
	if board.dialog then
		drawDialog()
	elseif board.held and board.held.isMoving then
		drawHeld()
	end
end

-- What the camera sees, before anything is drawn over it
local function takePicture()
	if picture then
		dxUpdateScreenSource(picture, true)
	end
end

local function close()
	removeEventHandler("onClientHUDRender", root, takePicture)
	if picture then
		destroyElement(picture)
		picture = nil
	end
	UI.drag()
	UI.removeFields("dealer:")
	UI.removeFields("board:")
	board = nil
end

local function cancel()
	if board.dialog then
		closeDialog()
	elseif board.held then
		board.held = nil
		UI.drag()
	else
		VehicleLibrary.setPage()
	end
end

local BOARD = {
	draw = draw, cancel = cancel, close = close, isFullView = true, update = update,
	hasDialog = function() return board.dialog ~= nil end,
	key = function(key)
		if key == "enter" and board.dialog then
			saveDialog()
		end
	end,
}

function VehicleLibrary.openDealerships()
	local selected = VehicleLibrary.getSelected()
	board = {
		search = "", kind = "all", isAll = false, places = {}, undo = {}, shown = selected and selected.id,
		canRestart = exports.integration:isPlayerLeadAdmin(localPlayer),
	}
	local width, height = guiGetScreenSize()
	local size = math.min(PICTURE_WIDTH, width)
	picture = dxCreateScreenSource(size, math.floor(size * height / width))
	addEventHandler("onClientHUDRender", root, takePicture)
	update()
	VehicleLibrary.setPage(BOARD)
end
