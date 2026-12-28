--[[
	/bags: the bags of a character. One carries a bag, puts it away, or sells or gives it to somebody close by.
	/mallbags: for the leaders of the mall. Prices, limited editions and how much was sold.
	Also the window with an offer, and the certificate one sees after a right click on somebody with a bag.
]]

local CONFIRM_COLOR, NORMAL_COLOR = "FFFF6060", "FFE0E0E0"
local createWindow, onClick, formatMoney = MallTools.createWindow, MallTools.onClick, MallTools.formatMoney

local gui -- the open window, "bags" or "management": { kind, window, grid, ... }
local dialog -- a small window on top of it: { window, onClosed }
local offer -- { window, timer }
local certificate -- a window

local function setButton(button, text, isEnabled, isConfirming)
	guiSetText(button, isConfirming and "Click again" or text)
	guiSetProperty(button, "NormalTextColour", isConfirming and CONFIRM_COLOR or NORMAL_COLOR)
	guiSetEnabled(button, isEnabled and true or false)
end

---- Small windows

function MallBags.closeDialog()
	if dialog then
		local old = dialog
		dialog = nil
		destroyElement(old.window)
		guiSetInputEnabled(false)
		if gui then
			guiSetEnabled(gui.window, true)
			guiBringToFront(gui.window)
		end
		if old.onClosed then
			old.onClosed()
		end
	end
end

local closeDialog = MallBags.closeDialog

local function openDialog(width, height, title, onClosed)
	closeDialog()
	dialog = { window = createWindow(width, height, title), onClosed = onClosed }
	if gui then
		guiSetEnabled(gui.window, false)
	end
	guiSetInputEnabled(true)
	guiBringToFront(dialog.window)
	return dialog.window
end

local function getPeopleNear()
	local x, y, z = getElementPosition(localPlayer)
	local list = {}
	for _, player in ipairs(getElementsByType("player", root, true)) do
		local distance = getDistanceBetweenPoints3D(x, y, z, getElementPosition(player))
		if player ~= localPlayer and distance <= Mall.SELL_DISTANCE and getElementData(player, "loggedin") == 1
			and getElementDimension(player) == getElementDimension(localPlayer) then
			table.insert(list, { player, distance })
		end
	end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	return list
end

-- Asks for somebody close by, and for a price if hasPrice. handler(name, price) is called when they are chosen.
function MallBags.askCustomer(title, hasPrice, handler, onClosed)
	local people = getPeopleNear()
	if #people == 0 then
		outputChatBox("Nobody is close enough.", 255, 0, 0)
		return onClosed and onClosed()
	end
	local window = openDialog(340, hasPrice and 330 or 270, title, onClosed)
	local grid = guiCreateGridList(10, 28, 320, 180, false, window)
	local column = guiGridListAddColumn(grid, "Who?", 0.9)
	for index, entry in ipairs(people) do
		local row = guiGridListAddRow(grid)
		guiGridListSetItemText(grid, row, column, (getPlayerName(entry[1]):gsub("_", " ")), false, false)
		guiGridListSetItemData(grid, row, column, index)
	end
	guiGridListSetSelectedItem(grid, 0, column)
	local price
	if hasPrice then
		guiCreateLabel(12, 222, 130, 20, "Price in $ (0 = a gift)", false, window)
		price = guiCreateEdit(160, 218, 170, 26, "", false, window)
		guiEditSetMaxLength(price, 8)
	end
	local y = hasPrice and 280 or 222
	onClick(guiCreateButton(10, y, 156, 36, "Offer it", false, window), function()
		local row = guiGridListGetSelectedItem(grid)
		local entry = row and row ~= -1 and people[guiGridListGetItemData(grid, row, column)]
		local amount = price and tonumber(guiGetText(price))
		if not entry or not isElement(entry[1]) then
			return outputChatBox("Choose somebody first.", 255, 0, 0)
		elseif price and not amount then
			return outputChatBox("Type the price first, or 0 for a gift.", 255, 0, 0)
		end
		handler(getPlayerName(entry[1]), amount)
		closeDialog()
	end)
	onClick(guiCreateButton(174, y, 156, 36, "Cancel", false, window), closeDialog)
