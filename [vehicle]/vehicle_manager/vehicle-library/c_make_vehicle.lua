--[[
	Make Vehicle in the vehicle library. It does the same as /makeveh, and the colors are shown on the vehicle in 3D.
]]

local UI, COLORS = LibraryUI, LibraryUI.COLORS
local LAST_COLOR, COLORS_PER_ROW = 126, 16
local ROW = 40

local make -- while the page is open: { entry, isFaction, owner, search, owners, colors, slot, isTinted, message, isWaiting }
local palette -- [color ID] = { red, green, blue }

-- The game knows how its color IDs look, a vehicle can tell it.
local function getPalette()
	if not palette then
		palette = {}
		local vehicle = createVehicle(411, 0, 0, -100)
		for id = 0, LAST_COLOR do
			setVehicleColor(vehicle, id, id, id, id)
			palette[id] = { getVehicleColor(vehicle, true) }
		end
		destroyElement(vehicle)
	end
	return palette
end

local function close()
	UI.removeFields("make:")
	make = nil
	VehicleLibrary.setPage()
end

---- The owner

local function getEntries()
	local entries = {}
	if make.isFaction then
		for _, team in ipairs(getElementsByType("team")) do
			local id = tonumber(getElementData(team, "id"))
			if id and id > 0 then
				table.insert(entries, { id = id, name = getTeamName(team), owner = id })
			end
		end
	else
		for _, player in ipairs(getElementsByType("player")) do
			if getElementData(player, "loggedin") == 1 then
				table.insert(entries, { id = tonumber(getElementData(player, "playerid")) or 0, name = getPlayerName(player):gsub("_", " "), owner = player })
			end
		end
	end
	table.sort(entries, function(a, b) return a.id < b.id end)
	return entries
end

local function updateOwners()
	local search = make.search:lower():gsub("_", " ")
	make.owners = {}
	for _, entry in ipairs(getEntries()) do
		if tostring(entry.id) == search or entry.name:lower():find(search, 1, true) then
			table.insert(make.owners, entry)
		end
	end
	if #make.owners == 1 then
		make.owner = make.owners[1]
	end
end

local function setKind(isFaction)
	make.isFaction, make.owner = isFaction, nil
	UI.setFieldText("make:search", "")
	make.search = ""
	updateOwners()
end

local function hasOwner()
	return make.owner and (make.isFaction or isElement(make.owner.owner))
end

---- Making it

local function getPrice(text)
	local digits = text:gsub("[%$,%s]", "")
	return digits:find("^%d+$") and #digits <= 12 and tonumber(digits) or nil
end

local function getSummary()
	if make.message then
		return make.message, COLORS.warning
	elseif not hasOwner() then
		return "Choose the owner in the list.", COLORS.soft
	elseif not make.price then
		return "Type the price as a number, 0 for free.", COLORS.warning
	end
	return ("%s %s%s. The vehicle appears next to you."):format(make.owner.name, make.price == 0 and "gets it for free" or "pays " .. VehicleLibrary.formatMoney(make.price),
		make.isFaction and "" or " and gets the key"), COLORS.text
end

local function send()
	if make.isWaiting then
		return
	elseif not hasOwner() or not make.price then
		return UI.playSound(false)
	end
	make.isWaiting, make.message = true, nil -- a second click would make a second vehicle
	triggerServerEvent("vehlib:makeVehicle", resourceRoot, make.entry.id, make.colors[1], make.colors[2], make.owner.owner, make.price, make.isTinted)
end

