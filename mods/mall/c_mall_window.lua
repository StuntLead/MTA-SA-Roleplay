--[[
	/mall: the list of all stores. Everybody can let it show the way to a store. The owner of a store changes its name and
	sign here, closes the shutter, gets keys and gives it back. The leaders of the mall sell the free stores.
]]

local WIDTH, HEIGHT = 700, 480
local GUIDE_TIME, GUIDE_REACHED = 300000, 5
local CONFIRM_COLOR = "FFFF6060"

local gui -- the open window: { window, grid, columns, buttons, list, isManager }
local dialog -- a small window on top of it
local offer -- { window, number, buttons, label, endsAt, price }
local guide -- the way to a store: { marker, blip, timer }
local confirming -- the button that wants a second click

local createCentered, onClick, formatMoney = MallTools.createWindow, MallTools.onClick, MallTools.formatMoney

local function closeDialog()
	if dialog then
		destroyElement(dialog)
		dialog = nil
		guiSetInputEnabled(false)
		if gui then
			guiSetEnabled(gui.window, true)
			guiBringToFront(gui.window)
		end
	end
end

local function closeWindow()
	if gui then
		closeDialog()
		destroyElement(gui.window)
		gui, confirming = nil, nil
		MallTools.setCursor("stores", false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function getSelected()
	local row = gui and guiGridListGetSelectedItem(gui.grid)
	return row and row ~= -1 and gui.list[guiGridListGetItemData(gui.grid, row, gui.columns.number)] or nil
end

---- The way to a store

local function endGuide()
	if guide then
		if isTimer(guide.timer) then
			killTimer(guide.timer)
		end
		for _, name in ipairs({ "marker", "blip" }) do
			if isElement(guide[name]) then
				destroyElement(guide[name])
			end
		end
		guide = nil
	end
end

local function startGuide(number)
	endGuide()
	local store = Mall.STORES[number]
	local x, y, z = Mall.getPosition(store, store.door, 1.6, 0)
	guide = {
		marker = createMarker(x, y, z + 3.6, "arrow", 1.2, 240, 190, 90, 200),
		blip = createBlip(x, y, z, 0, 2, 240, 190, 90, 255),
	}
	local endsAt = getTickCount() + GUIDE_TIME
	guide.timer = setTimer(function()
		local px, py, pz = getElementPosition(localPlayer)
		if getTickCount() > endsAt or getDistanceBetweenPoints3D(px, py, pz, x, y, z + 1) < GUIDE_REACHED then
			endGuide()
		end
	end, 500, 0)
	outputChatBox("The arrow shows the door of " .. Mall.getName(number) .. ", " .. (store.isUpstairs and "upstairs." or "downstairs."), 255, 194, 14)
end

---- Small windows

local function openDialog(width, height, title)
	closeDialog()
	dialog = createCentered(width, height, title)
	guiSetEnabled(gui.window, false)
	guiSetInputEnabled(true)
	guiBringToFront(dialog)
	return dialog
end

local function openSellDialog(store)
	local window = openDialog(360, 190, "Sell store " .. store.number)
	guiCreateLabel(15, 32, 120, 20, "Buyer (name or ID)", false, window)
	local who = guiCreateEdit(150, 28, 195, 26, "", false, window)
	local isMyself = guiCreateCheckBox(150, 58, 195, 20, "I buy it myself", false, false, window)
	guiCreateLabel(15, 92, 120, 20, "Price in $", false, window)
	local price = guiCreateEdit(150, 88, 195, 26, "", false, window)
	guiEditSetMaxLength(price, 9)
	local sell = guiCreateButton(15, 140, 160, 34, "Offer it", false, window)
	local cancel = guiCreateButton(185, 140, 160, 34, "Cancel", false, window)
	onClick(isMyself, function()
		guiSetEnabled(who, not guiCheckBoxGetSelected(isMyself))
	end)
	onClick(cancel, closeDialog)
	onClick(sell, function()
		local buyer = guiCheckBoxGetSelected(isMyself) or guiGetText(who)
		if buyer == "" or not tonumber(guiGetText(price)) then
			return outputChatBox("Type the buyer and the price first.", 255, 0, 0)
		end
		triggerServerEvent("mall:sell", resourceRoot, store.number, buyer, tonumber(guiGetText(price)))
		closeDialog()
	end)
end

local function openSignDialog(store)
	local window = openDialog(420, 225, "The sign of store " .. store.number)
	guiCreateLabel(15, 32, 120, 20, "Name", false, window)
	local name = guiCreateEdit(150, 28, 255, 26, store.name, false, window)
	guiEditSetMaxLength(name, Mall.NAME_LENGTH)
	guiCreateLabel(15, 66, 120, 20, "Colors", false, window)
	local signs = guiCreateComboBox(150, 62, 255, 200, "", false, window)
	for _, sign in ipairs(Mall.SIGNS) do
		guiComboBoxAddItem(signs, sign[1])
	end
	guiComboBoxSetSelected(signs, store.sign - 1)
	guiCreateLabel(15, 100, 130, 20, "Note for customers", false, window)
	local note = guiCreateEdit(150, 96, 255, 26, store.note, false, window)
	guiEditSetMaxLength(note, Mall.NOTE_LENGTH)
	local save = guiCreateButton(15, 175, 190, 34, "Save", false, window)
	local cancel = guiCreateButton(215, 175, 190, 34, "Cancel", false, window)
	onClick(cancel, closeDialog)
	onClick(save, function()
		triggerServerEvent("mall:rename", resourceRoot, store.number, guiGetText(name), guiComboBoxGetSelected(signs) + 1, guiGetText(note))
		closeDialog()
	end)
end

---- The window

-- One button for each thing: its text, who can use it for this store, and what it does
local ACTIONS = {
	{ "way", "Show me the way", function() return true end, function(store)
		startGuide(store.number)
		closeWindow()
	end },
	{ "sign", "Name and sign", function(store) return store.isInCharge or gui.isManager and not store.isFree end, openSignDialog },
	{ "shutter", "Close the shutter", function(store) return store.isInCharge or gui.isManager end, function(store)
		triggerServerEvent("mall:shutter", resourceRoot, store.number)
	end },
	{ "key", "Get a key", function(store) return store.isInCharge end, function(store)
		triggerServerEvent("mall:key", resourceRoot, store.number)
	end },
	{ "leave", "Give it back", function(store) return store.isMine or gui.isManager and not store.isFree and not store.isBoutique end, function(store)
		triggerServerEvent(store.isMine and "mall:giveBack" or "mall:takeBack", resourceRoot, store.number)
	end, needsSecondClick = true },
	{ "sell", "Sell it", function(store) return gui.isManager and store.isFree end, openSellDialog, isForManager = true },
	{ "keep", "The mall keeps it", function(store) return gui.isManager and store.isFree end, function(store)
		triggerServerEvent("mall:keep", resourceRoot, store.number)
	end, needsSecondClick = true, isForManager = true },
}

local function updateButtons()
	local store = getSelected()
	for _, action in ipairs(ACTIONS) do
		local button = gui.buttons[action[1]]
		if button then
			local text = action[2]
			if action[1] == "shutter" and store and store.isClosed then
				text = "Open the shutter"
			elseif action[1] == "leave" and store and not store.isMine and gui.isManager then
				text = "Take it back"
			end
			guiSetText(button, confirming == action[1] and "Click again" or text)
			guiSetProperty(button, "NormalTextColour", confirming == action[1] and CONFIRM_COLOR or "FFE0E0E0")
			guiSetEnabled(button, store ~= nil and action[3](store) and true or false)
		end
	end
	guiSetText(gui.note, store and store.note ~= "" and store.name .. ": " .. store.note or "Select a store to see what you can do with it.")
end

local function fillList(list)
	local selected = getSelected()
	gui.list = list
	guiGridListClear(gui.grid)
	for _, isUpstairs in ipairs({ false, true }) do
		local title = guiGridListAddRow(gui.grid)
		guiGridListSetItemText(gui.grid, title, gui.columns.name, isUpstairs and "Upstairs" or "Downstairs", true, false)
		for number, store in ipairs(list) do
			store.isBoutique = Mall.STORES[number].boutique ~= nil
			if (Mall.STORES[number].isUpstairs or false) == isUpstairs then
				local row = guiGridListAddRow(gui.grid)
				guiGridListSetItemText(gui.grid, row, gui.columns.number, tostring(number), false, false)
				guiGridListSetItemData(gui.grid, row, gui.columns.number, number)
				guiGridListSetItemText(gui.grid, row, gui.columns.name, store.name, false, false)
				guiGridListSetItemText(gui.grid, row, gui.columns.owner, store.isMine and store.owner .. " (you)" or store.owner, false, false)
				local status = store.isFree and "Free" or store.isClosed and "Closed" or "Open"
				guiGridListSetItemText(gui.grid, row, gui.columns.status, status, false, false)
				local color = store.isFree and { 240, 190, 90 } or store.isClosed and { 255, 90, 90 } or { 90, 220, 120 }
				guiGridListSetItemColor(gui.grid, row, gui.columns.status, unpack(color))
				if selected and selected.number == number then
					guiGridListSetSelectedItem(gui.grid, row, gui.columns.number)
				end
			end
		end
	end
	updateButtons()
end

local function openWindow(isManager, isInChargeOfAny, mallName)
	local window = createCentered(WIDTH, HEIGHT, "Verona Mall" .. (mallName and ", run by " .. mallName or ""))
	local grid = guiCreateGridList(10, 28, WIDTH - 20, HEIGHT - 150, false, window)
	guiGridListSetSortingEnabled(grid, false)
	guiGridListSetSelectionMode(grid, 0)
	gui = {
		window = window, grid = grid, buttons = {}, isManager = isManager, isInChargeOfAny = isInChargeOfAny, list = {}, mallName = mallName,
		columns = {
			number = guiGridListAddColumn(grid, "No.", 0.07),
			name = guiGridListAddColumn(grid, "Store", 0.37),
			owner = guiGridListAddColumn(grid, "Owner", 0.34),
			status = guiGridListAddColumn(grid, "Status", 0.15),
		},
		note = guiCreateLabel(12, HEIGHT - 116, WIDTH - 24, 18, "", false, window),
	}
	local x, y = 10, HEIGHT - 90
	for _, action in ipairs(ACTIONS) do
		if action[1] == "way" or isManager or isInChargeOfAny and not action.isForManager then
			local button = guiCreateButton(x, y, 164, 34, action[2], false, window)
			gui.buttons[action[1]] = button
			onClick(button, function()
				local store = getSelected()
				if not store then
					return
				elseif action.needsSecondClick and confirming ~= action[1] then
					confirming = action[1]
					return updateButtons()
				end
				confirming = nil
				action[4](store)
				if gui then
					updateButtons()
				end
			end)
			x = x + 172
			if x > WIDTH - 172 then
				x, y = 10, y + 42
			end
		end
	end
	onClick(guiCreateButton(WIDTH - 174, HEIGHT - 48, 164, 34, "Close", false, window), closeWindow)
	addEventHandler("onClientGUIClick", grid, function()
		confirming = nil
		updateButtons()
	end, false)
	MallTools.setCursor("stores", true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
end

addEvent("mall:list", true)
addEventHandler("mall:list", resourceRoot, function(list, isManager, mallName)
	local isInChargeOfAny = false
	for _, store in ipairs(list) do
		isInChargeOfAny = isInChargeOfAny or store.isInCharge
	end
	if gui and (gui.isManager ~= isManager or gui.isInChargeOfAny ~= isInChargeOfAny or gui.mallName ~= mallName) then
		closeWindow() -- other buttons are needed
	elseif not gui and getElementData(localPlayer, "exclusiveGUI") then
		return outputChatBox("Close the other window first.", 255, 0, 0)
	end
	if not gui then
		openWindow(isManager, isInChargeOfAny, mallName)
	end
	fillList(list)
end)

addEvent("mall:changed", true)
addEventHandler("mall:changed", resourceRoot, function()
	if gui then
		triggerServerEvent("mall:open", resourceRoot)
	end
end)

addCommandHandler("mall", function()
	if gui then
		closeWindow()
	elseif getElementData(localPlayer, "loggedin") == 1 then
		triggerServerEvent("mall:open", resourceRoot)
	end
end)

---- An offer

local function closeOffer()
	if offer then
		destroyElement(offer.window)
		if isTimer(offer.timer) then
			killTimer(offer.timer)
		end
		offer = nil
		MallTools.setCursor("offer", false)
	end
end

addEvent("mall:offer", true)
addEventHandler("mall:offer", resourceRoot, function(number, price, seller, time)
	closeOffer()
	local store = Mall.STORES[number]
	local window = createCentered(420, 200, "Your own store in the Verona Mall")
	local text = seller .. " offers you store " .. number .. ", " .. (store.isUpstairs and "upstairs" or "downstairs") .. ", "
		.. math.floor(store.width * store.depth) .. " square metres.\n\nPrice: " .. formatMoney(price)
	local label = guiCreateLabel(15, 30, 390, 70, text, false, window)
	guiLabelSetHorizontalAlign(label, "center", true)
	local countdown = guiCreateLabel(15, 106, 390, 20, "", false, window)
	guiLabelSetHorizontalAlign(countdown, "center")
	local buttons = price > 0 and { { "cash", "Pay in cash" }, { "bank", "Pay by bank" }, { "no", "No, thanks" } } or { { "cash", "Take it" }, { "no", "No, thanks" } }
	for index, button in ipairs(buttons) do
		local width = (390 - (#buttons - 1) * 8) / #buttons
		onClick(guiCreateButton(15 + (index - 1) * (width + 8), 145, width, 38, button[2], false, window), function()
			triggerServerEvent("mall:answer", resourceRoot, number, button[1])
			closeOffer()
		end)
	end
	local endsAt = getTickCount() + time
	local function count()
		guiSetText(countdown, "The offer ends in " .. math.max(0, math.ceil((endsAt - getTickCount()) / 1000)) .. " seconds.")
	end
	count()
	offer = { window = window, timer = setTimer(count, 1000, 0) }
	MallTools.setCursor("offer", true)
	guiBringToFront(window)
end)

addEvent("mall:offerEnded", true)
addEventHandler("mall:offerEnded", resourceRoot, closeOffer)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if gui then
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end)
