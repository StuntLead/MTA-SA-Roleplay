--[[
	The windows of /arrest: the list of prisoners, and the form to add, update or bring back one of them.
	New jail system by: Chaos for OwlGaming
]]

local COLUMNS = {
	{ "Cell", 0.05 }, { "Name", 0.18 }, { "Time left", 0.17 }, { "Conviction date", 0.15 }, { "Fine", 0.07 }, { "Last updated by", 0.12 },
	{ "ID", 0.05 }, { "Charges", 0.6 },
}
local COLORS = { online = { 0, 255, 0 }, isOnTheRun = { 255, 60, 60 }, isLife = { 255, 120, 0 }, isOver = { 255, 255, 0 } }

local prisoners = {} -- as the server sent them
local window, grid, buttons = nil, nil, {}
local form

-- Everything that is made here looks the same.
local function createButton(parent, x, y, width, height, text, onClick)
	local button = guiCreateButton(x, y, width, height, text, false, parent)
	guiSetProperty(button, "NormalTextColour", "FFAAAAAA")
	addEventHandler("onClientGUIClick", button, function(key)
		if key == "left" then
			onClick()
		end
	end, false)
	return button
end

local function createLabel(parent, x, y, width, text)
	local label = guiCreateLabel(x, y, width, 16, text, false, parent)
	guiSetFont(label, "default-bold-small")
	return label
end

function createCenteredWindow(width, height, title)
	local screenWidth, screenHeight = guiGetScreenSize()
	local element = guiCreateWindow((screenWidth - width) / 2, (screenHeight - height) / 2, width, height, title, false)
	guiWindowSetSizable(element, false)
	return element
end

function showError(message)
	outputChatBox(message, 255, 0, 0)
end

function updatePrisonCursor()
	showCursor(isElement(window) or isGateWindowOpen())
end

local function closeForm()
	if form then
		exports["item-system"]:closeLawPicker()
		destroyElement(form.window)
		form = nil
		guiSetInputEnabled(false)
	end
end

local function closeWindow()
	closeForm()
	if isElement(window) then
		destroyElement(window)
	end
	window = nil
	updatePrisonCursor()
end

addEvent("prison:close", true)
addEventHandler("prison:close", resourceRoot, closeWindow)

-- THE LIST

local function getSelected()
	local row = guiGridListGetSelectedItem(grid)
	local charid = row and row >= 0 and guiGridListGetItemData(grid, row, 1)
	for _, prisoner in ipairs(prisoners) do
		if prisoner.charid == charid then
			return prisoner
		end
	end
end

local function updateButtons()
	local prisoner = getSelected()
	guiSetEnabled(buttons.update, prisoner and not prisoner.isOnTheRun or false)
	guiSetEnabled(buttons.release, prisoner ~= nil)
	guiSetEnabled(buttons.back, prisoner and prisoner.isOnTheRun or false)
end

local function fillList()
	local selected = getSelected()
	guiGridListClear(grid)
	for _, prisoner in ipairs(prisoners) do
		local time, color
		if prisoner.isOnTheRun then
			time, color = "On the run (" .. formatTime(prisoner.left) .. ")", COLORS.isOnTheRun
		elseif prisoner.left <= 0 then
			time, color = "Awaiting release", COLORS.isOver
		else
			time, color = formatTime(prisoner.left), isLife(prisoner.left) and COLORS.isLife or nil
		end
		local values = {
			prisoner.cell, (prisoner.name:gsub("_", " ")), time, prisoner.date, "$" .. prisoner.fine, prisoner.by, tostring(prisoner.id),
			(prisoner.charges:gsub("\n", " ")),
		}
		local row = guiGridListAddRow(grid)
		for column, value in ipairs(values) do
			guiGridListSetItemText(grid, row, column, value, false, false)
		end
		guiGridListSetItemData(grid, row, 1, prisoner.charid)
		if getPlayerFromName(prisoner.name) then
			guiGridListSetItemColor(grid, row, 2, unpack(COLORS.online))
		end
		if color then
			guiGridListSetItemColor(grid, row, 3, unpack(color))
		end
		if selected and selected.charid == prisoner.charid then
			guiGridListSetSelectedItem(grid, row, 1)
		end
	end
	updateButtons()
end

