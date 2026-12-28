-- The computers of the hospital: medics search for a patient, read the file and add notes.

local WIDTH, HEIGHT = 760, 470
local KINDS = {
	examination = "Examination", ["x-ray"] = "X-ray", treatment = "Treatment", ["first aid"] = "First aid", defibrillator = "Defibrillator",
	prescription = "Prescription", bill = "Bill", note = "Note", death = "Death",
}
local screenWidth, screenHeight = guiGetScreenSize()
local gui -- everything in the window
local shown -- the character whose file is open

local function closeWindow()
	if gui then
		destroyElement(gui.window)
		gui, shown = nil, nil
		guiSetInputMode("allow_binds")
		showCursor(false)
	end
end

local function createWindow()
	if gui then
		return
	end
	gui = {}
	gui.window = guiCreateWindow((screenWidth - WIDTH) / 2, (screenHeight - HEIGHT) / 2, WIDTH, HEIGHT, "Patient files", false)
	guiWindowSetSizable(gui.window, false)
	guiSetInputMode("no_binds_when_editing")
	showCursor(true)

	gui.search = guiCreateEdit(12, 28, 160, 26, "", false, gui.window)
	local find = guiCreateButton(176, 28, 62, 26, "Search", false, gui.window)
	gui.people = guiCreateGridList(12, 60, 226, HEIGHT - 72, false, gui.window)
	guiGridListAddColumn(gui.people, "Patient", 0.6)
	guiGridListAddColumn(gui.people, "Last visit", 0.32)

	gui.name = guiCreateLabel(252, 28, 400, 18, "Choose a patient on the left", false, gui.window)
	guiSetFont(gui.name, "default-bold-small")
	gui.details = guiCreateLabel(252, 45, 400, 18, "", false, gui.window)
	gui.records = guiCreateGridList(252, 66, WIDTH - 264, HEIGHT - 150, false, gui.window)
	guiGridListSetSortingEnabled(gui.records, false)
	guiGridListAddColumn(gui.records, "Date", 0.23)
	guiGridListAddColumn(gui.records, "What", 0.17)
	guiGridListAddColumn(gui.records, "Details", 0.75)
	guiGridListAddColumn(gui.records, "By", 0.3)

	gui.note = guiCreateEdit(252, HEIGHT - 76, WIDTH - 354, 28, "", false, gui.window)
	guiEditSetMaxLength(gui.note, 200)
	gui.addNote = guiCreateButton(WIDTH - 96, HEIGHT - 76, 84, 28, "Add note", false, gui.window)
	local close = guiCreateButton(252, HEIGHT - 42, WIDTH - 264, 28, "Close", false, gui.window)
	guiSetEnabled(gui.note, false)
	guiSetEnabled(gui.addNote, false)

	local function search()
		triggerServerEvent("hospital:file:search", resourceRoot, guiGetText(gui.search))
	end
	addEventHandler("onClientGUIClick", find, search, false)
	addEventHandler("onClientGUIAccepted", gui.search, search, false)
	addEventHandler("onClientGUIClick", gui.people, function()
		local row = guiGridListGetSelectedItem(gui.people)
		local character = row ~= -1 and guiGridListGetItemData(gui.people, row, 1)
		if character then
			triggerServerEvent("hospital:file:open", resourceRoot, character)
		end
	end, false)
	local function addNote()
		local text = guiGetText(gui.note)
		if shown and text ~= "" then
			guiSetText(gui.note, "")
			triggerServerEvent("hospital:file:note", resourceRoot, shown, text)
		end
	end
	addEventHandler("onClientGUIClick", gui.addNote, addNote, false)
	addEventHandler("onClientGUIAccepted", gui.note, addNote, false)
	addEventHandler("onClientGUIClick", close, closeWindow, false)
end

function openPatientFiles()
	createWindow()
	triggerServerEvent("hospital:file:search", resourceRoot, "")
end

addEvent("hospital:file:results", true)
addEventHandler("hospital:file:results", resourceRoot, function(people, name)
	if not gui then
		return
	end
	guiGridListClear(gui.people)
	for _, person in ipairs(people) do
		local row = guiGridListAddRow(gui.people, person.name, person.date)
		guiGridListSetItemData(gui.people, row, 1, tonumber(person.id))
	end
	if #people == 0 then
		guiGridListAddRow(gui.people, name == "" and "No patients yet" or "Nobody found", "")
	end
end)

addEvent("hospital:file", true)
addEventHandler("hospital:file", resourceRoot, function(person, records)
	local isNew = not gui
	createWindow()
	if isNew then
		triggerServerEvent("hospital:file:search", resourceRoot, "")
	end
	shown = person.id
	guiSetText(gui.name, person.name)
	guiSetText(gui.details, ("%d years, %d cm, %d kg, died %d times"):format(person.age, person.height, person.weight, person.deaths))
	guiSetEnabled(gui.note, true)
	guiSetEnabled(gui.addNote, true)
	guiGridListClear(gui.records)
	for _, record in ipairs(records) do
		local text = record.text
		if record.kind == "prescription" then
			text = text .. (tonumber(record.used) == 1 and " (used)" or " (not used yet)")
		end
		guiGridListAddRow(gui.records, record.date, KINDS[record.kind] or record.kind, text, record.author)
	end
	if #records == 0 then
		guiGridListAddRow(gui.records, "", "", "Nothing in this file yet", "")
	end
end)

addEventHandler("onClientPlayerWasted", localPlayer, closeWindow)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if gui then
		guiSetInputMode("allow_binds")
		showCursor(false)
	end
end)