local function drawPage(x, width)
	local entry = make.entry
	UI.button("< Back", x, 26, 96, 36, close)
	UI.text("Make vehicle", x + 112, 26, width - 112, 36, COLORS.text, 17)
	UI.text(("%s, shop price %s"):format(entry.name, VehicleLibrary.formatMoney(entry.price)), x, 72, width, 24, COLORS.soft, 11)
	local y = 104
	if not entry.isEnabled then
		UI.paragraph("It's off in the library: it will have the name and the handling of the normal game.", x, y, width, 20, COLORS.warning, 9)
		y = y + 24
	end

	local left = x + UI.chip("For a player", x, y, 32, not make.isFaction, function() setKind(false) end) + 8
	UI.chip("For a faction", left, y, 32, make.isFaction, function() setKind(true) end)
	y = y + 42
	local search = UI.field("make:search", x, y, width, 40, { placeholder = "Search: name or ID...", isFocused = true })
	if search ~= make.search then
		make.search = search
		updateOwners()
	end
	y = y + 48
	local rows = math.max(3, math.min(8, math.floor((UI.height - y - 500) / ROW)))
	UI.list("owners", x, y, width, rows * ROW, ROW, #make.owners, function(index, rowX, rowY, rowWidth)
		local owner = make.owners[index]
		local isSelected = make.owner and make.owner.owner == owner.owner
		local isHovered = UI.area(rowX, rowY, rowWidth, ROW - 4, function() make.owner = owner end)
		UI.box(rowX, rowY, rowWidth, ROW - 4, isSelected and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
		UI.text(owner.name, rowX + 16, rowY, rowWidth - 90, ROW - 4, isSelected and COLORS.accent or COLORS.text, 11)
		UI.text(tostring(owner.id), rowX, rowY, rowWidth - 14, ROW - 4, COLORS.soft, 10, "right")
	end)
	y = y + rows * ROW + 14

	local colors = getPalette()
	for slot = 1, 2 do
		local slotX = x + (slot - 1) * (width / 2 + 4)
		local isHovered = UI.area(slotX, y, width / 2 - 4, 40, function() make.slot = slot end)
		UI.box(slotX, y, width / 2 - 4, 40, make.slot == slot and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
		UI.box(slotX + 8, y + 8, 24, 24, colors[make.colors[slot]], 255, 5)
		UI.text(("Color %d: %d"):format(slot, make.colors[slot]), slotX + 42, y, width / 2 - 60, 40, make.slot == slot and COLORS.text or COLORS.soft, 11)
	end
	y = y + 50
	local size = width / COLORS_PER_ROW
	for id = 0, LAST_COLOR do
		local swatchX, swatchY = x + (id % COLORS_PER_ROW) * size, y + math.floor(id / COLORS_PER_ROW) * 26
		local isHovered = UI.area(swatchX, swatchY, size, 26, function()
			make.colors[make.slot] = id
			LibraryStudio.setColors(make.colors[1], make.colors[2])
		end)
		if isHovered or make.colors[make.slot] == id then
			UI.rectangle(swatchX, swatchY, size, 26, isHovered and COLORS.soft or COLORS.accent)
		end
		UI.rectangle(swatchX + 2, swatchY + 2, size - 4, 22, colors[id])
	end
	y = y + 8 * 26 + 16

	UI.text("Price in $", x, y, 90, 40, COLORS.soft, 11)
	make.price = getPrice(UI.field("make:price", x + 92, y, width / 2 - 104, 40, { text = ("%.0f"):format(math.max(0, entry.price)), length = 16 }))
	UI.toggle("Tinted windows", x + width / 2 + 16, y + 6, width / 2 - 16, make.isTinted, function() make.isTinted = not make.isTinted end)
	y = y + 52
	local summary, color = getSummary()
	UI.paragraph(summary, x, y, width, UI.height - 72 - y, color, 11)
	local half = (width - 16) / 2
	UI.button("Cancel", x, UI.height - 66, half, 42, close)
	UI.button(make.isWaiting and "Making it..." or "Make vehicle", x + half + 16, UI.height - 66, half, 42, send, "accent", make.isWaiting)
end

function VehicleLibrary.openMake(entry)
	make = { entry = entry, isFaction = false, search = "", colors = { 1, 0 }, slot = 1, isTinted = false } -- white and black
	UI.removeFields("make:")
	updateOwners()
	for _, owner in ipairs(make.owners) do
		if owner.owner == localPlayer then
			make.owner = owner
		end
	end
	VehicleLibrary.setPage({ draw = drawPage, cancel = close })
	LibraryStudio.setColors(1, 0)
end

addEvent("vehlib:makeVehicle:done", true)
addEventHandler("vehlib:makeVehicle:done", resourceRoot, function(isMade)
	if not make then
		return
	end
	UI.playSound(isMade)
	if isMade then
		make = nil
		closeLibrary()
	else
		make.isWaiting, make.message = false, "The vehicle was not made. The reason is in the chat."
	end
end)
