-- The file of a person: photo, facts, warrant, and tabs with everything else.

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local SIDE, GAP = 300, 24
local TYPE_RATING = 7
local PILOT_LICENSES = { "ARC", "Airport Driving Permit", "ROT", "SER", "MER", "TER", "Typerating", "CFI", "CPL" }
local AIRCRAFT = { 592, 577, 511, 548, 512, 593, 425, 520, 417, 487, 553, 488, 497, 563, 476, 447, 519, 460, 469, 513 }

local person, tab, isLoading
local pilotPart = "licenses"

local function load(id)
	isLoading = true
	Mdc.ask("person", { id = id }, function(result, problem)
		isLoading = false
		if result then
			person = result
		else
			Mdc.notify(problem, true)
		end
	end)
end

local function reload()
	load(person.id)
end

local function getText(value)
	value = value and tostring(value) or ""
	return (value == "" or value == "Unknown") and "Unknown" or value
end

local function getValue(value) -- for a form
	value = value and tostring(value) or ""
	return value == "Unknown" and "" or value
end

---- Changing the file

local function editPerson()
	Mdc.form({ title = "Edit the file of " .. person.name, button = "Save", fields = {
		{ id = "dob", label = "Date of birth", value = getValue(person.dob), length = 30 },
		{ id = "ethnicity", label = "Ethnicity", value = getValue(person.ethnicity), length = 40 },
		{ id = "phone", label = "Phone number", value = getValue(person.phone), length = 20 },
		{ id = "occupation", label = "Occupation", value = getValue(person.occupation), length = 60 },
		{ id = "address", label = "Address", value = getValue(person.address), length = 80 },
	}, run = function(values)
		values.id = person.id
		Mdc.send("savePerson", values, "The file was saved.", reload)
	end })
end

local function editWarrant()
	Mdc.form({ title = person.isWanted and "Change the warrant" or "Warrant for " .. person.name, button = person.isWanted and "Save" or "Issue the warrant", fields = {
		{ id = "details", label = "Wanted for", kind = "memo", value = person.isWanted and person.wantedDetails or "", length = 250, placeholder = "What did this person do?" },
	}, run = function(values)
		Mdc.send("saveWarrant", { id = person.id, isWanted = true, details = values.details }, "The warrant is active.", reload)
	end })
end

local function removeWarrant()
	Mdc.confirm("Remove the warrant", person.name .. " will not be wanted anymore.", "Remove", function()
		Mdc.send("saveWarrant", { id = person.id, isWanted = false, details = person.wantedDetails }, "The warrant was removed.", reload)
	end)
end

local function addCrime()
	Mdc.form({ title = "New crime for " .. person.name, button = "Add", fields = {
		{ id = "crime", label = "What happened", kind = "memo", length = 250 },
		{ id = "punishment", label = "Punishment", length = 250, placeholder = "For example a fine or the time in prison" },
	}, run = function(values)
		values.id = person.id
		Mdc.send("addCrime", values, "The crime was added.", reload)
	end })
end

local function editNotes(name, notes)
	Mdc.form({ title = "Notes about " .. person.name, button = "Save", fields = {
		{ id = "notes", label = "Everything that other officers should know", kind = "memo", value = getValue(notes), length = 4000 },
	}, run = function(values)
		values.id = person.id
		Mdc.send(name, values, "The notes were saved.", reload)
	end })
end

local function addPilotEvent()
	Mdc.form({ title = "New pilot event", button = "Add", fields = {
		{ id = "crime", label = "What happened", kind = "memo", length = 250 }, { id = "punishment", label = "Punishment", length = 250 },
	}, run = function(values)
		values.id = person.id
		Mdc.send("addPilotEvent", values, "The event was added.", reload)
	end })
end

