--[[
	/vehlib: all vehicles of the server in a list, with the chosen one in 3D next to it. The staff change them here, and at
	a car dealer the customers see what is in stock.

	The left side shows one page: the list, the form of a vehicle (c_library_form.lua), Make Vehicle (c_make_vehicle.lua) or
	the number plates (plates/c_plate_tool.lua). The dealerships (c_dealerships.lua) take the whole screen. A page is
	{ draw, key, cancel, close, press, isFullView, hasDialog, update }. update is called when the vehicles have changed, and
	press for a click on the 3D view: it returns whether the page uses this click.
]]

VehicleLibrary = {}

local UI, COLORS = LibraryUI, LibraryUI.COLORS
local LEFT, PADDING = 600, 28 -- the left side and the space in it
local INNER = LEFT - PADDING * 2
local ROW = 66
local TEST_DRIVE_PRICE = 25
local DOORS = { [0] = "Normal", "Scissor", "Butterfly" }
local MODDED = { 122, 158, 206 }

local FILTERS = {
	{ "All", function() return true end },
	{ "Enabled", function(entry) return entry.isEnabled end },
	{ "Off", function(entry) return not entry.isEnabled end },
	{ "In a shop", function(entry) return entry.shop > 0 end },
	{ "Modloader", function(entry) return entry.isModded end },
}

local function byName(a, b)
	return a.name:lower() < b.name:lower()
end

local SORTINGS = {
	{ "changed", "Last changed", function(a, b) return a.changed > b.changed end },
	{ "name", "Name", byName },
	{ "expensive", "Highest price", function(a, b) return a.price > b.price end },
	{ "cheap", "Lowest price", function(a, b) return a.price < b.price end },
	{ "year", "Newest year", function(a, b) return a.year > b.year end },
	{ "id", "ID", function(a, b) return a.id < b.id end },
}

local library -- while the window is open: { entries, shown, selected, filter, sorting, search, ped, page, dialog, timer }

function VehicleLibrary.getDoors()
	return DOORS
end

function VehicleLibrary.formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

---- The vehicles

local function getShopName(shop)
	local shops = library.shops[shop]
	return shops and shops.nicename or "No shop"
end

local function createEntry(row)
	local model = tonumber(row.vehmtamodel) or 0
	local gameName = getVehicleNameFromModel(model)
	local entry = {
		id = tonumber(row.id), model = model, gameName = gameName and gameName ~= "" and gameName or "Unknown", row = row,
		name = ("%s %s"):format(row.vehbrand or "", row.vehmodel or ""), year = tonumber(row.vehyear) or 0,
		price = tonumber(row.vehprice) or 0, tax = tonumber(row.vehtax) or 0, stock = tonumber(row.stock) or 0,
		rate = tonumber(row.spawn_rate) or 0, shop = tonumber(row.spawnto) or 0, doors = tonumber(row.doortype) or 0,
		isEnabled = tostring(row.enabled) == "1", notes = tostring(row.notes or ""), changed = tostring(row.updatedate or row.createdate or ""),
		isModded = library.modded[model] == true,
	}
	entry.shopName = getShopName(entry.shop)
	entry.found = ("%d %s %d %s %d %s %s"):format(entry.id, entry.name, entry.year, entry.gameName, model, entry.shop > 0 and entry.shopName or "", entry.notes):lower()
	return entry
end

local function getSelected()
	return library.byID[library.selected]
end
VehicleLibrary.getSelected = getSelected

local function select(entry)
	library.selected = entry and entry.id
	library.isDeleting = false
	LibraryStudio.setColors()
	LibraryStudio.show(entry and entry.model)
end

-- Every word that was typed has to be in there somewhere.
local function updateShown()
	local words = split(library.search:lower(), " ") or {}
	local isWanted = library.ped and FILTERS[1][2] or FILTERS[library.filter][2]
	library.shown = {}
	for _, entry in ipairs(library.entries) do
		local isFound = isWanted(entry)
		for _, word in ipairs(words) do
			isFound = isFound and entry.found:find(word, 1, true) ~= nil
		end
		if isFound then
			table.insert(library.shown, entry)
		end
	end
	for _, sorting in ipairs(SORTINGS) do
		if sorting[1] == library.sorting then
			table.sort(library.shown, function(a, b)
				if sorting[3](a, b) ~= sorting[3](b, a) then
					return sorting[3](a, b)
				end
				return a.id < b.id
			end)
		end
	end
