-- The "Commands & Controls Help" tab of the F1 window: categories on the left, commands on the right, details of the selected one below.

local SEARCH_DELAY = 200 -- ms after the last key
local ALL = 0 -- "All" in the list of categories

local commands = false -- what this player can use, sorted; false until the server sent it
local version
local gui = {}
local selectedCategory = ALL
local searchTimer

local function compareCommands(a, b)
	if a.order ~= b.order then
		return a.order < b.order
	elseif a.category == Commands.CONTROLS then
		return a.index < b.index -- the order of the list, it starts with the most important keys
	elseif a.sortName ~= b.sortName then
		return a.sortName < b.sortName
	end
	return a.index < b.index
end

local function prepareCommands(rows)
	local order = {}
	for position, name in ipairs(Commands.ORDER) do
		order[Commands.getCategoryID(name)] = position
	end
	for index, command in ipairs(rows) do
		command.index = index
		command.order = order[command.category]
		command.sortName = command.command:lower():gsub("^/", "")
		command.searchText = table.concat({ command.command, command.also or "", command.text, command.key or "" }, " "):lower()
	end
	table.sort(rows, compareCommands)
	return rows
end

local function getSearchWords()
	local words = {}
	for word in guiGetText(gui.search):lower():gmatch("%S+") do
		word = word:gsub("^/", "")
		if word ~= "" then
			words[#words + 1] = word
		end
	end
	return words
end

local function matches(command, words)
	for _, word in ipairs(words) do
		if not command.searchText:find(word, 1, true) then
			return false
		end
	end
	return true
end

local function showDetails(command, note)
	if not command then
		guiSetText(gui.details, note or "Click a command to read everything about it. Text between [ ] is what you fill in yourself, without the brackets.")
		return
	end
	local title = command.command
	if title == "" then
		title = command.key
	elseif command.usage ~= "" then
		title = title .. "   " .. command.usage
	end
	local extra = "Who can use it: " .. command.who
	if command.key and command.command ~= "" then
		extra = "Key: " .. command.key .. "      " .. extra
	end
	guiSetText(gui.details, title .. "\n" .. command.text .. "\n" .. extra .. (note and "\n" .. note or ""))
end

local function getSelectedCommand()
	local row = guiGridListGetSelectedItem(gui.list)
	return row and row ~= -1 and gui.shown[row + 1] or nil
end

local function fillCategories(words)
	local counts, total = {}, 0
	for _, command in ipairs(commands) do
		if matches(command, words) then
			counts[command.category] = (counts[command.category] or 0) + 1
			total = total + 1
		end
	end

	guiGridListClear(gui.categories)
	gui.categoryRows = { ALL }
	guiGridListAddRow(gui.categories, "All (" .. total .. ")")
	for _, name in ipairs(Commands.ORDER) do
		local id = Commands.getCategoryID(name)
		if counts[id] or id == selectedCategory then
			gui.categoryRows[#gui.categoryRows + 1] = id
			guiGridListAddRow(gui.categories, name .. " (" .. (counts[id] or 0) .. ")")
		end
	end
	for index, id in ipairs(gui.categoryRows) do
		if id == selectedCategory then
			guiGridListSetSelectedItem(gui.categories, index - 1, 1)
		end
	end
end

local function fillList(words)
	guiGridListClear(gui.list)
	gui.shown = {}
	for _, command in ipairs(commands) do
		if (selectedCategory == ALL or command.category == selectedCategory) and matches(command, words) then
			gui.shown[#gui.shown + 1] = command
			guiGridListAddRow(gui.list, command.command, command.key or "", command.text, command.who)
		end
	end
	showDetails(nil, #gui.shown == 0 and "Nothing found. Try another word, or choose \"All\" on the left." or nil)
end

local function refresh()
	if not gui.list or not isElement(gui.list) then
		return
	elseif not commands then
		showDetails(nil, "Loading the commands you can use...")
		return
	end
	local words = getSearchWords()
	fillCategories(words)
	fillList(words)
end

local function onCategoryClick()
	local row = guiGridListGetSelectedItem(gui.categories)
	local category = row and row ~= -1 and gui.categoryRows and gui.categoryRows[row + 1]
	if category and category ~= selectedCategory then
		selectedCategory = category
		fillList(getSearchWords())
	end
end

local function onSearch()
	if searchTimer and isTimer(searchTimer) then
		killTimer(searchTimer)
	end
	searchTimer = setTimer(refresh, SEARCH_DELAY, 1)
end

local function onListDoubleClick(button)
	local command = getSelectedCommand()
	if button ~= "left" or not command then
		return
	elseif command.id then
		openNewCommand(command)
	else
		showDetails(command, "This one belongs to the server, so it can't be changed here.")
	end
end

-- For the "Create a new command" window
function getSelectedCategoryName()
	return Commands.CATEGORIES[selectedCategory] or "Chat"
end

function createCommandsTab(tab)
	local canEdit = canEditCmds()
	gui = { shown = {} }

	gui.categories = guiCreateGridList(0.005, 0.01, 0.215, canEdit and 0.915 or 0.98, true, tab)
	guiGridListAddColumn(gui.categories, "Category", 0.88)
	guiGridListSetSortingEnabled(gui.categories, false)

	local label = guiCreateLabel(0.23, 0.01, 0.07, 0.05, "Search:", true, tab)
	guiLabelSetVerticalAlign(label, "center")
	guiSetFont(label, "default-bold-small")
	gui.search = guiCreateEdit(0.3, 0.01, 0.695, 0.05, "", true, tab)

	gui.list = guiCreateGridList(0.23, 0.07, 0.765, 0.75, true, tab)
	guiGridListAddColumn(gui.list, "Command", 0.24)
	guiGridListAddColumn(gui.list, "Key", 0.1)
	guiGridListAddColumn(gui.list, "What it does", 0.46)
	guiGridListAddColumn(gui.list, "Who can use it", 0.3)
	guiGridListSetSortingEnabled(gui.list, false)

	gui.details = guiCreateLabel(0.235, 0.83, 0.755, 0.16, "", true, tab)
	guiLabelSetHorizontalAlign(gui.details, "left", true)

	if canEdit then
		gui.create = guiCreateButton(0.005, 0.935, 0.215, 0.055, "Create a new command", true, tab)
		guiSetFont(gui.create, "default-bold-small")
		addEventHandler("onClientGUIClick", gui.create, function()
			openNewCommand()
		end, false)
		addEventHandler("onClientGUIDoubleClick", gui.list, onListDoubleClick, false)
	end

	addEventHandler("onClientGUIClick", gui.categories, onCategoryClick, false)
	addEventHandler("onClientGUIClick", gui.list, function()
		showDetails(getSelectedCommand())
	end, false)
	addEventHandler("onClientGUIChanged", gui.search, onSearch, false)

	refresh()
	triggerServerEvent("help:requestCommands", resourceRoot, version)
end

addEvent("help:commands", true)
addEventHandler("help:commands", resourceRoot, function(newVersion, rows)
	if rows then
		version = newVersion
		commands = prepareCommands(rows)
		refresh()
	end
end)
