-- The files of vehicles and properties, and the impound.

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local GAP = 24

local vehicle, property, tab, isLoading

local function loadVehicle(id)
	isLoading = true
	Mdc.ask("vehicle", { id = id }, function(result, problem)
		isLoading = false
		if result then
			vehicle = result
		else
			Mdc.notify(problem, true)
		end
	end)
end

local function drawFact(name, text, x, y, width, action)
	local isHovered = action and UI.area(x, y, width, 44, action)
	UI.text(name, x, y, width, 20, COLORS.soft, 9)
	UI.text(text, x, y + 18, width, 26, action and COLORS.accent or COLORS.text, 12)
	if isHovered then
		UI.rectangle(x, y + 42, math.min(width, UI.getTextWidth(text, 12)), 1, COLORS.accent)
	end
end

---- Vehicles

local function drawPlate(plate, x, y, width)
	local height = width * 0.5
	UI.box(x, y, width, height, { 236, 238, 242 }, 255, 14)
	UI.box(x + 5, y + 5, width - 10, height - 10, { 44, 70, 130 }, 255, 11)
	UI.box(x + 8, y + 8, width - 16, height - 16, { 236, 238, 242 }, 255, 9)
	UI.text("SAN ANDREAS", x, y + height * 0.09, width, height * 0.2, { 190, 50, 48 }, 12, "center")
	UI.text(plate, x + 12, y + height * 0.28, width - 24, height * 0.5, { 38, 58, 112 }, 30, "center")
	UI.text("DMV", x, y + height * 0.76, width, height * 0.14, { 110, 124, 156 }, 9, "center")
	return height
end

local function drawColor(color, x, y)
	color = color or { 90, 96, 108 }
	UI.box(x, y, 44, 44, COLORS.line, 255, 10)
	UI.box(x + 2, y + 2, 40, 40, color, 255, 9)
end

local function setStolen(isStolen)
	local function run()
		Mdc.send("setStolen", { id = vehicle.id, isStolen = isStolen }, isStolen and "The vehicle is reported as stolen." or "The report was removed.", function()
			loadVehicle(vehicle.id)
		end)
	end
	if isStolen then
		Mdc.confirm("Report as stolen", vehicle.name .. " with the plate " .. tostring(vehicle.plate) .. " will be reported as stolen. Every ANPR warns about it.", "Report", run)
	else
		run()
	end
end

-- Puts a plate on the list of the ANPR. The plate is empty for a new one.
function Mdc.addPlate(plate, onDone)
	Mdc.form({ title = "New plate for the ANPR", button = "Add", fields = {
		{ id = "plate", label = "Plate", value = plate, length = 20 }, { id = "text", label = "Wanted for", kind = "memo", length = 250, placeholder = "Kind of vehicle and the reason" },
	}, run = function(values)
		Mdc.send("addPlate", values, "The ANPR looks for this plate now.", onDone)
	end })
end

local function drawVehicleSide(x, y, width)
	y = y + drawPlate(tostring(vehicle.plate or "NONE"), x, y, width) + 16
	if vehicle.isStolen then
		UI.box(x, y, width, 44, COLORS.danger, 235)
		UI.text("REPORTED AS STOLEN", x, y, width, 44, { 255, 255, 255 }, 13, "center")
		y = y + 54
	end
	UI.button(vehicle.isStolen and "Not stolen anymore" or "Report as stolen", x, y, width, 42, function()
		setStolen(not vehicle.isStolen)
	end, not vehicle.isStolen and "warn" or nil)
	if Mdc.may("canSeeWarrants") or Mdc.may("canAddAPB") then
		if vehicle.plateEntry then
			UI.box(x, y + 58, width, 92, COLORS.warning, 32, 10)
			UI.text("The ANPR looks for this plate", x + 16, y + 64, width - 32, 24, COLORS.warning, 10)
			UI.lines(vehicle.plateEntry.text, x + 16, y + 88, width - 32, 2, COLORS.text, 11)
		else
			UI.button("Look for it with the ANPR", x, y + 52, width, 42, function()
				Mdc.addPlate(vehicle.plate, function() loadVehicle(vehicle.id) end)
			end)
		end
	end
end

