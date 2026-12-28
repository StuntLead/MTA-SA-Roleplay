--[[
	/mallcars, for the leaders of the mall: which cars Premium Cars sells, their price and stock, where they stand in the
	showroom, and whether body parts can be chosen for them. New ones come from the vehicle library.
]]

local CONFIRM_COLOR, NORMAL_COLOR = "FFFF6060", "FFE0E0E0"
local onClick, formatMoney = MallTools.onClick, MallTools.formatMoney

local gui -- the window: { window, grid, cars, selected, ... }
local library -- the window to add a car: { window, grid, list, shown }

local function setMessage(text)
	guiSetText(gui.note, text)
end

local function readNumber(edit)
	return tonumber((guiGetText(edit):gsub("[%$,%s]", "")))
end

---- Adding a car

local function closeLibrary()
	if library then
		destroyElement(library.window)
		library = nil
		if gui then
			guiSetEnabled(gui.window, true)
			guiBringToFront(gui.window)
		end
	end
end

local function getChosen()
	local row = guiGridListGetSelectedItem(library.grid)
	return row and row ~= -1 and library.shown[row + 1] or nil
end

local function fillLibrary()
	local search = guiGetText(library.search):lower()
	library.shown = {}
	guiGridListClear(library.grid)
	for _, car in ipairs(library.list) do
		if (car.name .. " " .. car.gameName):lower():find(search, 1, true) then
			table.insert(library.shown, car)
			local row = guiGridListAddRow(library.grid)
			for column, text in ipairs({ car.name, car.gameName, formatMoney(car.price), car.isModded and "Modloader" or "" }) do
				guiGridListSetItemText(library.grid, row, column, text, false, false)
			end
		end
	end
end

-- The own models of the server first, they are what this store is for.
addEvent("mall:car:library", true)
addEventHandler("mall:car:library", resourceRoot, function(list)
	if not gui or library then
		return
	end
	table.sort(list, function(a, b)
		if a.isModded ~= b.isModded then
			return a.isModded
		end
		return a.name:lower() < b.name:lower()
	end)
	local window = MallTools.createWindow(560, 500, "Add a car from the vehicle library")
	library = { window = window, list = list }
	guiSetEnabled(gui.window, false)
	guiBringToFront(window)
	guiCreateLabel(12, 32, 60, 20, "Search", false, window)
	library.search = guiCreateEdit(70, 28, 478, 26, "", false, window)
	library.grid = guiCreateGridList(10, 62, 540, 320, false, window)
	guiGridListSetSortingEnabled(library.grid, false)
	for _, column in ipairs({ { "Name", 0.42 }, { "Model of the game", 0.2 }, { "Price", 0.17 }, { "", 0.15 } }) do
		guiGridListAddColumn(library.grid, column[1], column[2])
	end
	guiCreateLabel(12, 396, 80, 20, "Price in $", false, window)
	local price = guiCreateEdit(90, 392, 170, 26, "", false, window)
	guiCreateLabel(290, 396, 80, 20, "In stock", false, window)
	local stock = guiCreateEdit(360, 392, 90, 26, "5", false, window)
	guiCreateLabel(12, 424, 536, 20, "A dealer that sells it now doesn't sell it any more, for as long as it's here.", false, window)
	onClick(guiCreateButton(10, 452, 265, 36, "Sell it at Premium Cars", false, window), function()
		local car = getChosen()
		if not car or not readNumber(price) or not readNumber(stock) then
			return outputChatBox("Choose a car, and type the price and the stock.", 255, 0, 0)
		end
		triggerServerEvent("mall:car:add", resourceRoot, car.id, readNumber(price), readNumber(stock))
		closeLibrary()
	end)
	onClick(guiCreateButton(285, 452, 265, 36, "Cancel", false, window), closeLibrary)
	onClick(library.grid, function()
		if getChosen() then
			guiSetText(price, ("%.0f"):format(getChosen().price))
		end
	end)
	addEventHandler("onClientGUIChanged", library.search, fillLibrary, false)
	fillLibrary()
end)

---- The cars of the store

local function getSelected()
	for _, car in ipairs(gui.cars) do
		if car.id == gui.selected then
			return car
		end
	end
end

local function getPlaceName(place)
	return place > 0 and Mall.SHOWROOM.places[place].name or "Automatic"
end

local function showSelected()
	local car = getSelected()
	gui.isConfirming = false
	guiSetText(gui.remove, "Stop selling it")
	guiSetProperty(gui.remove, "NormalTextColour", NORMAL_COLOR)
	for _, element in ipairs({ gui.price, gui.stock, gui.place, gui.parts, gui.save, gui.remove }) do
		guiSetEnabled(element, car ~= nil)
	end
	guiSetText(gui.price, car and ("%.0f"):format(car.price) or "")
	guiSetText(gui.stock, car and tostring(car.stock) or "")
	guiComboBoxSetSelected(gui.place, car and car.place or 0)
	guiCheckBoxSetSelected(gui.parts, car and car.hasParts or false)
	setMessage(car and car.name .. ". Change what you want, then click on Save." or "Select a car in the list, or add one.")