end

local function setEntries(rows, modded, selected)
	library.modded, library.shops = modded or {}, exports["carshop-system"]:getCarShops() or {}
	library.entries, library.byID = {}, {}
	for index, row in ipairs(rows) do
		local entry = createEntry(row)
		library.entries[index], library.byID[entry.id] = entry, entry
	end
	updateShown()
	select(library.byID[selected or library.selected] or library.shown[1])
	if library.page.update then
		library.page.update()
	end
end

function VehicleLibrary.getEntries()
	return library.entries
end

function VehicleLibrary.getEntry(id)
	return library.byID[id]
end

-- values: { shop, price, stock, rate, isEnabled }, as the server has saved them
function VehicleLibrary.changeEntry(id, values)
	local old = library and library.byID[id]
	if not old then
		return
	end
	local row = old.row
	row.spawnto, row.vehprice, row.stock, row.spawn_rate, row.enabled = values.shop, values.price, values.stock, values.rate, values.isEnabled and 1 or 0
	row.updatedby = getElementData(localPlayer, "account:id")
	local entry = createEntry(row)
	library.byID[id] = entry
	for index, other in ipairs(library.entries) do
		if other == old then
			library.entries[index] = entry
		end
	end
	updateShown()
	if library.page.update then
		library.page.update()
	end
end

-- For a few seconds next to the vehicle
function VehicleLibrary.showMessage(text)
	if library then
		library.message, library.messageEnd = text, getTickCount() + 6000
	end
end

local function getUsername(id)
	id = tonumber(id)
	return id and id > 0 and exports.cache:getUsernameFromId(id) or "nobody"
end

---- Ranks

-- What this player may do with the library, the server checks it again.
local function getRights()
	local integration = exports.integration
	local canEdit = integration:isPlayerVehicleConsultant(localPlayer) or integration:isPlayerLeadAdmin(localPlayer)
	local canTest = canEdit or integration:isPlayerTrialAdmin(localPlayer) or integration:isPlayerVCTMember(localPlayer)
	return {
		canEdit = canEdit, canTest = canTest,
		canMake = integration:isPlayerAdmin(localPlayer) or integration:isPlayerLeadScripter(localPlayer) or integration:isPlayerVehicleConsultant(localPlayer),
	}
end

---- The list

local function drawTag(text, x, y, color)
	local width = UI.getTextWidth(text, 9) + 16
	UI.box(x - width, y, width, 20, color, 45, 10)
	UI.text(text, x - width + 2, y, width - 4, 20, color, 9, "center")
	return x - width - 6
end

