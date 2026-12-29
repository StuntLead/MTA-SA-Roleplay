--[[
	The form of the vehicle library: a new vehicle, changing one, or a copy. The chosen model is shown in 3D right away.
]]

local UI, COLORS = LibraryUI, LibraryUI.COLORS
local FIELD = 42
local GROUPS = {
	Bike = "Bike", BMX = "Bicycle", Quad = "Quad", Automobile = "Car, van or truck", Plane = "Plane", Helicopter = "Helicopter", Boat = "Boat",
	Train = "Train", Trailer = "Trailer", ["Monster Truck"] = "Monster truck",
}

local form -- { entry, isCopy, isRegistration, model, shop, doors, isEnabled, errors, notes, isSaving }
local models -- all vehicles of the game: { model, name, group, found }

local FORM, MODELS

local function getModels()
	if not models then
		models = {}
		for model = 400, 611 do
			local name = getVehicleNameFromModel(model)
			if name and name ~= "" then
				local group = GROUPS[getVehicleType(model)] or "Vehicle"
				table.insert(models, { model = model, name = name, group = group, found = (name .. " " .. model .. " " .. group):lower() })
			end
		end
		table.sort(models, function(a, b) return a.name < b.name end)
	end
	return models
end
VehicleLibrary.getModels = getModels

local function close()
	UI.removeFields("form:")
	UI.removeFields("models:")
	form = nil
	VehicleLibrary.setPage()
end

---- Choosing the model of the game