end

local function fill()
	guiGridListClear(gui.grid)
	for _, car in ipairs(gui.cars) do
		local row = guiGridListAddRow(gui.grid)
		for column, text in ipairs({ car.name, formatMoney(car.price), car.stock, car.sold, formatMoney(car.turnover), getPlaceName(car.place), car.hasParts and "Yes" or "No" }) do
			guiGridListSetItemText(gui.grid, row, column, tostring(text), false, false)
		end
		if car.id == gui.selected then
			guiGridListSetSelectedItem(gui.grid, row, 1)
		end
	end
	showSelected()
end

local function closeWindow()
	if gui then
		closeLibrary()
		destroyElement(gui.window)
		gui = nil
		guiSetInputMode("allow_binds")
		MallTools.setCursor("cars", false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function openWindow()
	local window = MallTools.createWindow(820, 500, "Premium Cars")
	gui = { window = window, cars = {} }
	MallTools.setCursor("cars", true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)
	gui.grid = guiCreateGridList(10, 28, 800, 270, false, window)
	guiGridListSetSortingEnabled(gui.grid, false)
	for _, column in ipairs({ { "Car", 0.29 }, { "Price", 0.14 }, { "Stock", 0.08 }, { "Sold", 0.08 }, { "Customers paid", 0.15 }, { "In the showroom", 0.14 }, { "Parts", 0.07 } }) do
		guiGridListAddColumn(gui.grid, column[1], column[2])
	end
	gui.note = guiCreateLabel(12, 308, 796, 20, "", false, window)
	guiCreateLabel(12, 342, 70, 20, "Price in $", false, window)
	gui.price = guiCreateEdit(80, 338, 140, 26, "", false, window)
	guiCreateLabel(240, 342, 60, 20, "In stock", false, window)
	gui.stock = guiCreateEdit(300, 338, 70, 26, "", false, window)
	guiCreateLabel(390, 342, 70, 20, "Showroom", false, window)
	gui.place = guiCreateComboBox(460, 338, 170, 160, "", false, window)
	for place = 0, #Mall.SHOWROOM.places do
		guiComboBoxAddItem(gui.place, getPlaceName(place))
	end
	gui.parts = guiCreateCheckBox(650, 340, 160, 20, "Has body parts", false, false, window)
	local text = "Body parts of the game may not fit a Modloader car: turn them off if they look wrong. \"Automatic\" fills the empty places of the showroom, the most expensive cars first. "
		.. "The mall keeps 20% of what customers pay. If somebody of the staff has shown them the car, they get 5% out of that."
	guiLabelSetHorizontalAlign(guiCreateLabel(12, 376, 640, 60, text, false, window), "left", true)
	gui.save = guiCreateButton(10, 450, 190, 38, "Save", false, window)
	gui.remove = guiCreateButton(213, 450, 190, 38, "", false, window)

	onClick(gui.save, function()
		local car, price, stock = getSelected(), readNumber(gui.price), readNumber(gui.stock)
		if not price or not stock then
			return outputChatBox("Type the price and the stock.", 255, 0, 0)
		end
		triggerServerEvent("mall:car:change", resourceRoot, car.id, price, stock, math.max(0, guiComboBoxGetSelected(gui.place)), guiCheckBoxGetSelected(gui.parts))
	end)
	onClick(gui.remove, function()
		if gui.isConfirming then
			triggerServerEvent("mall:car:remove", resourceRoot, gui.selected)
			gui.selected = nil
		else
			gui.isConfirming = true
			guiSetText(gui.remove, "Click again")
			guiSetProperty(gui.remove, "NormalTextColour", CONFIRM_COLOR)
			setMessage("It goes back to the dealer that sold it before, with its old price and stock.")
		end
	end)
	onClick(guiCreateButton(417, 450, 190, 38, "Add a car...", false, window), function()
		triggerServerEvent("mall:car:library", resourceRoot)
	end)
	onClick(guiCreateButton(620, 450, 190, 38, "Close", false, window), closeWindow)
	onClick(gui.grid, function()
		local row = guiGridListGetSelectedItem(gui.grid)
		gui.selected = row and row ~= -1 and gui.cars[row + 1] and gui.cars[row + 1].id or nil
		showSelected()
	end)
end

addEvent("mall:car:management", true)
addEventHandler("mall:car:management", resourceRoot, function(cars)
	if not gui then
		if getElementData(localPlayer, "exclusiveGUI") then
			return outputChatBox("Close the other window first.", 255, 0, 0)
		end
		openWindow()
	end
	gui.cars = cars
	fill()
end)

addCommandHandler("mallcars", function()
	if gui then
		closeWindow()
	elseif getElementData(localPlayer, "loggedin") == 1 then
		triggerServerEvent("mall:car:manage", resourceRoot)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, closeWindow)
