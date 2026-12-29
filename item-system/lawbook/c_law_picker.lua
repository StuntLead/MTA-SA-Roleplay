--[[
	The window in which an officer chooses articles of the law book, for /ticket and /arrest of the other resources.
	With OK it triggers an event of the resource that opened it, on its root element and with the numbers of the articles.
]]

local WIDTH, HEIGHT = 790, 470
local LEFT_WIDTH = 460

local picker -- { window, command, numbers, event, owner, shown, and its elements }

local function getEntry()
	local row = guiGridListGetSelectedItem(picker.list)
	for _, entry in ipairs(picker.shown) do
		if entry.row == row then
			return entry
		end
	end
end

local function showLaw()
	local entry = getEntry()
	guiSetText(picker.text, entry and LawBook.getText(entry) or "Click on an article to read it.")
	guiMemoSetCaretIndex(picker.text, 0)
	guiSetEnabled(picker.add, entry ~= nil and #picker.numbers < LawBook.MAX_ARTICLES)
end

local function fillList()
	picker.shown = LawBook.fillGrid(picker.list, guiGetText(picker.search), function(law)
		return LawBook.isUsable(picker.command, law)
	end)
	for _, entry in ipairs(picker.shown) do
		local fine, jail = entry.law.fine, entry.law.jail
		guiGridListSetItemText(picker.list, entry.row, 3,
			fine and ("$%s - $%s"):format(exports.global:formatMoney(fine[1]), exports.global:formatMoney(fine[2])) or "-", false, false)
		guiGridListSetItemText(picker.list, entry.row, 4, jail and ("%d - %d min"):format(jail[1], jail[2]) or "-", false, false)
	end
	showLaw()
end

local function fillChosen()
	guiGridListClear(picker.chosen)
	for _, number in ipairs(picker.numbers) do
		local row = guiGridListAddRow(picker.chosen)
		guiGridListSetItemText(picker.chosen, row, 1, tostring(number), false, false)
		guiGridListSetItemText(picker.chosen, row, 2, LawBook.getLaw(number)[2], false, false)
	end
	local limits, problem = getLawLimits(picker.command, picker.numbers)
	guiSetText(picker.limits, limits and getLawLimitsText(limits) or problem)
	guiLabelSetColor(picker.limits, 255, limits and 255 or 194, limits and 255 or 14)
	guiSetEnabled(picker.ok, limits ~= nil or #picker.numbers == 0)
	guiSetEnabled(picker.add, getEntry() ~= nil and #picker.numbers < LawBook.MAX_ARTICLES)
end

local function addLaw()
	local entry = getEntry()
	if entry and #picker.numbers < LawBook.MAX_ARTICLES then
		table.insert(picker.numbers, entry.law[1])
		fillChosen()
	end
end

local function removeLaw()
	local row = guiGridListGetSelectedItem(picker.chosen)
	if row and row >= 0 and picker.numbers[row + 1] then
		table.remove(picker.numbers, row + 1)
		fillChosen()
	end
end

--Exported
function closeLawPicker()
	if picker then
		destroyElement(picker.window)
		picker = nil
	end
end

local function confirm()
	local event, owner, numbers = picker.event, picker.owner, picker.numbers
	closeLawPicker()
	triggerEvent(event, owner, numbers)
end

--Exported
-- command: "ticket" or "arrest". numbers: the articles that are chosen already. event: an event of the resource that calls this.
function openLawPicker(command, numbers, event)
	closeLawPicker()
	local screenWidth, screenHeight = guiGetScreenSize()
	local window = guiCreateWindow((screenWidth - WIDTH) / 2, (screenHeight - HEIGHT) / 2, WIDTH, HEIGHT, "Choose articles - " .. LawBook.TITLE, false)
	guiWindowSetSizable(window, false)
	guiSetProperty(window, "AlwaysOnTop", "True")
	picker = { window = window, command = command, numbers = {}, event = event, owner = sourceResourceRoot, shown = {} }
	for _, number in ipairs(numbers) do
		if LawBook.getLaw(number) then
			table.insert(picker.numbers, number)
		end
	end

	guiCreateLabel(12, 32, 50, 20, "Search:", false, window)
	picker.search = guiCreateEdit(62, 28, LEFT_WIDTH - 50, 24, "", false, window)
	picker.list = guiCreateGridList(12, 60, LEFT_WIDTH, 250, false, window)
	guiGridListSetSortingEnabled(picker.list, false)
	for _, column in ipairs({ { "Article", 0.13 }, { "Law", 0.42 }, { "Fine", 0.23 }, { "Jail", 0.17 } }) do
		guiGridListAddColumn(picker.list, column[1], column[2])
	end
	picker.text = guiCreateMemo(12, 318, LEFT_WIDTH, 98, "", false, window)
	guiMemoSetReadOnly(picker.text, true)
	picker.add = guiCreateButton(12, 426, 130, 32, "Add article >", false, window)
	guiCreateLabel(152, 434, 320, 20, "Or double-click on it. Add it twice if they did it twice.", false, window)

	local left = LEFT_WIDTH + 24
	local width = WIDTH - left - 12
	guiSetFont(guiCreateLabel(left, 32, width, 20, "Chosen articles", false, window), "default-bold-small")
	picker.chosen = guiCreateGridList(left, 60, width, 210, false, window)
	guiGridListSetSortingEnabled(picker.chosen, false)
	guiGridListAddColumn(picker.chosen, "Article", 0.2)
	guiGridListAddColumn(picker.chosen, "Law", 0.7)
	local remove = guiCreateButton(left, 278, 130, 32, "< Remove article", false, window)
	picker.limits = guiCreateLabel(left, 322, width, 94, "", false, window)
	guiLabelSetHorizontalAlign(picker.limits, "left", true)
	picker.ok = guiCreateButton(left, 426, 142, 32, "OK", false, window)
	local cancel = guiCreateButton(WIDTH - 154, 426, 142, 32, "Cancel", false, window)

	addEventHandler("onClientGUIChanged", picker.search, fillList, false)
	addEventHandler("onClientGUIClick", picker.list, showLaw, false)
	addEventHandler("onClientGUIDoubleClick", picker.list, addLaw, false)
	addEventHandler("onClientGUIDoubleClick", picker.chosen, removeLaw, false)
	addEventHandler("onClientGUIClick", picker.add, addLaw, false)
	addEventHandler("onClientGUIClick", remove, removeLaw, false)
	addEventHandler("onClientGUIClick", picker.ok, confirm, false)
	addEventHandler("onClientGUIClick", cancel, closeLawPicker, false)
	fillList()
	fillChosen()
end

addEventHandler("onClientResourceStop", root, function()
	if picker and source == picker.owner then
		closeLawPicker()
	end
end)