local function openForm(mode)
	local prisoner = (mode == "update" or mode == "back") and getSelected() or nil
	if (mode == "update" or mode == "back") and not prisoner then
		return showError("Make a selection first.")
	end
	local place = isInArrestArea(localPlayer)
	if not place then
		return showError("You must be at the cells of the LSPD or in the intake of the prison.")
	elseif prisoner and not isCloseTo(localPlayer, getPlayerFromName(prisoner.name)) then
		return showError("You must be near this prisoner.")
	end
	createForm(mode, place, prisoner)
end

local function askRelease()
	local prisoner = getSelected()
	if not prisoner then
		return showError("Make a selection first.")
	elseif not isCloseTo(localPlayer, getPlayerFromName(prisoner.name)) then
		return showError("You must be near this prisoner to remove them.")
	end
	triggerServerEvent("prison:release", resourceRoot, prisoner.charid)
end

local function openWindow()
	window = createCenteredWindow(940, 400, "Prison system")
	grid = guiCreateGridList(9, 25, 922, 285, false, window)
	guiGridListSetSortingEnabled(grid, false)
	for _, column in ipairs(COLUMNS) do
		guiGridListAddColumn(grid, column[1], column[2])
	end
	addEventHandler("onClientGUIClick", grid, updateButtons, false)
	addEventHandler("onClientGUIDoubleClick", grid, function()
		local prisoner = getSelected()
		if prisoner then
			openForm(prisoner.isOnTheRun and "back" or "update")
		end
	end, false)

	createButton(window, 9, 320, 130, 32, "Add prisoner", function() openForm("add") end)
	buttons.update = createButton(window, 145, 320, 130, 32, "Update prisoner", function() openForm("update") end)
	buttons.release = createButton(window, 281, 320, 130, 32, "Release prisoner", askRelease)
	buttons.back = createButton(window, 417, 320, 130, 32, "Return to cell", function() openForm("back") end)
	if pd_offline_jail or exports.integration:isPlayerTrialAdmin(localPlayer) then
		createButton(window, 9, 358, 130, 32, "Add offline prisoner", function() openForm("offline") end)
	end
	buttons.gates = createButton(window, 665, 320, 130, 32, "Gates and alarm", function()
		triggerServerEvent("prison:showGates", resourceRoot)
	end)
	createButton(window, 801, 320, 130, 70, "Close", closeWindow)
	guiSetFont(createLabel(window, 150, 366, 640, "Green: online.  Red: on the run, catch them and return them to a cell here.  Yellow: goes free when they come online."), "default-small")
end

local function showList(list, _, canControl)
	prisoners = list
	if isElement(window) then
		guiSetEnabled(buttons.gates, canControl)
		fillList()
	end
end
addEvent("prison:list", true)
addEventHandler("prison:list", resourceRoot, showList)

addEvent("prison:open", true)
addEventHandler("prison:open", resourceRoot, function(list, isAlarmOn, canControl)
	if not isElement(window) then
		openWindow()
	end
	showList(list, isAlarmOn, canControl)
	updatePrisonCursor()
end)

-- THE FORM

-- The player the officer means with a name, a part of it, an ID or a *.
local function findPlayer(text)
	if text == "" then
		return nil, "Not found."
	elseif text == "*" then
		return localPlayer
	end
	local found
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 then
			if tonumber(text) then
				if getElementData(player, "playerid") == tonumber(text) then
					return player
				end
			elseif getPlayerName(player):gsub("_", " "):lower():find(text:gsub("_", " "):lower(), 1, true) then
				if found then
					return nil, "Multiple found."
				end
				found = player
			end
		end
	end
	return found, not found and "Not found." or nil
end

local function showTarget()
	local player, problem = findPlayer(guiGetText(form.name))
	form.target = player
	guiSetText(form.found, player and "(ID #" .. tostring(getElementData(player, "playerid")) .. ") " .. getPlayerName(player):gsub("_", " ") or problem)
	guiLabelSetColor(form.found, player and 0 or 255, player and 255 or 0, 0)
	guiSetEnabled(form.send, player ~= nil)
end

local function getWholeNumber(edit)
	local text = guiGetText(edit)
	local number = tonumber(text == "" and "0" or text)
	return number and number >= 0 and number % 1 == 0 and number or nil
end

local function getMinutes()
	local days, hours, minutes = getWholeNumber(form.days), getWholeNumber(form.hours), getWholeNumber(form.minutes)
	return days and hours and minutes and days * 1440 + hours * 60 + minutes