local function addPilotLicense()
	local licenses, aircraft = {}, {}
	for index, name in ipairs(PILOT_LICENSES) do
		licenses[index] = { index, name }
	end
	for index, model in ipairs(AIRCRAFT) do
		aircraft[index] = { model, getVehicleNameFromModel(model) }
	end
	Mdc.form({ title = "New pilot license", button = "Issue", fields = {
		{ id = "license", label = "License", kind = "choice", items = licenses, value = 1 },
		{ id = "aircraft", label = "Aircraft", kind = "choice", items = aircraft, value = AIRCRAFT[1], isVisible = function(values) return values.license == TYPE_RATING end },
	}, run = function(values)
		Mdc.send("addPilotLicense", { id = person.id, license = values.license, aircraft = values.aircraft }, "The license was issued.", reload)
	end })
end

-- Asks first, and then removes an entry with this question for the server.
local function remove(title, text, name, data)
	Mdc.confirm(title, text, "Delete", function()
		data.id = person.id
		Mdc.send(name, data, "It was deleted.", reload)
	end)
end

---- Tabs

-- Rows with a title, a text below it and something at the right side. getRow returns { title, text, right, color, action, onRemove }.
local function drawRows(id, area, entries, empty, getRow)
	if #entries == 0 then
		return Mdc.drawEmpty(empty, area)
	end
	UI.list(id, area.x, area.y, area.width, area.height, 64, #entries, function(index, x, y, width)
		local row = getRow(entries[index])
		local isHovered = row.action and UI.area(x, y, width, 58, row.action)
		UI.box(x, y, width, 58, isHovered and COLORS.hover or COLORS.row)
		local right = row.onRemove and 54 or 14
		UI.text(row.title, x + 16, y + 6, width - 240, 26, COLORS.text, 11)
		UI.text(row.text or "", x + 16, y + 30, width - 240, 22, row.color or COLORS.soft, 10)
		UI.text(row.right or "", x + width - 230 - right, y + 6, 230, 26, COLORS.soft, 10, "right")
		UI.text(row.below or "", x + width - 230 - right, y + 30, 230, 22, COLORS.soft, 10, "right")
		if row.onRemove then
			UI.iconButton(ICONS.trash, x + width - 46, y + 11, 36, row.onRemove)
		end
	end)
end

local function drawNotes(area, notes, canEdit, onEdit)
	local text = notes and tostring(notes) or ""
	local lines = UI.wrap(text == "" and "There are no notes." or text, area.width - 30, 11)
	UI.list("notes", area.x, area.y, area.width, area.height - 54, 23, #lines, function(index, x, y, width)
		UI.text(lines[index][1], x + 6, y, width + 10, 23, COLORS.text, 11)
	end)
	if canEdit then
		UI.button("Edit notes", area.x, area.y + area.height - 42, 150, 42, onEdit)
	end
end