local function drawRow(index, x, y, width)
	local entry = library.shown[index]
	local isSelected = entry.id == library.selected
	local isHovered = UI.area(x, y, width, ROW - 6, function() select(entry) end)
	UI.box(x, y, width, ROW - 6, isSelected and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
	if isSelected then
		UI.rectangle(x, y + 12, 4, ROW - 30, COLORS.accent)
	end
	UI.text(entry.name, x + 18, y + 7, width - 170, 25, COLORS.text, 12)
	UI.text(VehicleLibrary.formatMoney(entry.price), x, y + 7, width - 16, 25, COLORS.text, 12, "right")
	local right = x + width - 16
	if not library.ped then
		if not entry.isEnabled then
			right = drawTag("Off", right, y + 33, COLORS.danger)
		end
		if entry.isModded then
			right = drawTag("Modloader", right, y + 33, MODDED)
		end
	end
	local details = library.ped and ("%d, %d in stock"):format(entry.year, entry.stock)
		or ("%d, %s%s"):format(entry.year, entry.gameName, entry.shop > 0 and (", %s (%d)"):format(entry.shopName, entry.stock) or "")
	UI.text(details, x + 18, y + 31, right - x - 28, 23, COLORS.soft, 10)
end

local function drawList()
	local x, y = PADDING, 26
	UI.text(library.ped and "What we have in stock" or "Vehicle Library", x, y, INNER, 36, COLORS.text, 19)
	UI.text(("%d of %d vehicles"):format(#library.shown, #library.entries), x, y + 4, INNER, 32, COLORS.soft, 10, "right")
	y = y + 52

	local search = UI.field("list:search", x, y, INNER, 42, { placeholder = "Search: name, year, shop, ID...", length = 60, isFocused = true })
	if search ~= library.search then
		library.search = search
		updateShown()
		UI.scrollTo("vehicles", 0)
	end
	y = y + 54

	local left = x
	if not library.ped then
		for index, filter in ipairs(FILTERS) do
			left = left + UI.chip(filter[1], left, y, 30, library.filter == index, function()
				library.filter = index
				updateShown()
				UI.scrollTo("vehicles", 0)
			end) + 6
		end
	end
	UI.dropdown("sorting", x + INNER - 160, y - 2, 160, 34, library.sortings, library.sorting, function(value)
		library.sorting = value
		updateShown()
		UI.scrollTo("vehicles", 0)
	end)
	y = y + 46

	local bottom = UI.height - (library.ped and 28 or 84)
	if #library.shown == 0 then
		UI.paragraph(#library.entries == 0 and "There is nothing here at the moment." or "No vehicle fits. Try fewer words or another filter.", x, y + 40, INNER, 60, COLORS.soft, 11, "center")
	end
	UI.list("vehicles", x, y, INNER, bottom - y, ROW, #library.shown, drawRow)

	if not library.ped then
		local width = (INNER - 30) / 4
		y = UI.height - 66
		UI.button("+ New vehicle", x, y, width, 42, VehicleLibrary.openForm, "accent", not library.rights.canEdit)
		UI.button("Dealerships", x + width + 10, y, width, 42, VehicleLibrary.openDealerships, "accent", not library.rights.canEdit)
		UI.button("Refresh", x + (width + 10) * 2, y, width, 42, VehicleLibrary.refresh)
		UI.button("Restart shops", x + (width + 10) * 3, y, width, 42, function()
			triggerServerEvent("vehlib:refreshcarshops", localPlayer)
			UI.playSound(true)
		end, nil, not library.rights.canTest)
	end
end

local function pressListKey(key)
	local step = key == "arrow_d" and 1 or key == "arrow_u" and -1
	if step then
		for index, entry in ipairs(library.shown) do
			if entry.id == library.selected then
				select(library.shown[index + step] or entry)
				return
			end
		end
		select(library.shown[1])
	end
end

local LIST = { draw = drawList, key = pressListKey }

---- The chosen vehicle, on the right side

local function drawFacts(facts, x, y, width, columns)
	for index, fact in ipairs(facts) do
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		local left, top = x + column * width / columns, y + row * 52
		UI.text(fact[1], left, top, width / columns - 12, 18, COLORS.soft, 9)
		UI.text(fact[2], left, top + 18, width / columns - 12, 22, fact[3] or COLORS.text, 11)
	end
end

local function getOrderKey()
	return "carshop:grotti:orderedvehicle:" .. tostring(getElementData(library.ped, "carshop"))
end

local function drawDealerButtons(entry, x, y, width)
	local ped = library.ped
	local half = (width - 10) / 2
	UI.button(("Test drive ($%d)"):format(TEST_DRIVE_PRICE), x, y, half, 42, function()
		closeLibrary()
		UI.playSound(true)
		triggerServerEvent("vehicle-manager:handling:createTestVehicle", localPlayer, entry.id, ped, false)
	end, "accent")
	if getElementData(localPlayer, getOrderKey()) then
		UI.button("Cancel my order", x + half + 10, y, half, 42, function()
			triggerServerEvent("vehicle-manager:handling:orderVehicle:cancel", localPlayer, getElementData(ped, "carshop"))
			triggerServerEvent("shop:storeKeeperSay", localPlayer, localPlayer, "Sure!", getElementData(ped, "name"))
			closeLibrary()
			UI.playSound(true)
		end)
	else
		UI.button("Order this vehicle", x + half + 10, y, half, 42, function()
			triggerServerEvent("vehicle-manager:handling:orderVehicle", localPlayer, entry.id, ped)
			closeLibrary()
			UI.playSound(true)
		end)
	end
end

local function openHandling(entry)
	exports.global:fadeToBlack()
	setTimer(triggerServerEvent, 1000, 1, "vehicle-manager:handling:createTestVehicle", localPlayer, entry.id, nil, true)
	closeLibrary()
end

local function askDelete(entry)
	local creator = getUsername(entry.row.createdby)
	if creator ~= getElementData(localPlayer, "account:username") and not exports.integration:isPlayerVehicleConsultant(localPlayer) then
		VehicleLibrary.showMessage("You can only delete vehicles that you added. Ask " .. creator .. ".")
		return UI.playSound(false)
	end
	library.isDeleting = true
end

local function drawStaffButtons(entry, x, y, width)
	local rights = library.rights
	if entry.hasPlates == nil then
		entry.hasPlates = exports.vehicle:hasVehiclePlates(entry.model) == true
	end
	local buttons = {
		{ "Edit", function() VehicleLibrary.openForm(entry) end, "accent", not rights.canEdit },
		{ "Make vehicle", function() VehicleLibrary.openMake(entry) end, nil, not rights.canMake },
		{ "Handling", function() openHandling(entry) end, nil, not rights.canTest },
		{ "Plates", function() VehicleLibrary.openPlates(entry) end, nil, not rights.canEdit or not entry.hasPlates },
		{ "Copy", function() VehicleLibrary.openForm(entry, true) end, nil, not rights.canEdit },
		{ "Delete", function() askDelete(entry) end, "danger", not rights.canEdit },
	}
	local size = (width - 10 * (#buttons - 1)) / #buttons
	for index, button in ipairs(buttons) do
		UI.button(button[1], x + (index - 1) * (size + 10), y, size, 42, button[2], button[3], button[4])
	end
end

-- Returns how much of the screen is covered below.
local function drawDetails()
	local x, width = LEFT + 36, UI.width - LEFT - 72
	UI.button("Close (Esc)", UI.width - 160, 26, 132, 38, closeLibrary)
	local entry = getSelected()
	if library.page ~= LIST or not entry then
		return 0
	end
	UI.text(entry.name, x, 24, width - 150, 44, COLORS.text, 24)
	UI.text(("%d, %s (%d), ID %d"):format(entry.year, entry.gameName, entry.model, entry.id), x, 66, width - 150, 26, COLORS.soft, 11)

	local isStaff = not library.ped
	local height = isStaff and 262 or 176
	local left, top, inner = x - 8, UI.height - height - 28, width + 16
	UI.box(left, top, inner, height, COLORS.panel, 236, 12)
	left, inner = left + 24, inner - 48
	UI.text(VehicleLibrary.formatMoney(entry.price), left, top + 12, inner, 40, COLORS.accent, 21)
	if library.message and getTickCount() < library.messageEnd then
		UI.text(library.message, left + 200, top + 12, inner - 200, 40, COLORS.warning, 11, "right")
	else
		UI.text("Turn it with the mouse. The wheel zooms.", left + 200, top + 12, inner - 200, 40, COLORS.soft, 10, "right")
	end

	if isStaff then
		local row = entry.row
		drawFacts({
			{ "Tax", VehicleLibrary.formatMoney(entry.tax) },
			{ "Shop", entry.shopName },
			{ "In stock", tostring(entry.stock) },
			{ "Chance to appear", tostring(entry.rate) },
			{ "Status", entry.isEnabled and "Enabled" or "Off", entry.isEnabled and COLORS.good or COLORS.danger },
			{ "Doors", DOORS[entry.doors] or DOORS[0] },
			{ "Added by", ("%s, %s"):format(getUsername(row.createdby), tostring(row.createdate or "-"):sub(1, 10)) },
			{ "Changed by", ("%s, %s"):format(getUsername(row.updatedby), tostring(row.updatedate or "-"):sub(1, 10)) },
		}, left, top + 60, inner, 4)
		UI.text(entry.notes ~= "" and "Notes: " .. entry.notes:gsub("%s+", " ") or "No notes", left, top + 164, inner, 24, COLORS.soft, 10)
		drawStaffButtons(entry, left, top + height - 60, inner)
	else
		drawFacts({
			{ "Tax", VehicleLibrary.formatMoney(entry.tax) }, { "In stock", tostring(entry.stock) },
			{ "Year", tostring(entry.year) }, { "Doors", DOORS[entry.doors] or DOORS[0] },
		}, left, top + 60, inner, 4)
		drawDealerButtons(entry, left, top + height - 60, inner)
	end
	return (height + 28) / UI.height
end

local function drawDelete()
	local entry = getSelected()
	UI.startDialog()
	local width, height = 460, 210
	local x, y = (UI.width - width) / 2, (UI.height - height) / 2
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	UI.text("Delete this vehicle?", x + 28, y + 22, width - 56, 30, COLORS.text, 15)
	UI.paragraph(("%s (ID %d) leaves the library for good. This can't be undone."):format(entry.name, entry.id), x + 28, y + 64, width - 56, 60, COLORS.soft, 11)
	local half = (width - 66) / 2
	UI.button("Keep it", x + 28, y + height - 66, half, 42, function() library.isDeleting = false end)
	UI.button("Delete", x + 38 + half, y + height - 66, half, 42, function()
		triggerServerEvent("vehlib:deleteVehicle", localPlayer, entry.id)
		library.isDeleting = false
	end, "danger")
end

---- The window

local function draw()
	if library.page.isFullView then
		library.page.draw()
		LibraryStudio.update(0, 0)
		return
	end
	UI.rectangle(0, 0, LEFT, UI.height, COLORS.background, 250)
	library.page.draw(PADDING, INNER)
	local covered = drawDetails()
	if library.isDeleting then
		drawDelete()
	end
	LibraryStudio.update(LEFT / UI.width, covered)
end

local function pressKey(key)
	if key == "mouse_wheel_up" or key == "mouse_wheel_down" then
		LibraryStudio.zoom(key == "mouse_wheel_up" and -1 or 1)
	elseif key == "escape" then
		if library.isDeleting then
			library.isDeleting = false
		elseif library.page.cancel then
			library.page.cancel()
		else
			closeLibrary()
		end
	elseif not library.isDeleting and library.page.key then
		library.page.key(key)
	end
end

-- Turns the vehicle until the button is released.
function VehicleLibrary.turnVehicle(x, y)
	local lastX, lastY = x, y
	UI.drag(function(newX, newY)
		if newX ~= lastX or newY ~= lastY then
			LibraryStudio.turn(newX - lastX, newY - lastY)
			lastX, lastY = newX, newY
		end
	end)
end

-- A click next to the panels
local function press(x, y)
	if x >= LEFT and not library.page.isFullView and not (library.page.press and library.page.press()) then
		VehicleLibrary.turnVehicle(x, y)
	end
end

local function hasDialog()
	return library.isDeleting or library.page.hasDialog ~= nil and library.page.hasDialog()
end

function VehicleLibrary.setPage(page)
	local old = library.page
	library.page = page or LIST
	if old.close and old ~= library.page then
		old.close()
	end
	if not page then
		select(getSelected())
	end
end

function VehicleLibrary.isOpen()
	return library ~= nil
end

function VehicleLibrary.getShops()
	return library.shops
end

function VehicleLibrary.refresh()
	triggerServerEvent("vehlib:sendLibraryToClient", localPlayer, localPlayer)
end

function closeLibrary()
	if not library then
		return
	end
	killTimer(library.timer)
	if library.page.close then
		library.page.close()
	end
	UI.close()
	LibraryStudio.close()
	library = nil
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

-- rows: from the database. ped: the dealer, or nothing for the staff. modded: { [model] = true } for the Modloader cars.
-- selected: the ID of the vehicle that was just saved.
addEvent("vehlib:showLibrary", true)
addEventHandler("vehlib:showLibrary", localPlayer, function(rows, ped, modded, selected)
	if not rows then
		return outputChatBox("The vehicles couldn't be loaded from the database.", 255, 100, 100)
	elseif library and library.ped == ped then
		setEntries(rows, modded, selected)
		if selected then
			VehicleLibrary.setPage()
		end
		return
	end
	closeLibrary()
	if getElementData(localPlayer, "exclusiveGUI") or isPedDead(localPlayer) then
		return outputChatBox("Close the other window first.", 255, 194, 14)
	end
	library = {
		ped = ped, page = LIST, filter = 1, sorting = ped and "cheap" or "changed", search = "", sortings = {}, rights = getRights(),
		dimension = getElementDimension(localPlayer),
	}
	for index, sorting in ipairs(SORTINGS) do
		library.sortings[index] = { sorting[1], sorting[2] }
	end
	setElementData(localPlayer, "exclusiveGUI", true, false)
	LibraryStudio.open()
	setEntries(rows, modded, selected)
	UI.open({ draw = draw, key = pressKey, press = press, hasDialog = hasDialog })
	library.timer = setTimer(function()
		if isPedDead(localPlayer) or getElementData(localPlayer, "loggedin") ~= 1 or getElementDimension(localPlayer) ~= library.dimension then
			closeLibrary()
		end
	end, 500, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	closeLibrary()
end)

---- Used by other files of this resource

function playError()
	playSoundFrontEnd(4)
end

function playSuccess()
	playSoundFrontEnd(13)
end

function guiComboBoxAdjustHeight(combobox, itemcount)
	local width = guiGetSize(combobox, false)
	return guiSetSize(combobox, width, itemcount * 20 + 20, false)
end