end

-- Shows the articles and what the law book allows for them. Time and fine that don't fit become the lowest ones.
local function showArticles(numbers)
	local laws = exports["item-system"]
	local limits, problem = getSentenceLimits(numbers)
	form.numbers = numbers
	guiSetText(form.articles, #numbers > 0 and (laws:getCharges(numbers, ""):gsub(", ", "\n")) or "")
	guiSetText(form.limits, limits and laws:getLawLimitsText(limits) or form.mode ~= "back" and problem or "")
	if not limits or form.mode == "update" or form.mode == "back" then
		return
	end
	local minutes, fine = getMinutes(), getWholeNumber(form.fine)
	if not minutes or minutes < limits.jail[1] or minutes > limits.jail[2] then
		local days, hours, rest = splitTime(limits.jail[1] * 60)
		guiSetText(form.days, tostring(days))
		guiSetText(form.hours, tostring(hours))
		guiSetText(form.minutes, tostring(rest))
	end
	if not fine or fine < limits.fine[1] or fine > limits.fine[2] then
		guiSetText(form.fine, tostring(limits.fine[1]))
	end
end

addEvent("prison:articles", false)
addEventHandler("prison:articles", resourceRoot, function(numbers)
	if form then
		showArticles(numbers)
	end
end)

local function sendForm()
	local cell = form.cells[guiComboBoxGetSelected(form.cell) + 1]
	if not cell then
		return showError("Make a cell selection first.")
	elseif form.mode == "back" then
		triggerServerEvent("prison:return", resourceRoot, form.prisoner.charid, cell)
		return closeForm()
	end

	local minutes = getMinutes()
	if not minutes then
		return showError("The days, hours and minutes have to be whole numbers.")
	end
	local note = guiGetText(form.note)
	if note == form.shownNote then
		note = form.oldNote -- it can have more than one line
	else
		note = note:gsub("^%s+", ""):gsub("%s+$", "")
	end
	local charges = exports["item-system"]:getCharges(form.numbers, note)
	if #charges > MAX_CHARGES_LENGTH and not (form.prisoner and form.prisoner.charges == charges) then
		return showError("That is too much text. Choose fewer articles or write a shorter note.")
	end

	if form.mode == "update" then
		-- The time that is left goes on running if nobody changed it here.
		local newMinutes = minutes ~= form.oldMinutes and minutes or nil
		local problem = (newMinutes or charges ~= form.prisoner.charges) and (#form.numbers > 0 or form.hadArticles)
			and getSentenceProblem(form.numbers, minutes)
		if problem then
			return showError(problem)
		end
		triggerServerEvent("prison:change", resourceRoot, form.prisoner.charid, cell, newMinutes, form.numbers, note)
		return closeForm()
	end

	local fine = getWholeNumber(form.fine)
	if not fine then
		return showError("The fine has to be a whole number.")
	end
	local target
	if form.mode == "add" then
		target = form.target
		if not isElement(target) then
			return showError("That player isn't here anymore.")
		end
	else
		target = guiGetText(form.name)
		if target == "" then
			return showError("Did you enter a name?")
		end
	end
	local isOnTheRun = false
	for _, prisoner in ipairs(prisoners) do
		isOnTheRun = isOnTheRun or isElement(target) and prisoner.isOnTheRun and prisoner.name == getPlayerName(target)
	end
	-- Somebody who was on the run can go back without anything new.
	local problem = not (isOnTheRun and minutes == 0 and fine == 0 and #form.numbers == 0) and getSentenceProblem(form.numbers, minutes, fine)
	if problem then
		return showError(problem)
	end
	triggerServerEvent("prison:add", resourceRoot, target, cell, minutes, form.numbers, note, fine)
	closeForm()
end

local TITLES = {
	add = { "Add new prisoner", "Add prisoner" }, offline = { "Add offline prisoner", "Add prisoner" },
	update = { "Update prisoner", "Update prisoner" }, back = { "Return to cell", "Return to cell" },
}

function createForm(mode, place, prisoner)
	closeForm()
	guiSetInputEnabled(true)
	form = { mode = mode, prisoner = prisoner, window = createCenteredWindow(360, 400, TITLES[mode][1]) }
	local parent = form.window

	createLabel(parent, 14, 30, 70, mode == "add" and "Name/ID:" or mode == "offline" and "Full name:" or "Name:")
	form.name = guiCreateEdit(84, 27, 262, 22, prisoner and prisoner.name:gsub("_", " ") or "", false, parent)
	form.found = createLabel(parent, 86, 52, 260, "")

	-- The cells of this place, with how many prisoners are in each. The one of the prisoner comes first if it's somewhere else.
	createLabel(parent, 14, 77, 70, "Cell:")
	form.cell = guiCreateComboBox(84, 74, 262, 200, "Pick a cell", false, parent)
	form.cells = getCellNames(place)
	if prisoner and mode == "update" and not (cells[prisoner.cell] and cells[prisoner.cell].location == place) then
		table.insert(form.cells, 1, prisoner.cell)
	end
	for index, name in ipairs(form.cells) do
		local count = 0
		for _, other in ipairs(prisoners) do
			count = count + (other.cell == name and not other.isOnTheRun and 1 or 0)
		end
		guiComboBoxAddItem(form.cell, name .. (count > 0 and "  (" .. count .. " inside)" or "  (empty)"))
		if prisoner and prisoner.cell == name then
			guiComboBoxSetSelected(form.cell, index - 1)
		end
	end

	createLabel(parent, 14, 109, 120, "Articles:")
	local choose = createButton(parent, 206, 104, 140, 26, "Choose articles", function()
		exports["item-system"]:openLawPicker("arrest", form.numbers, "prison:articles")
	end)
	form.articles = guiCreateMemo(14, 136, 332, 62, "", false, parent)
	guiMemoSetReadOnly(form.articles, true)
	form.limits = guiCreateLabel(14, 204, 332, 48, "", false, parent)
	guiLabelSetColor(form.limits, 255, 194, 14)

	local days, hours, minutes = splitTime(prisoner and prisoner.left or 0)
	form.oldMinutes = days * 1440 + hours * 60 + minutes
	for index, field in ipairs({
		{ "days", "Days:", days }, { "hours", "Hours:", hours }, { "minutes", "Minutes:", minutes }, { "fine", "Fine:", prisoner and prisoner.fine or 0 },
	}) do
		local x = 14 + (index - 1) * 84
		createLabel(parent, x, 256, 78, field[2])
		form[field[1]] = guiCreateEdit(x, 274, 80, 24, tostring(field[3]), false, parent)
		guiEditSetMaxLength(form[field[1]], 6)
	end

	local numbers
	numbers, form.oldNote = exports["item-system"]:readCharges(prisoner and prisoner.charges or "")
	form.hadArticles = #numbers > 0
	createLabel(parent, 14, 304, 200, "Note (not needed):")
	form.note = guiCreateEdit(14, 322, 332, 24, form.oldNote, false, parent)
	form.shownNote = guiGetText(form.note)
	guiEditSetMaxLength(form.note, MAX_CHARGES_LENGTH)
	showArticles(numbers)

	form.send = createButton(parent, 14, 356, 160, 32, TITLES[mode][2], sendForm)
	createButton(parent, 186, 356, 160, 32, "Cancel", closeForm)

	if mode == "add" then
		addEventHandler("onClientGUIChanged", form.name, showTarget, false)
		showTarget()
	elseif mode ~= "offline" then
		guiSetEnabled(form.name, false)
		guiSetEnabled(form.fine, false)
	end
	if mode == "back" then
		for _, name in ipairs({ "days", "hours", "minutes", "note" }) do
			guiSetEnabled(form[name], false)
		end
		guiSetEnabled(choose, false)
		guiSetText(form.found, "The rest of the time goes on. For more time, use Add prisoner.")
		guiSetFont(form.found, "default-small")
	end
end

-- THE OFFICER AT THE INTAKE

addEventHandler("onClientResourceStart", resourceRoot, function()
	local place = PRISON.ped
	local ped = createPed(283, place[1], place[2], place[3], place[4])
	setElementInterior(ped, PRISON.interior)
	setElementDimension(ped, PRISON.dimension)
	setElementFrozen(ped, true)
	setPedAnimation(ped, "COP_AMBIENT", "Coplook_loop", -1, true, false, false)
	setElementData(ped, "name", "John G. Fox", false)
	setElementData(ped, "talk", 1, true)
	addEventHandler("onClientPedDamage", ped, cancelEvent, false)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if form then
		guiSetInputEnabled(false)
	end
end)