local TABS = {
	{ id = "crimes", name = "Crimes", get = function() return person.crimes end, draw = function(area)
		local height = area.height
		if Mdc.may("canSeeWarrants") then
			UI.button("Add a crime", area.x, area.y + area.height - 42, 150, 42, addCrime)
			height = height - 54
		end
		drawRows("crimes", { x = area.x, y = area.y, width = area.width, height = height }, person.crimes, "This person has no crimes.", function(crime)
			return {
				title = crime.crime, text = crime.punishment, right = Mdc.getDate(crime.time), below = crime.officer,
				onRemove = crime.canRemove and function() remove("Delete this crime", tostring(crime.crime), "removeCrime", { crime = crime.id }) end,
				action = function()
					Mdc.form({ title = Mdc.getDate(crime.time) .. ", " .. crime.officer, button = "OK", fields = {
						{ kind = "note", label = tostring(crime.crime) }, { kind = "note", label = tostring(crime.punishment) },
					}, run = Mdc.closeDialog })
				end,
			}
		end)
	end },
	{ id = "notes", name = "Notes", draw = function(area)
		drawNotes(area, person.notes, Mdc.may("canSeeWarrants"), function() editNotes("saveNotes", person.notes) end)
	end },
	{ id = "vehicles", name = "Vehicles", get = function() return person.vehicles end, draw = function(area)
		drawRows("vehicles", area, person.vehicles, "No vehicle is registered to this person.", function(vehicle)
			return {
				title = vehicle.name, text = vehicle.isStolen and "Reported as stolen" or "VIN " .. vehicle.id, color = vehicle.isStolen and COLORS.danger,
				right = "Plate " .. tostring(vehicle.plate), action = function() Mdc.show("vehicle", vehicle.id) end,
			}
		end)
	end },
	{ id = "properties", name = "Properties", get = function() return person.properties end, draw = function(area)
		drawRows("properties", area, person.properties, "This person has no property.", function(property)
			return { title = property.name, text = "ZIP code " .. property.id, action = function() Mdc.show("property", property.id) end }
		end)
	end },
	{ id = "licenses", name = "Licenses", get = function() return person.licenses end, noCount = true, draw = function(area)
		drawRows("licenses", area, person.licenses, "", function(license)
			return { title = license.name, text = license.isValid and "Valid" or "No license", color = license.isValid and COLORS.good or COLORS.danger }
		end)
	end },
	{ id = "registrations", name = "DMV", get = function() return person.registrations end, draw = function(area)
		drawRows("registrations", area, person.registrations, "There is nothing from the DMV.", function(entry)
			return { title = entry.isRegistered and "Vehicle registered" or "Vehicle unregistered", text = "VIN " .. tostring(entry.vehicle), right = Mdc.getDate(entry.time) }
		end)
	end },
	{ id = "pilot", name = "Pilot", get = function() return person.pilot end, noCount = true, draw = function(area)
		local pilot, x = person.pilot, area.x
		for _, part in ipairs({ { "licenses", "Licenses  " .. #pilot.licenses }, { "events", "Events  " .. #pilot.events }, { "notes", "Notes" } }) do
			x = x + 8 + UI.chip(part[2], x, area.y - 4, 30, pilotPart == part[1], function()
				pilotPart = part[1]
			end)
		end
		area = { x = area.x, y = area.y + 38, width = area.width, height = area.height - 38 }
		if pilotPart == "notes" then
			return drawNotes(area, pilot.notes, true, function() editNotes("savePilotNotes", pilot.notes) end)
		end
		local isLicenses = pilotPart == "licenses"
		if not isLicenses or pilot.canEdit then
			UI.button(isLicenses and "Issue a license" or "Add an event", area.x, area.y + area.height - 42, 170, 42, isLicenses and addPilotLicense or addPilotEvent)
			area.height = area.height - 54
		end
		drawRows("pilot", area, pilot[pilotPart], isLicenses and "This person has no pilot license." or "There are no pilot events.", function(entry)
			if isLicenses then
				return {
					title = entry.name, text = "Issued by " .. tostring(entry.officer), right = Mdc.getDate(entry.time),
					onRemove = pilot.canEdit and function() remove("Revoke this license", entry.name, "removePilotLicense", { license = entry.id }) end,
				}
			end
			return {
				title = entry.crime, text = entry.punishment, right = Mdc.getDate(entry.time), below = entry.officer,
				onRemove = entry.canRemove and function() remove("Delete this event", tostring(entry.crime), "removePilotEvent", { event = entry.id }) end,
			}
		end)
	end },
}

local function drawTabs(x, y, width, height)
	local left, shown = x, nil
	for _, entry in ipairs(TABS) do
		local list = not entry.get or entry.get()
		if list then
			local name = entry.name .. (type(list) == "table" and not entry.noCount and "  " .. #list or "")
			local size = UI.getTextWidth(name, 11) + 26
			local isShown = tab == entry.id
			local isHovered = UI.area(left, y, size, 38, function()
				tab = entry.id
			end)
			UI.text(name, left, y, size, 36, (isShown or isHovered) and COLORS.text or COLORS.soft, 11, "center")
			if isShown then
				UI.rectangle(left + 8, y + 36, size - 16, 3, COLORS.accent)
				shown = entry
			end
			left = left + size
		end
	end
	UI.rectangle(x, y + 39, width, 1, COLORS.row)
	shown = shown or TABS[1]
	shown.draw({ x = x, y = y + 56, width = width, height = height - 56 })
end

---- The page

local function drawSide(x, y)
	local height = Mdc.drawPhoto(person, x, y, SIDE)
	if person.isWanted then
		UI.rectangle(x, y + height - 40, SIDE, 40, COLORS.danger, 235)
		UI.text("WANTED", x, y + height - 40, SIDE, 40, { 255, 255, 255 }, 15, "center")
	end
	y = y + height + 14
	if not Mdc.may("canSeeWarrants") then
		return
	end
	local half = (SIDE - 10) / 2
	UI.button("Take photo", x, y, half, 40, function()
		Mdc.takePhoto(person)
	end)
	UI.button(person.hasPhoto and "Delete photo" or "Newest look", x + half + 10, y, half, 40, function()
		Mdc.send("useSkin", { id = person.id }, "The picture was changed.", reload)
	end)
	UI.button("Edit the file", x, y + 50, SIDE, 40, editPerson)
	if person.isWanted then
		UI.button("Change warrant", x, y + 100, half, 40, editWarrant)
		UI.button("Remove it", x + half + 10, y + 100, half, 40, removeWarrant, "danger")
	else
		UI.button("Issue a warrant", x, y + 100, SIDE, 40, editWarrant, "warn")
	end
end

local function drawFacts(x, y, width)
	local facts = {
		{ "Gender", person.isWoman and "Female" or "Male" }, { "Age", getText(person.age) }, { "Date of birth", getText(person.dob) },
		{ "Height", person.height and person.height .. " cm" or "Unknown" }, { "Weight", person.weight and person.weight .. " kg" or "Unknown" }, { "Ethnicity", getText(person.ethnicity) },
		{ "Phone", getText(person.phone) }, { "Occupation", getText(person.occupation) }, { "Address", getText(person.address) },
	}
	local column = width / 3
	for index, fact in ipairs(facts) do
		local left, top = x + (index - 1) % 3 * column, y + math.floor((index - 1) / 3) * 50
		UI.text(fact[1], left, top, column - 16, 20, COLORS.soft, 9)
		UI.text(fact[2], left, top + 18, column - 16, 24, COLORS.text, 12)
	end
	return 150
end

Mdc.addPage("person", {
	parent = "home",
	open = function(id)
		if not person or tonumber(person.id) ~= tonumber(id) then
			person, tab = nil, "crimes"
		end
		load(id)
	end,
	changed = function(topic, id)
		if topic == "photo" and person and id == tonumber(person.id) and not isLoading then
			reload()
		end
	end,
	draw = function(area)
		if not person then
			Mdc.drawTitle("Person", area)
			return Mdc.drawEmpty(isLoading and "Loading..." or "There is no file.", area)
		end
		local top = Mdc.drawTitle(person.name, area)
		local tagX = area.x + (Mdc.canGoBack() and 40 or 0) + UI.getTextWidth(person.name, 17) + 16
		if person.isWanted then
			tagX = tagX + Mdc.drawTag("WANTED", tagX, area.y + 7, COLORS.danger) + 8
		end
		if person.isInPrison then
			Mdc.drawTag("IN PRISON", tagX, area.y + 7, COLORS.warning)
		end
		drawSide(area.x, area.y + top)

		local x, y, width = area.x + SIDE + GAP, area.y + top, area.width - SIDE - GAP
		if person.isWanted then
			UI.box(x, y, width, 70, COLORS.danger, 32, 10)
			UI.box(x, y, 5, 70, COLORS.danger, 255, 2)
			UI.lines(tostring(person.wantedDetails or ""), x + 20, y + 5, width - 250, 2, COLORS.text, 11)
			UI.text("Warrant by " .. person.wantedBy, x + width - 230, y, 214, 70, COLORS.danger, 10, "right")
			y = y + 84
		end
		y = y + drawFacts(x, y, width) + 8
		drawTabs(x, y, width, area.y + area.height - y)
	end,
})
