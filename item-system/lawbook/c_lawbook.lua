-- The window of the San Andreas Law Book (item 282). Its text is in g_laws.lua.

local WIDTH, HEIGHT = 760, 520
local LIST_WIDTH = 330

local window, search, chapterBox, list, heading, text, previousButton, nextButton
local shown = {} -- the laws in the list, each with its row
local current -- the place of the open one in shown

local function getChapterTitle(number)
	return "Chapter " .. number .. " - " .. LawBook.CHAPTERS[number].name
end

-- An entry is a law in a list, as LawBook.fillGrid returns it.
function LawBook.getText(entry)
	local law = entry.law
	local lines = { law[3], "", "" }
	if law.fine or law.jail then
		table.insert(lines, "PUNISHMENT")
		table.insert(lines, "")
	end
	table.insert(lines, "Kind: " .. LawBook.getKind(law))
	if law.fine then
		table.insert(lines, ("Fine: $%s to $%s"):format(exports.global:formatMoney(law.fine[1]), exports.global:formatMoney(law.fine[2])))
	end
	if law.jail then
		table.insert(lines, ("Jail: %s to %s"):format(LawBook.formatTime(law.jail[1]), LawBook.formatTime(law.jail[2])))
	end
	if law.license then
		table.insert(lines, "License: can be taken away")
	end
	table.insert(lines, "")
	table.insert(lines, "")
	table.insert(lines, getChapterTitle(entry.chapter))
	return table.concat(lines, "\n")
end

local function openLaw(index)
	current = index
	local entry = index and shown[index]
	guiSetText(heading, entry and ("Article %d - %s"):format(entry.law[1], entry.law[2]) or LawBook.TITLE)
	guiSetText(text, entry and LawBook.getText(entry) or LawBook.PREFACE)
	guiMemoSetCaretIndex(text, 0)
	guiSetEnabled(previousButton, index ~= nil)
	guiSetEnabled(nextButton, (index or 0) < #shown)
	if entry then
		guiGridListSetSelectedItem(list, entry.row, 1)
	else
		guiGridListSetSelectedItem(list, 0, 0) -- nothing
	end
end

local function fits(law, words)
	local content = (law[1] .. " " .. law[2] .. " " .. law[3]):lower()
	for word in words:lower():gmatch("%S+") do
		if not content:find(word, 1, true) then
			return false
		end
	end
	return true
end

-- Shows the laws with these words that isWanted(law, chapter number) allows, below the names of their chapters.
-- Returns them as a list of { law, chapter = its number, row }.
function LawBook.fillGrid(grid, words, isWanted)
	guiGridListClear(grid)
	local entries = {}
	for number, chapter in ipairs(LawBook.CHAPTERS) do
		local hasTitle = false
		for _, law in ipairs(chapter.laws) do
			if isWanted(law, number) and fits(law, words) then
				if not hasTitle then
					hasTitle = true
					local titleRow = guiGridListAddRow(grid)
					guiGridListSetItemText(grid, titleRow, 1, "Chapter " .. number, true, false)
					guiGridListSetItemText(grid, titleRow, 2, chapter.name, true, false)
				end
				local row = guiGridListAddRow(grid)
				guiGridListSetItemText(grid, row, 1, tostring(law[1]), false, false)
				guiGridListSetItemText(grid, row, 2, law[2], false, false)
				table.insert(entries, { law = law, chapter = number, row = row })
			end
		end
	end
	if #entries == 0 then
		guiGridListSetItemText(grid, guiGridListAddRow(grid), 2, "Nothing found", true, false)
	end
	return entries
end

local function fillList()
	local onlyChapter = guiComboBoxGetSelected(chapterBox)
	shown = LawBook.fillGrid(list, guiGetText(search), function(_, chapter)
		return onlyChapter < 1 or onlyChapter == chapter
	end)
	openLaw(nil)
end

local function clickList()
	local row = guiGridListGetSelectedItem(list)
	for index, entry in ipairs(shown) do
		if entry.row == row then
			return openLaw(index)
		end
	end
	openLaw(current) -- next to the rows: the open law stays chosen
end

local function turnPage(step)
	local index = (current or 0) + step
	openLaw(shown[index] and index or nil)
end

local function closeBook()
	if window then
		destroyElement(window)
		window = nil
		guiSetInputMode("allow_binds")
		showCursor(false)
	end
end

local function openBook()
	closeBook()
	local screenWidth, screenHeight = guiGetScreenSize()
	window = guiCreateWindow((screenWidth - WIDTH) / 2, (screenHeight - HEIGHT) / 2, WIDTH, HEIGHT, LawBook.TITLE, false)
	guiWindowSetSizable(window, false)

	guiCreateLabel(12, 32, 50, 20, "Search:", false, window)
	search = guiCreateEdit(62, 28, LIST_WIDTH - 50, 24, "", false, window)
	list = guiCreateGridList(12, 60, LIST_WIDTH, HEIGHT - 112, false, window)
	guiGridListSetSortingEnabled(list, false)
	guiGridListSetSelectionMode(list, 0)
	guiGridListAddColumn(list, "Article", 0.24)
	guiGridListAddColumn(list, "Law", 0.66)

	local left = 12 + LIST_WIDTH + 12
	local width = WIDTH - left - 12
	heading = guiCreateLabel(left, 64, width, 20, "", false, window)
	guiSetFont(heading, "default-bold-small")
	text = guiCreateMemo(left, 88, width, HEIGHT - 140, "", false, window)
	guiMemoSetReadOnly(text, true)
	-- made after the text, so that it opens on top of it
	chapterBox = guiCreateComboBox(left, 28, width, 270, "All chapters", false, window)
	guiComboBoxAddItem(chapterBox, "All chapters")
	for number in ipairs(LawBook.CHAPTERS) do
		guiComboBoxAddItem(chapterBox, getChapterTitle(number))
	end

	local buttonY = HEIGHT - 42
	previousButton = guiCreateButton(left, buttonY, 100, 30, "< Previous", false, window)
	nextButton = guiCreateButton(left + 108, buttonY, 100, 30, "Next >", false, window)
	local closeButton = guiCreateButton(WIDTH - 112, buttonY, 100, 30, "Close", false, window)

	addEventHandler("onClientGUIChanged", search, fillList, false)
	addEventHandler("onClientGUIComboBoxAccepted", chapterBox, fillList, false)
	addEventHandler("onClientGUIClick", list, clickList, false)
	addEventHandler("onClientGUIClick", previousButton, function() turnPage(-1) end, false)
	addEventHandler("onClientGUIClick", nextButton, function() turnPage(1) end, false)
	addEventHandler("onClientGUIClick", closeButton, closeBook, false)

	guiSetInputMode("no_binds_when_editing")
	showCursor(true)
	fillList()
end

addEvent("lawbook:open", true)
addEventHandler("lawbook:open", resourceRoot, openBook)
