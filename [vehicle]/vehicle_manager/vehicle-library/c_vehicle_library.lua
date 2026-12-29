--[[
	/vehlib: all vehicles of the server in a list, with the chosen one in 3D next to it. The staff change them here, and at
	a car dealer the customers see what is in stock.

	The left side shows one page: the list, the form of a vehicle (c_library_form.lua), Make Vehicle (c_make_vehicle.lua),
	the handling history (c_handling_history.lua) or the number plates (plates/c_plate_tool.lua). The dealerships (c_dealerships.lua) take the whole screen. A page is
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
	{ "Modloader", function(entry) return entry.isModded end, true }, -- also for the models that aren't registered
}

-- The second line of filters. One of the places and one of the doubles can be on together with a filter above.
local PLACES = {
	{ "In a shop", function(entry) return entry.shop > 0 end },
	{ "Not in a shop", function(entry) return entry.shop == 0 end },
}
-- Vehicles are doubles when they have the same value here, without a value never. Then the name of the group.
local DOUBLES = {
	{ "Duplicates", function(entry) return (entry.name:lower():gsub("[%s%p]", "")) end, "name", "The same name more than once. With 0 on the server nobody owns one.",
		"No duplicates. Every name is in the library only once." },
	{ "Same GTA model", function(entry) return tostring(entry.model) end, "gameName", "They look the same in the game, because they use the same model.",
		"Every vehicle has its own GTA model." },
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

local library -- while the window is open: { entries, shown, selected, filter, place, double, counts, sorting, search, ped, page, dialog, timer }
-- isUnregistered: the list shows the vehicles of the game that have no entry (models), and vehicle is the chosen one of them.

function VehicleLibrary.getDoors()
	return DOORS
end

function VehicleLibrary.formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

---- The vehicles

local function getShopName(shop)
	return shop > 0 and library.shops[shop].nicename or "No shop"
end

local function createEntry(row)
	local model = tonumber(row.vehmtamodel) or 0
	local gameName = getVehicleNameFromModel(model)
	local shop = tonumber(row.spawnto)
	local entry = {
		id = tonumber(row.id), model = model, gameName = gameName and gameName ~= "" and gameName or "Unknown", row = row,
		name = ("%s %s"):format(row.vehbrand or "", row.vehmodel or ""), year = tonumber(row.vehyear) or 0,
		price = tonumber(row.vehprice) or 0, tax = tonumber(row.vehtax) or 0, stock = tonumber(row.stock) or 0,
		rate = tonumber(row.spawn_rate) or 0, shop = library.shops[shop] and shop or 0, doors = tonumber(row.doortype) or 0,
		isEnabled = tostring(row.enabled) == "1", notes = tostring(row.notes or ""), changed = tostring(row.updatedate or row.createdate or ""),
		isModded = library.modded[model] == true, made = tonumber(row.made) or 0,
	}
	entry.shopName = getShopName(entry.shop)
	entry.found = ("%d %s %d %s %d %s %s"):format(entry.id, entry.name, entry.year, entry.gameName, model, entry.shop > 0 and entry.shopName or "", entry.notes):lower()
	return entry
end

local function getSelected()
	return library.byID[library.selected]
end
VehicleLibrary.getSelected = getSelected

local function showChosen()
	local chosen = library.vehicle or getSelected()
	library.isDeleting = false
	LibraryStudio.setColors()
	LibraryStudio.show(chosen and chosen.model)
end

local function select(entry)
	library.selected, library.vehicle = entry and entry.id, nil
	showChosen()
end

local function selectVehicle(vehicle)
	library.vehicle = vehicle
	showChosen()
end

-- entry.groups: { what it has in common with its doubles, for each of the DOUBLES }, false if there is no other one
local function findDoubles()
	for index, double in ipairs(DOUBLES) do
		local members = {}
		for _, entry in ipairs(library.entries) do
			local value = double[2](entry)
			members[value] = members[value] or {}
			table.insert(members[value], entry)
		end
		for value, entries in pairs(members) do
			for _, entry in ipairs(entries) do
				entry.groups = entry.groups or {}
				entry.groups[index] = value ~= "" and #entries > 1 and value
			end
		end
	end
end

-- Every word that was typed has to be in there somewhere.
local function hasWords(text, words)
	for _, word in ipairs(words) do
		if not text:find(word, 1, true) then
			return false
		end
	end
	return true
end

local function updateModels(words)
	library.models = {}
	for _, vehicle in ipairs(library.isUnregistered and VehicleLibrary.getModels() or {}) do
		local isFound = library.filter == 1 or library.modded[vehicle.model]
		if isFound and not library.isRegistered[vehicle.model] and hasWords(vehicle.found, words) then
			table.insert(library.models, vehicle)
		end
	end
end

-- The numbers on the filters tell how many each of them would show.
local function updateShown()
	local words = split(library.search:lower(), " ") or {}
	local isWanted = library.ped and FILTERS[1][2] or FILTERS[library.filter][2]
	library.shown, library.counts = {}, { places = {}, doubles = {} }
	for _, entry in ipairs(library.entries) do
		local isFound = isWanted(entry) and hasWords(entry.found, words)
		local isAtPlace = not library.place or PLACES[library.place][2](entry)
		local isDouble = not library.double or entry.groups[library.double] ~= false
		if isFound and isAtPlace and isDouble then
			table.insert(library.shown, entry)
		end
		for index, place in ipairs(PLACES) do
			library.counts.places[index] = (library.counts.places[index] or 0) + (isFound and isDouble and place[2](entry) and 1 or 0)
		end
		for index in ipairs(DOUBLES) do
			library.counts.doubles[index] = (library.counts.doubles[index] or 0) + (isFound and isAtPlace and entry.groups[index] and 1 or 0)
		end
	end
	updateModels(words)
	local group, groupName = library.double, library.double and DOUBLES[library.double][3]
	for _, sorting in ipairs(SORTINGS) do
		if sorting[1] == library.sorting then
			table.sort(library.shown, function(a, b)
				if group and a.groups[group] ~= b.groups[group] then -- doubles stand together
					local nameA, nameB = a[groupName]:lower(), b[groupName]:lower()
					return nameA < nameB or nameA == nameB and a.groups[group] < b.groups[group]
				elseif sorting[3](a, b) ~= sorting[3](b, a) then
					return sorting[3](a, b)
				end
				return a.id < b.id
			end)
		end
	end
end

local function setEntries(rows, modded, selected)
	library.modded, library.shops = modded or {}, exports["carshop-system"]:getCarShops() or {}
	library.entries, library.byID, library.isRegistered = {}, {}, {}
	for index, row in ipairs(rows) do
		local entry = createEntry(row)
		library.entries[index], library.byID[entry.id], library.isRegistered[entry.model] = entry, entry, true
	end
	findDoubles()
	updateShown()
	local vehicle = library.vehicle
	select(library.byID[selected or library.selected] or library.shown[1])
	if vehicle and not selected and not library.isRegistered[vehicle.model] then
		selectVehicle(vehicle)
	end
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
	findDoubles()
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
VehicleLibrary.getUsername = getUsername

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
	local entry, below = library.shown[index], library.shown[index + 1]
	local isSelected = entry.id == library.selected
	local group = library.double
	if group and below and below.groups[group] == entry.groups[group] then -- a bridge to the next one of the same group
		UI.rectangle(x + 24, y + ROW - 6, 60, 6, COLORS.accent)
	end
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
		or library.double and ("%d, %s, ID %d, %d on the server"):format(entry.year, entry.shopName, entry.id, entry.made)
		or ("%d, %s%s"):format(entry.year, entry.gameName, entry.shop > 0 and (", %s (%d)"):format(entry.shopName, entry.stock) or "")
	UI.text(details, x + 18, y + 31, right - x - 28, 23, COLORS.soft, 10)
end

local function drawModel(index, x, y, width)
	local vehicle = library.models[index]
	local isSelected = vehicle == library.vehicle
	local isHovered = UI.area(x, y, width, ROW - 6, function() selectVehicle(vehicle) end)
	UI.box(x, y, width, ROW - 6, isSelected and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
	if isSelected then
		UI.rectangle(x, y + 12, 4, ROW - 30, COLORS.accent)
	end
	UI.text(vehicle.name, x + 18, y + 7, width - 120, 25, COLORS.text, 12)
	UI.text(vehicle.model, x, y + 7, width - 16, 25, COLORS.soft, 12, "right")
	UI.text(vehicle.group, x + 18, y + 31, width - 160, 23, COLORS.soft, 10)
	if library.modded[vehicle.model] then
		drawTag("Modloader", x + width - 16, y + 33, MODDED)
	end
end

local function changeFilters(filter, place, double, isUnregistered)
	library.filter, library.place, library.double, library.isUnregistered = filter, place, double, isUnregistered
	updateShown()
	selectVehicle(library.models[1])
	UI.scrollTo("vehicles", 0)
end

-- A second click turns a filter off, and All turns off everything. Returns where the first line ends.
local function drawFilters(x, y)
	local left = x
	for index, filter in ipairs(FILTERS) do
		local isOn = library.filter == index and (index > 1 or not library.place and not library.double and not library.isUnregistered)
		left = left + UI.chip(filter[1], left, y, 30, isOn, function()
			if index == 1 then
				changeFilters(1)
			else
				changeFilters(isOn and 1 or index, library.place, library.double, library.isUnregistered and filter[3])
			end
		end) + 6
	end
	left = left + UI.chip("Not registered", left, y, 30, library.isUnregistered, function()
		changeFilters(FILTERS[library.filter][3] and library.filter or 1, nil, nil, not library.isUnregistered)
	end)
	local finish = left
	left, y = x, y + 38
	for index, place in ipairs(PLACES) do
		local isOn = library.place == index
		left = left + UI.chip(("%s  %d"):format(place[1], library.counts.places[index] or 0), left, y, 30, isOn, function()
			changeFilters(library.filter, not isOn and index or nil, library.double)
		end) + 6
	end
	for index, double in ipairs(DOUBLES) do
		local isOn = library.double == index
		left = left + UI.chip(("%s  %d"):format(double[1], library.counts.doubles[index] or 0), left, y, 30, isOn, function()
			changeFilters(library.filter, library.place, not isOn and index or nil)
		end) + 6
	end
	local hint = library.double and DOUBLES[library.double][4] or library.isUnregistered and "In the game, but without an entry here. The number is the GTA model."
	if hint then
		UI.text(hint, x, y + 36, INNER, 22, COLORS.soft, 10)
	end
	return finish
end

local function drawNothing(x, y)
	local text = "No vehicle fits. Try fewer words or another filter."
	if library.isUnregistered then
		text = library.search ~= "" and "Nothing left that fits. So it's registered already, or the game has another name for it."
			or library.filter > 1 and "Every vehicle with an own model is registered." or "Every vehicle of the game is registered."
	elseif #library.entries == 0 then
		text = "There is nothing here at the moment."
	elseif library.double and library.search == "" and library.filter == 1 and not library.place then
		text = DOUBLES[library.double][5]
	end
	UI.paragraph(text, x, y + 40, INNER, 60, COLORS.soft, 11, "center")
end

local function drawList()
	local x, y = PADDING, 26
	UI.text(library.ped and "What we have in stock" or "Vehicle Library", x, y, INNER, 36, COLORS.text, 19)
	UI.text(library.isUnregistered and ("%d not registered"):format(#library.models) or ("%d of %d vehicles"):format(#library.shown, #library.entries), x, y + 4, INNER, 32, COLORS.soft, 10, "right")
	y = y + 52

	local search = UI.field("list:search", x, y, INNER, 42, { placeholder = "Search: name, year, shop, ID...", length = 60, isFocused = true })
	if search ~= library.search then
		library.search = search
		updateShown()
		UI.scrollTo("vehicles", 0)
	end
	y = y + 54

	local finish = library.ped and x or drawFilters(x, y)
	if not library.isUnregistered then
		local width = math.min(160, x + INNER - finish - 10)
		UI.dropdown("sorting", x + INNER - width, y - 2, width, 34, library.sortings, library.sorting, function(value)
			library.sorting = value
			updateShown()
			UI.scrollTo("vehicles", 0)
		end)
	end
	y = y + (library.ped and 46 or (library.double or library.isUnregistered) and 108 or 84)

	local bottom = UI.height - (library.ped and 28 or 84)
	local count = library.isUnregistered and #library.models or #library.shown
	if count == 0 then
		drawNothing(x, y)
	end
	UI.list("vehicles", x, y, INNER, bottom - y, ROW, count, library.isUnregistered and drawModel or drawRow)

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
		local list, chosen, choose = library.shown, getSelected(), select
		if library.isUnregistered then
			list, chosen, choose = library.models, library.vehicle, selectVehicle
		end
		for index, item in ipairs(list) do
			if item == chosen then
				choose(list[index + step] or item)
				return
			end
		end
		choose(list[1])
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

-- A vehicle of the game without an entry
local function drawUnregistered(vehicle, x, width)
	local isModded = library.modded[vehicle.model]
	UI.text(vehicle.name, x, 24, width - 150, 44, COLORS.text, 24)
	UI.text(("%s, GTA model %d%s"):format(vehicle.group, vehicle.model, isModded and ", with an own model from the Modloader" or ""), x, 66, width - 150, 26, COLORS.soft, 11)

	local height = 150
	local left, top, inner = x - 8, UI.height - height - 28, width + 16
	UI.box(left, top, inner, height, COLORS.panel, 236, 12)
	left, inner = left + 24, inner - 48
	UI.text("Not registered yet", left, top + 12, inner, 40, COLORS.warning, 17)
	UI.text("It has the name and the handling of the normal game. Register it, then you can set its handling.", left, top + 52, inner, 26, COLORS.soft, 11)
	UI.button("Register", left, top + height - 60, 200, 42, function()
		VehicleLibrary.openRegistration(vehicle, isModded)
	end, "accent", not library.rights.canEdit)
	return (height + 28) / UI.height
end

-- Returns how much of the screen is covered below.
local function drawDetails()
	local x, width = LEFT + 36, UI.width - LEFT - 72
	UI.button("Close (Esc)", UI.width - 160, 26, 132, 38, closeLibrary)
	local entry = getSelected()
	if library.page == LIST and library.vehicle then
		return drawUnregistered(library.vehicle, x, width)
	elseif library.page ~= LIST or not entry then
		return 0
	end
	UI.text(entry.name, x, 24, width - 150, 44, COLORS.text, 24)
	local isStaff = not library.ped
	UI.text(("%d, %s (%d), ID %d%s"):format(entry.year, entry.gameName, entry.model, entry.id, isStaff and (", %d on the server"):format(entry.made) or ""),
		x, 66, width - 150, 26, COLORS.soft, 11)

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
		UI.text(entry.notes ~= "" and "Notes: " .. entry.notes:gsub("%s+", " ") or "No notes", left, top + 164, inner - 190, 24, COLORS.soft, 10)
		UI.button("Handling history", left + inner - 170, top + 158, 170, 34, function() VehicleLibrary.openHistory(entry) end)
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
	local width, height = 460, entry.made > 0 and 250 or 210
	local x, y = (UI.width - width) / 2, (UI.height - height) / 2
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	UI.text("Delete this vehicle?", x + 28, y + 22, width - 56, 30, COLORS.text, 15)
	UI.paragraph(("%s (ID %d) leaves the library for good. This can't be undone."):format(entry.name, entry.id), x + 28, y + 64, width - 56, 60, COLORS.soft, 11)
	if entry.made > 0 then
		UI.paragraph(("There %s of it on the server. They lose their name and handling."):format(entry.made == 1 and "is 1 vehicle" or "are " .. entry.made .. " vehicles"),
			x + 28, y + 118, width - 56, 50, COLORS.warning, 11)
	end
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
		showChosen()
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