local function drawVehicle(area)
	if not vehicle then
		Mdc.drawTitle("Vehicle", area)
		return Mdc.drawEmpty(isLoading and "Loading..." or "There is no file.", area)
	end
	local top = Mdc.drawTitle(vehicle.name, area)
	local side = 300
	drawVehicleSide(area.x, area.y + top, side)

	local x, y, width = area.x + side + GAP, area.y + top, area.width - side - GAP
	local column = width / 3
	drawFact("Owner", vehicle.owner or vehicle.faction or "Nobody", x, y, column - 16, vehicle.ownerID and function()
		Mdc.show("person", tonumber(vehicle.ownerID))
	end)
	drawFact("Vehicle", vehicle.model or "Unknown", x + column, y, column - 16)
	drawFact("VIN", tostring(vehicle.id), x + 2 * column, y, column - 16)
	UI.text("Colors", x, y + 56, 100, 20, COLORS.soft, 9)
	drawColor(vehicle.color1, x, y + 78)
	drawColor(vehicle.color2, x + 54, y + 78)
	if vehicle.impound then
		UI.text("Impounded by", x + column, y + 56, column, 20, COLORS.soft, 9)
		UI.text(vehicle.impound.name, x + column, y + 74, column * 2 - 190, 26, COLORS.warning, 12)
		if vehicle.impound.canRelease then
			UI.button("Release", x + width - 150, y + 66, 150, 42, function()
				Mdc.release(vehicle.id, vehicle.name, function() loadVehicle(vehicle.id) end)
			end)
		end
	end

	y = y + 142
	local left = x
	for _, entry in ipairs({ { "speeding", "Speeding  " .. #vehicle.speeding }, { "reports", "Impound reports  " .. #vehicle.reports } }) do
		local size = UI.getTextWidth(entry[2], 11) + 26
		UI.area(left, y, size, 38, function() tab = entry[1] end)
		UI.text(entry[2], left, y, size, 36, tab == entry[1] and COLORS.text or COLORS.soft, 11, "center")
		if tab == entry[1] then
			UI.rectangle(left + 8, y + 36, size - 16, 3, COLORS.accent)
		end
		left = left + size
	end
	UI.rectangle(x, y + 39, width, 1, COLORS.row)
	y = y + 56
	local list = vehicle[tab]
	local room = { x = x, y = y, width = width, height = area.y + area.height - y }
	if #list == 0 then
		return Mdc.drawEmpty(tab == "speeding" and "This vehicle was never caught by a speedcam." or "There are no reports.", room)
	end
	UI.list(tab, x, y, width, room.height, 64, #list, function(index, rowX, rowY, rowWidth)
		local entry = list[index]
		local isHovered = tab == "reports" and UI.area(rowX, rowY, rowWidth, 58, function()
			Mdc.form({ title = "Report " .. entry.id, button = "OK", fields = { { kind = "note", label = tostring(entry.text or "") } }, run = Mdc.closeDialog })
		end)
		UI.box(rowX, rowY, rowWidth, 58, isHovered and COLORS.hover or COLORS.row)
		UI.text(tab == "speeding" and tostring(entry.speed) .. " km/h" or "Report " .. entry.id, rowX + 16, rowY + 6, 400, 26, COLORS.text, 11)
		UI.text(tab == "speeding" and tostring(entry.area) or "by " .. (entry.officer or "Unknown"), rowX + 16, rowY + 30, rowWidth - 300, 22, COLORS.soft, 10)
		UI.text(Mdc.getDate(entry.time), rowX + rowWidth - 260, rowY + 6, 246, 26, COLORS.soft, 10, "right")
		if tab == "speeding" then
			UI.text(entry.driver or "Driver not visible", rowX + rowWidth - 260, rowY + 30, 246, 22, COLORS.soft, 10, "right")
		end
	end)
end

Mdc.addPage("vehicle", {
	parent = "home",
	open = function(id)
		if not vehicle or tonumber(vehicle.id) ~= tonumber(id) then
			vehicle, tab = nil, "speeding"
		end
		loadVehicle(id)
	end,
	draw = drawVehicle,
})

---- Properties

Mdc.addPage("property", {
	parent = "home",
	open = function(id)
		property, isLoading = nil, true
		Mdc.ask("property", { id = id }, function(result, problem)
			property, isLoading = result, false
			if problem then
				Mdc.notify(problem, true)
			end
		end)
	end,
	draw = function(area)
		if not property then
			Mdc.drawTitle("Property", area)
			return Mdc.drawEmpty(isLoading and "Loading..." or "There is no file.", area)
		end
		local y = area.y + Mdc.drawTitle(tostring(property.name), area)
		local width = area.width
		Mdc.drawPanel(area.x, y, width, 196)
		local x, column = area.x + 28, (width - 56) / 3
		drawFact("Owner", property.owner or "Nobody", x, y + 24, column - 16, property.ownerID and function()
			Mdc.show("person", tonumber(property.ownerID))
		end)
		drawFact("Kind", property.kind, x + column, y + 24, column - 16)
		drawFact("ZIP code", tostring(property.id), x + 2 * column, y + 24, column - 16)
		drawFact("Address", property.address and tostring(property.address) ~= "" and tostring(property.address) or "Unknown", x, y + 80, column - 16)
		drawFact("Price", "$" .. exports.global:formatMoney(property.cost), x + column, y + 80, column - 16)
		if property.within then
			drawFact("Inside of", "ZIP code " .. property.within, x + 2 * column, y + 80, column - 16, function()
				Mdc.show("property", property.within)
			end)
			return
		end
		drawFact("District", property.area, x, y + 136, column * 2 - 16)
		UI.button("GPS", area.x + width - 28 - 150, y + 136, 150, 42, function()
			Mdc.setGPS(property.x, property.y, tostring(property.name))
		end, "accent")
		UI.button("Show on the map", area.x + width - 28 - 150 - 190, y + 136, 180, 42, function()
			Mdc.show("map", { x = property.x, y = property.y, name = tostring(property.name) })
		end)

		local room = { x = area.x, y = y + 212, width = width, height = area.y + area.height - y - 212 }
		local view = { x = property.x, y = property.y, zoom = 0.9 }
		Mdc.drawMap(room, view)
		local pinX, pinY = Mdc.toMap(room, view, property.x, property.y)
		UI.circle(pinX, pinY, 15, COLORS.accent)
		UI.icon(ICONS.pin, pinX - 10, pinY - 10, 20, COLORS.onAccent)
	end,
})

---- The impound

local lanes

local function loadLanes()
	Mdc.ask("impound", nil, function(result)
		lanes = result or {}
	end)
end

-- The impound itself checks who can do it, and writes the report.
function Mdc.release(id, name, onDone)
	Mdc.confirm("Release a vehicle", name .. " with the VIN " .. id .. " will be released from the impound.", "Release", function()
		triggerServerEvent("tow:unimpoundedVeh", localPlayer, tonumber(id))
		Mdc.closeDialog()
		setTimer(function()
			if Mdc.isOpen() then
				onDone()
			end
		end, 800, 1)
	end)
end

Mdc.addPage("impound", {
	name = "Impound", icon = ICONS.lock,
	isAllowed = function(access) return access.group.impound_can_see == true end,
	open = loadLanes,
	draw = function(area)
		local top = Mdc.drawTitle("Impound", area)
		if not lanes then
			return Mdc.drawEmpty("Loading...", area)
		elseif #lanes == 0 then
			return Mdc.drawEmpty("The impound has no places.", area)
		end
		UI.list("lanes", area.x, area.y + top, area.width, area.height - top, 70, #lanes, function(index, x, y, width)
			local lane = lanes[index]
			local isHovered = lane.id and UI.area(x, y, width, 62, function()
				Mdc.show("vehicle", lane.id)
			end)
			UI.box(x, y, width, 62, isHovered and COLORS.row or COLORS.panel)
			UI.box(x + 12, y + 11, 40, 40, COLORS.background, 255, 9)
			UI.text(tostring(lane.lane), x + 12, y + 11, 40, 40, lane.id and COLORS.accent or COLORS.line, 13, "center")
			if not lane.id then
				return UI.text("Free", x + 72, y, 300, 62, COLORS.soft, 11)
			end
			UI.text(lane.name, x + 72, y + 7, 420, 26, COLORS.text, 12)
			UI.text((lane.plate and "Plate " .. lane.plate or "No plate") .. (lane.hasVIN and "  |  VIN " .. lane.id or ""), x + 72, y + 32, 420, 22, COLORS.soft, 10)
			UI.text(lane.release and "Release: " .. Mdc.getDate(lane.release) or "Seized", x + 500, y + 7, 300, 26, lane.release and COLORS.text or COLORS.danger, 11)
			UI.text("Fine: $" .. exports.global:formatMoney(lane.fine), x + 500, y + 32, 300, 22, COLORS.soft, 10)
			UI.button("Release", x + width - 146, y + 11, 134, 40, function()
				Mdc.release(lane.id, lane.name, loadLanes)
			end)
		end)
	end,
})