local function drawModels(x, width)
	UI.button("< Back", x, 26, 96, 36, function() VehicleLibrary.setPage(FORM) end)
	UI.text("Model of the game", x + 112, 26, width - 112, 36, COLORS.text, 17)
	local search = UI.field("models:search", x, 78, width, FIELD, { placeholder = "Search: name, number or kind...", isFocused = true }):lower()
	if search ~= form.modelSearch then
		form.modelSearch, form.shownModels = search, {}
		for _, entry in ipairs(getModels()) do
			if entry.found:find(search, 1, true) then
				table.insert(form.shownModels, entry)
			end
		end
		UI.scrollTo("models", 0)
	end
	UI.list("models", x, 134, width, UI.height - 162, 50, #form.shownModels, function(index, left, y, rowWidth)
		local entry = form.shownModels[index]
		local isHovered = UI.area(left, y, rowWidth, 44, function()
			form.model = entry.model
			form.errors.model = nil
			VehicleLibrary.setPage(FORM)
		end)
		UI.box(left, y, rowWidth, 44, entry.model == form.model and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
		UI.text(entry.name, left + 16, y, rowWidth - 200, 44, COLORS.text, 12)
		UI.text(entry.group .. ", " .. entry.model, left, y, rowWidth - 16, 44, COLORS.soft, 10, "right")
		if isHovered then
			LibraryStudio.show(entry.model)
		end
	end)
end

---- The form

local function save()
	if form.isSaving then
		return
	end
	local errors, values = {}, form.values
	local data = {
		mtaModel = form.model, brand = values.brand, model = values.name, year = tonumber(values.year), price = tonumber((values.price:gsub("[%$,%s]", ""))),
		tax = tonumber((values.tax:gsub("[%$,%s]", ""))), stock = tonumber(values.stock), rate = tonumber(values.rate), note = values.notes,
		spawnto = form.shop, doortype = form.doors, enabled = form.isEnabled, update = form.entry ~= nil and not form.isCopy, id = form.entry and form.entry.id,
	}
	local function check(key, isRight, text)
		if not isRight then
			errors[key] = text
			errors.first = errors.first or text
		end
	end
	local function isBetween(number, lowest, highest)
		return number and number >= lowest and number <= highest and number == math.floor(number)
	end
	check("model", data.mtaModel, "Choose the model of the game.")
	check("brand", data.brand:find("%S"), "Type the brand.")
	check("name", data.model:find("%S"), "Type the name of the model.")
	check("year", isBetween(data.year, 1001, 2999), "The year has 4 digits.")
	check("price", isBetween(data.price, 1, 2000000000), "The price is a whole number above 0.")
	check("tax", isBetween(data.tax, 0, 2000000000), "The tax is a whole number, 0 for none.")
	check("stock", isBetween(data.stock, 0, 1000000), "The stock is a whole number, 0 for none.")
	check("rate", isBetween(data.rate, 0, 100), "The chance is a number from 0 to 100.")
	form.errors = errors
	if errors.first then
		return UI.playSound(false)
	end
	if form.entry and values.notes == form.shortNotes then
		data.note = form.entry.notes -- as it was, with its line breaks
	end
	form.isSaving = true
	UI.playSound(true)
	triggerServerEvent("vehlib:createVehicle", localPlayer, data)
end

local function drawLabel(text, x, y, width, isWrong)
	UI.text(text, x, y, width, 20, isWrong and COLORS.danger or COLORS.soft, 10)
end

local function drawForm(x, width)
	local isNew = not form.entry
	UI.button("< Back", x, 26, 96, 36, close)
	UI.text(form.isRegistration and "Register a vehicle" or isNew and "New vehicle" or form.isCopy and "Copy of a vehicle" or "Edit vehicle " .. form.entry.id, x + 112, 26, width - 112, 36, COLORS.text, 17)

	local half, errors = (width - 16) / 2, form.errors
	local right = x + half + 16
	local y = 82
	local function drawField(key, label, left, fieldWidth, options)
		drawLabel(label, left, y, fieldWidth, errors[key])
		options.text, options.error = form.values[key], errors[key] ~= nil
		form.values[key] = UI.field("form:" .. key, left, y + 22, fieldWidth, FIELD, options)
	end

	drawLabel("Model of the game", x, y, width, errors.model)
	local canChoose = isNew or form.isCopy
	local isHovered = canChoose and UI.area(x, y + 22, width, FIELD, function() VehicleLibrary.setPage(MODELS) end)
	UI.box(x, y + 22, width, FIELD, errors.model and COLORS.danger or COLORS.line)
	UI.box(x + 1.5, y + 23.5, width - 3, FIELD - 3, isHovered and COLORS.row or COLORS.background, 255, 7)
	UI.text(form.model and ("%s (%d)"):format(getVehicleNameFromModel(form.model) or "?", form.model) or "Choose a model...", x + 12, y + 22, width - 110, FIELD, form.model and COLORS.text or COLORS.soft)
	UI.text(canChoose and "Choose" or "Stays the same", x, y + 22, width - 12, FIELD, canChoose and COLORS.accent or COLORS.soft, 10, "right")
	y = y + 78
	drawField("brand", "Brand", x, half, { placeholder = "Pegassi", length = 40, isFocused = form.isRegistration })
	drawField("name", "Model", right, half, { placeholder = "Infernus", length = 60, isFocused = isNew and not form.isRegistration })
	y = y + 78
	drawField("year", "Year", x, half, { placeholder = "2018", length = 4 })
	drawLabel("Doors", right, y, half)
	UI.dropdown("doors", right, y + 22, half, FIELD, form.doorItems, form.doors, function(value) form.doors = value end)
	y = y + 78
	drawField("price", "Price in $", x, half, { placeholder = "500000", length = 14 })
	drawField("tax", "Tax in $", right, half, { placeholder = "0", length = 14 })
	y = y + 78
	drawLabel("Sold at", x, y, half)
	UI.dropdown("shop", x, y + 22, half, FIELD, form.shopItems, form.shop, function(value) form.shop = value end)
	drawField("stock", "In stock", right, half, { placeholder = "0", length = 7 })
	y = y + 78
	drawField("rate", "Chance to appear at the shop, 0 to 100", x, half, { placeholder = "0", length = 3 })
	UI.toggle("Enabled", right, y + 29, half, form.isEnabled, function() form.isEnabled = not form.isEnabled end)
	y = y + 78
	drawField("notes", "Notes for the staff", x, width, { placeholder = "Nobody else sees them", length = 500 })
	y = y + 74

	UI.paragraph(errors.first or form.isEnabled and "" or "While it's off, the vehicle keeps the name and the handling of the normal game.", x, y, width, 40, errors.first and COLORS.danger or COLORS.soft, 10)
	UI.button("Cancel", x, UI.height - 66, half, 42, close)
	UI.button(form.isSaving and "Saving..." or form.isRegistration and "Register" or isNew and "Add vehicle" or form.isCopy and "Add copy" or "Save", right, UI.height - 66, half, 42, save, "accent", form.isSaving)
	LibraryStudio.show(form.model)
end

FORM = { draw = drawForm, cancel = close, key = function(key)
	if key == "enter" then
		save()
	end
end }
MODELS = { draw = drawModels, cancel = function() VehicleLibrary.setPage(FORM) end }

-- entry: the vehicle to change or to copy, nothing for a new one
function VehicleLibrary.openForm(entry, isCopy)
	if type(entry) ~= "table" then
		entry = nil -- from a button, which gives the position of the click
	end
	local notes = entry and entry.notes:gsub("%s+", " ") or ""
	form = {
		entry = entry, isCopy = isCopy, model = entry and entry.model, shop = entry and entry.shop or 0, doors = entry and entry.doors or 0,
		isEnabled = entry and entry.isEnabled or false, errors = {}, shortNotes = notes, doorItems = {}, shopItems = { { 0, "No shop" } },
		values = {
			brand = entry and tostring(entry.row.vehbrand or "") or "", name = entry and tostring(entry.row.vehmodel or "") or "",
			year = entry and tostring(entry.year) or "", price = entry and ("%.0f"):format(entry.price) or "", tax = entry and ("%.0f"):format(entry.tax) or "0",
			stock = entry and tostring(entry.stock) or "0", rate = entry and tostring(entry.rate) or "0", notes = notes,
		},
	}
	for value = 0, 2 do
		form.doorItems[value + 1] = { value, VehicleLibrary.getDoors()[value] }
	end
	for number, shop in ipairs(VehicleLibrary.getShops()) do
		table.insert(form.shopItems, { number, shop.nicename })
	end
	UI.removeFields("form:")
	VehicleLibrary.setPage(FORM)
end

-- vehicle: from getModels(). It starts as enabled, because the server uses the handling only then.
function VehicleLibrary.openRegistration(vehicle, isModded)
	VehicleLibrary.openForm()
	form.isRegistration, form.model, form.isEnabled = true, vehicle.model, true
	form.values.name = isModded and "" or vehicle.name
	local handling = getOriginalHandling and getOriginalHandling(vehicle.model)
	if handling and (tonumber(handling.monetary) or 0) >= 1 then
		form.values.price = ("%d"):format(handling.monetary) -- the price in the normal game
	end
end

-- The server has saved it, or not. When it has, it sends the new list too.
addEvent("vehlib:saved", true)
addEventHandler("vehlib:saved", resourceRoot, function(isSaved)
	if not form then
		return
	elseif isSaved then
		if form.isRegistration then
			VehicleLibrary.showMessage("Registered. Now you can set its handling.")
		end
		close()
	else
		form.isSaving = false
		form.errors = { first = "It wasn't saved. The reason is in the chat." }
		UI.playSound(false)
	end
end)