end

---- The windows

local function closeWindow()
	if gui then
		closeDialog()
		destroyElement(gui.window)
		gui = nil
		MallTools.setCursor("bags", false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

-- Returns false if another window is open
local function openWindow(kind, width, height, title)
	if gui or getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		return false
	end
	gui = { kind = kind, window = createWindow(width, height, title), buttons = {} }
	MallTools.setCursor("bags", true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
	return true
end

local function createGrid(x, y, width, height, columns)
	local grid = guiCreateGridList(x, y, width, height, false, gui.window)
	guiGridListSetSortingEnabled(grid, false)
	for _, column in ipairs(columns) do
		guiGridListAddColumn(grid, column[1], column[2])
	end
	return grid
end

-- rows: { texts, data }. Keeps what was selected.
local function fillGrid(grid, rows)
	local selected = guiGridListGetSelectedItem(grid)
	guiGridListClear(grid)
	for _, entry in ipairs(rows) do
		local row = guiGridListAddRow(grid)
		for column, text in ipairs(entry[1]) do
			guiGridListSetItemText(grid, row, column, tostring(text), false, false)
		end
		guiGridListSetItemData(grid, row, 1, entry[2])
	end
	if selected and selected ~= -1 and selected < #rows then
		guiGridListSetSelectedItem(grid, selected, 1)
	end
end

local function getSelected(grid)
	local row = guiGridListGetSelectedItem(grid)
	return row and row ~= -1 and guiGridListGetItemData(grid, row, 1) or nil
end

local function formatDate(timestamp)
	local time = getRealTime(timestamp)
	return ("%02d.%02d.%d"):format(time.monthday, time.month + 1, time.year + 1900)
end

local function getNumber(bag)
	return bag.edition and ("%02d/%02d"):format(bag.piece, bag.amount) or "-"
end

---- /bags

local function getSelectedBag()
	local id = getSelected(gui.grid)
	for _, bag in ipairs(gui.list) do
		if bag.id == id then
			return bag
		end
	end
end

local function updateBagButtons()
	local bag = getSelectedBag()
	setButton(gui.buttons.carry, bag and bag.isCarried and "Put it away" or "Carry it", bag)
	setButton(gui.buttons.offer, "Sell or give it", bag)
	local text = #gui.list == 0 and "You have no bags yet. The boutiques of the Verona Mall sell them." or "Select a bag."
	if bag then
		text = ("%s. First owner: %s, %s. It holds %d kg more while you carry it."):format(Mall.getBagTitle(bag), bag.firstOwner, formatDate(bag.date), Mall.BAGS[bag.bag].space)
	end
	guiSetText(gui.note, text)
end

local function openBags()
	if not openWindow("bags", 640, 400, "Your bags") then
		return
	end
	gui.grid = createGrid(10, 28, 620, 262, { { "Bag", 0.42 }, { "Color or edition", 0.27 }, { "Number", 0.12 }, { "", 0.14 } })
	gui.note = guiCreateLabel(12, 298, 616, 34, "", false, gui.window)
	guiLabelSetHorizontalAlign(gui.note, "left", true)
	gui.buttons.carry = guiCreateButton(10, 350, 200, 36, "", false, gui.window)
	gui.buttons.offer = guiCreateButton(220, 350, 200, 36, "", false, gui.window)
	onClick(gui.buttons.carry, function()
		local bag = getSelectedBag()
		if bag then
			triggerServerEvent("mall:bag:carry", resourceRoot, not bag.isCarried and bag.id)
		end
	end)
	onClick(gui.buttons.offer, function()
		local bag = getSelectedBag()
		if bag then
			MallBags.askCustomer("Sell or give: " .. Mall.getBagTitle(bag), true, function(name, price)
				triggerServerEvent("mall:bag:offerOwn", resourceRoot, bag.id, name, price)
			end)
		end
	end)
	onClick(guiCreateButton(430, 350, 200, 36, "Close", false, gui.window), closeWindow)
	addEventHandler("onClientGUIClick", gui.grid, updateBagButtons, false)
end

addEvent("mall:bag:list", true)
addEventHandler("mall:bag:list", resourceRoot, function(list)
	if not gui then
		openBags()
	end
	if gui and gui.kind == "bags" then
		gui.list = list
		local rows = {}
		for index, bag in ipairs(list) do
			local color = bag.edition or Mall.getLook(bag.bag, bag.look)[1]
			rows[index] = { { Mall.BAGS[bag.bag].name, color, getNumber(bag), bag.isCarried and "With you" or "" }, bag.id }
		end
		fillGrid(gui.grid, rows)
		updateBagButtons()
	end
end)

addEvent("mall:bag:changed", true)
addEventHandler("mall:bag:changed", resourceRoot, function()
	if gui and gui.kind == "bags" then
		triggerServerEvent("mall:bag:open", resourceRoot)
	end
end)

addCommandHandler("bags", function()
	if gui and gui.kind == "bags" then
		closeWindow()
	elseif getElementData(localPlayer, "loggedin") == 1 then
		triggerServerEvent("mall:bag:open", resourceRoot)
	end
end)

---- An offer

local function closeOffer()
	if offer then
		killTimer(offer.timer)
		destroyElement(offer.window)
		offer = nil
		MallTools.setCursor("bagOffer", false)
	end
end

addEvent("mall:bag:offer", true)
addEventHandler("mall:bag:offer", resourceRoot, function(seller, bag, price, isNew, time)
	closeOffer()
	local cost = Mall.getPriceInGC(price)
	local text = seller .. (price > 0 and " offers you this bag:\n\n" or " wants to give you this bag:\n\n") .. Mall.getBagTitle(bag)
		.. (bag.firstOwner and "\nFirst owner: " .. bag.firstOwner .. ", " .. formatDate(bag.date) or "")
		.. (price > 0 and "\n\nPrice: " .. formatMoney(price) .. (isNew and " or " .. cost .. " GCs" or "") or "")
	local window = createWindow(480, 240, price > 0 and "A bag for sale" or "A gift")
	guiLabelSetHorizontalAlign(guiCreateLabel(15, 30, 450, 110, text, false, window), "center", true)
	local countdown = guiCreateLabel(15, 148, 450, 20, "", false, window)
	guiLabelSetHorizontalAlign(countdown, "center")
	local buttons = price == 0 and { { "cash", "Take it" }, { "no", "No, thanks" } } or { { "cash", "Pay in cash" }, { "bank", "Pay by bank" }, { "no", "No, thanks" } }
	if isNew then
		table.insert(buttons, 3, { "gc", "Pay " .. cost .. " GCs" })
	end
	local width = (450 - (#buttons - 1) * 8) / #buttons
	for index, button in ipairs(buttons) do
		onClick(guiCreateButton(15 + (index - 1) * (width + 8), 186, width, 38, button[2], false, window), function()
			triggerServerEvent("mall:bag:answer", resourceRoot, button[1])
			closeOffer()
		end)
	end
	local endsAt = getTickCount() + time
	local function count()
		guiSetText(countdown, "The offer ends in " .. math.max(0, math.ceil((endsAt - getTickCount()) / 1000)) .. " seconds.")
	end
	count()
	offer = { window = window, timer = setTimer(count, 1000, 0) }
	MallTools.setCursor("bagOffer", true)
	guiBringToFront(window)
end)

addEvent("mall:bag:offerEnded", true)
addEventHandler("mall:bag:offerEnded", resourceRoot, closeOffer)

---- The certificate, from a right click on somebody

-- Exported. Does this player carry a bag?
function hasMallBag(player)
	return isElement(player) and type(getElementData(player, "mall:bag")) == "table"
end

local function closeCertificate()
	if certificate then
		destroyElement(certificate)
		certificate = nil
		MallTools.setCursor("certificate", false)
	end
end

-- Exported
function showMallBag(player)
	local bag = hasMallBag(player) and getElementData(player, "mall:bag")
	if not bag then
		return false
	end
	closeCertificate()
	certificate = createWindow(400, 210, "The bag of " .. getPlayerName(player):gsub("_", " "))
	local text = Mall.BAGS[bag.bag].name .. "\n" .. (bag.edition and ("Limited edition \"%s\", number %02d of %02d"):format(bag.edition, bag.piece, bag.amount) or Mall.getLook(bag.bag, bag.look)[1])
		.. "\n\nFirst owner: " .. bag.firstOwner .. "\nBought on " .. formatDate(bag.date) .. " in the Verona Mall"
	guiLabelSetHorizontalAlign(guiCreateLabel(15, 34, 370, 110, text, false, certificate), "center", true)
	onClick(guiCreateButton(120, 158, 160, 36, "Close", false, certificate), closeCertificate)
	MallTools.setCursor("certificate", true)
	return true
end

---- /mallbags

local function getEditionLooks(number)
	local looks = {}
	for index in ipairs(Mall.LIMITED_LOOKS) do
		table.insert(looks, Mall.LIMITED_OFFSET + index)
	end
	for index in ipairs(Mall.BAGS[number].looks) do
		table.insert(looks, index)
	end
	return looks
end

local function openPriceDialog(number)
	local window = openDialog(340, 160, "Price of the " .. Mall.BAGS[number].name)
	guiCreateLabel(15, 36, 130, 20, "Price in $", false, window)
	local price = guiCreateEdit(150, 32, 175, 26, tostring(gui.prices[number] or Mall.BAGS[number].price), false, window)
	guiEditSetMaxLength(price, 8)
	guiCreateLabel(15, 70, 310, 20, "In real life: " .. formatMoney(Mall.BAGS[number].price), false, window)
	onClick(guiCreateButton(15, 108, 150, 36, "Save", false, window), function()
		triggerServerEvent("mall:bag:price", resourceRoot, number, tonumber(guiGetText(price)))
		closeDialog()
	end)
	onClick(guiCreateButton(175, 108, 150, 36, "Cancel", false, window), closeDialog)
end

local function openEditionDialog(number)
	local window = openDialog(400, 260, "Limited edition of the " .. Mall.BAGS[number].name)
	guiCreateLabel(15, 36, 130, 20, "Name", false, window)
	local name = guiCreateEdit(150, 32, 235, 26, "", false, window)
	guiEditSetMaxLength(name, Mall.EDITION_NAME_LENGTH)
	guiCreateLabel(15, 72, 130, 20, "Color", false, window)
	local color = guiCreateComboBox(150, 68, 235, 180, "", false, window)
	local looks = getEditionLooks(number)
	for _, look in ipairs(looks) do
		guiComboBoxAddItem(color, Mall.getLook(number, look)[1])
	end
	guiComboBoxSetSelected(color, 0)
	guiCreateLabel(15, 108, 130, 20, "Price in $", false, window)
	local price = guiCreateEdit(150, 104, 235, 26, "", false, window)
	guiEditSetMaxLength(price, 8)
	guiCreateLabel(15, 144, 130, 20, "Pieces (1 to " .. Mall.MAX_PIECES .. ")", false, window)
	local amount = guiCreateEdit(150, 140, 235, 26, "25", false, window)
	guiEditSetMaxLength(amount, 3)
	guiLabelSetHorizontalAlign(guiCreateLabel(15, 176, 370, 20, "When all are sold, it never comes back.", false, window), "center")
	onClick(guiCreateButton(15, 208, 180, 36, "Bring it out", false, window), function()
		if guiGetText(name) == "" or not tonumber(guiGetText(price)) or not tonumber(guiGetText(amount)) then
			return outputChatBox("Type a name, the price and the pieces first.", 255, 0, 0)
		end
		triggerServerEvent("mall:bag:newEdition", resourceRoot, number, looks[guiComboBoxGetSelected(color) + 1], guiGetText(name), tonumber(guiGetText(price)), tonumber(guiGetText(amount)))
		closeDialog()
	end)
	onClick(guiCreateButton(205, 208, 180, 36, "Cancel", false, window), closeDialog)
end

local function getSelectedEdition()
	local id = getSelected(gui.editionGrid)
	for _, edition in ipairs(gui.editions) do
		if edition.id == id then
			return edition
		end
	end
end

local function updateManagementButtons()
	local number, edition = getSelected(gui.grid), getSelectedEdition()
	setButton(gui.buttons.price, "Change the price", number)
	setButton(gui.buttons.new, "New limited edition", number)
	setButton(gui.buttons.stop, "Stop selling it", edition and not edition.isClosed and edition.sold < edition.amount, gui.isConfirming)
end

local function openManagement()
	if not openWindow("management", 760, 540, "The bags of the Verona Mall") then
		return
	end
	gui.grid = createGrid(10, 28, 740, 190, { { "Bag", 0.36 }, { "Price", 0.15 }, { "In GCs", 0.11 }, { "Sold", 0.1 }, { "Customers paid", 0.22 } })
	guiCreateLabel(12, 226, 740, 20, "Limited editions", false, gui.window)
	gui.editionGrid = createGrid(10, 246, 740, 200, { { "Name", 0.25 }, { "Bag", 0.27 }, { "Color", 0.2 }, { "Price", 0.12 }, { "Sold", 0.12 } })
	gui.buttons.price = guiCreateButton(10, 490, 178, 36, "", false, gui.window)
	gui.buttons.new = guiCreateButton(197, 490, 178, 36, "", false, gui.window)
	gui.buttons.stop = guiCreateButton(385, 490, 178, 36, "", false, gui.window)
	local note = "Select a bag, then change its price or bring out a limited edition of it. The mall keeps 40% of the price. If somebody of the staff has sold it, they get a quarter of that."
	guiLabelSetHorizontalAlign(guiCreateLabel(12, 452, 736, 34, note, false, gui.window), "left", true)
	onClick(gui.buttons.price, function() openPriceDialog(getSelected(gui.grid)) end)
	onClick(gui.buttons.new, function() openEditionDialog(getSelected(gui.grid)) end)
	onClick(gui.buttons.stop, function()
		local edition = getSelectedEdition()
		if edition and gui.isConfirming then
			triggerServerEvent("mall:bag:endEdition", resourceRoot, edition.id)
		end
		gui.isConfirming = not gui.isConfirming
		updateManagementButtons()
	end)
	onClick(guiCreateButton(572, 490, 178, 36, "Close", false, gui.window), closeWindow)
	for _, grid in ipairs({ gui.grid, gui.editionGrid }) do
		addEventHandler("onClientGUIClick", grid, function()
			gui.isConfirming = false
			updateManagementButtons()
		end, false)
	end
end

addEvent("mall:bag:management", true)
addEventHandler("mall:bag:management", resourceRoot, function(prices, editions, sales)
	if not gui then
		openManagement()
	end
	if not gui or gui.kind ~= "management" then
		return
	end
	gui.prices, gui.editions = prices, editions
	local rows = {}
	for number, bag in ipairs(Mall.BAGS) do
		local price = prices[number] or bag.price
		rows[number] = { { bag.name, formatMoney(price), Mall.getPriceInGC(price), sales[number].sold, formatMoney(sales[number].turnover) }, number }
	end
	fillGrid(gui.grid, rows)
	rows = {}
	for index = #editions, 1, -1 do -- the newest first
		local edition = editions[index]
		local sold = edition.sold .. " of " .. edition.amount .. (edition.isClosed and " (over)" or "")
		table.insert(rows, { { edition.name, Mall.BAGS[edition.bag].name, Mall.getLook(edition.bag, edition.look)[1], formatMoney(edition.price), sold }, edition.id })
	end
	fillGrid(gui.editionGrid, rows)
	updateManagementButtons()
end)

addCommandHandler("mallbags", function()
	if gui and gui.kind == "management" then
		closeWindow()
	elseif getElementData(localPlayer, "loggedin") == 1 then
		triggerServerEvent("mall:bag:manage", resourceRoot)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if gui then
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end)
