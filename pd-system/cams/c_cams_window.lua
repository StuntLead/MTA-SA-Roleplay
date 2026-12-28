-- The tabs "Drones & cams" and "Recordings" of the CCTV window (cctv/c_cctv.lua), for officers.

CamsWindow = {}

local REFRESH_INTERVAL = 3000

local tabs = nil -- { live = { tab, grid, columns, buttons, list }, recordings = the same }
local refreshTimer = nil
local isLeader = false
local confirmDeleteID = nil

local function getSelected(part)
	local row = guiGridListGetSelectedItem(part.grid)
	return row and row ~= -1 and part.list[row + 1] or nil
end

local function setText(part, row, column, text, r, g, b)
	guiGridListSetItemText(part.grid, row, part.columns[column], text, false, false)
	if r then
		guiGridListSetItemColor(part.grid, row, part.columns[column], r, g, b)
	end
end

local function updateButtons()
	local live, recordings = tabs.live, tabs.recordings
	local entry = getSelected(live)
	guiSetEnabled(live.buttons.watch, entry ~= nil and entry.camera ~= localPlayer and (entry.isInUse or entry.kind ~= "Drone"))
	guiSetEnabled(live.buttons.replay, entry ~= nil and entry.seconds > 1)
	guiSetEnabled(live.buttons.save, entry ~= nil and entry.seconds > 1)

	local recording = getSelected(recordings)
	if not recording or recording.id ~= confirmDeleteID then
		confirmDeleteID = nil
	end
	guiSetEnabled(recordings.buttons.watch, recording ~= nil)
	guiSetEnabled(recordings.buttons.delete, recording ~= nil and isLeader)
	guiSetText(recordings.buttons.delete, confirmDeleteID and "Click again to delete" or "Delete")
end

-- Fills a grid again, and keeps the same row selected
local function fill(part, list, key, addRow)
	local selected = getSelected(part)
	part.list = list
	guiGridListClear(part.grid)
	for _, entry in ipairs(list) do
		local row = guiGridListAddRow(part.grid)
		addRow(row, entry)
		if selected and selected[key] == entry[key] then
			guiGridListSetSelectedItem(part.grid, row, 1)
		end
	end
	updateButtons()
end

local function createPart(panel, title, width, height, columns)
	local tab = guiCreateTab(title, panel)
	local grid = guiCreateGridList(8, 8, width - 16, height - 82, false, tab)
	guiGridListSetSortingEnabled(grid, false)
	local part = { tab = tab, grid = grid, columns = {}, buttons = {}, list = {} }
	for _, column in ipairs(columns) do
		part.columns[column[1]] = guiGridListAddColumn(grid, column[2], column[3])
	end
	return part
end

local function addButton(part, name, x, y, width, text, onPress)
	local button = guiCreateButton(x, y, width, 30, text, false, part.tab)
	part.buttons[name] = button
	addEventHandler("onClientGUIClick", button, function(mouseButton)
		if mouseButton == "left" then
			onPress()
		end
	end, false)
end

local function sendForCamera(event)
	return function()
		local entry = getSelected(tabs.live)
		if entry then
			triggerServerEvent(event, resourceRoot, entry.camera)
		end
	end
end

local function watchRecording()
	local recording = getSelected(tabs.recordings)
	if recording then
		triggerServerEvent("cams:watchRecording", resourceRoot, recording.id)
	end
end

local function deleteRecording()
	local recording = getSelected(tabs.recordings)
	if recording and confirmDeleteID == recording.id then
		confirmDeleteID = nil
		triggerServerEvent("cams:deleteRecording", resourceRoot, recording.id)
	elseif recording then
		confirmDeleteID = recording.id
	end
	updateButtons()
end

-- Adds the tabs to the panel of the window. The tab is the one to show first, if any.
function CamsWindow.open(panel, width, height, tab)
	tabs = {
		live = createPart(panel, "Drones & cams", width, height, {
			{ "kind", "Camera", 0.14 }, { "name", "Officer, car or pilot", 0.37 }, { "area", "Location", 0.28 }, { "status", "Status", 0.14 },
		}),
		recordings = createPart(panel, "Recordings", width, height, {
			{ "kind", "Camera", 0.12 }, { "name", "Officer, car or pilot", 0.3 }, { "area", "Location", 0.22 }, { "date", "Recorded", 0.18 }, { "givenBy", "From", 0.14 },
		}),
	}
	local y = height - 66
	addButton(tabs.live, "watch", 8, y, 150, "Watch live", sendForCamera("cams:view"))
	addButton(tabs.live, "replay", 166, y, 150, "Replay last 3 minutes", sendForCamera("cams:replay"))
	addButton(tabs.live, "save", 324, y, 150, "Save last 3 minutes", sendForCamera("cams:save"))
	addButton(tabs.recordings, "watch", 8, y, 150, "Watch", watchRecording)
	addButton(tabs.recordings, "delete", 166, y, 150, "Delete", deleteRecording)

	for _, part in pairs(tabs) do
		addEventHandler("onClientGUIClick", part.grid, updateButtons, false)
	end
	addEventHandler("onClientGUIDoubleClick", tabs.live.grid, sendForCamera("cams:view"), false)
	addEventHandler("onClientGUIDoubleClick", tabs.recordings.grid, watchRecording, false)

	if tab and tabs[tab] then
		guiSetSelectedTab(panel, tabs[tab].tab)
	end
	updateButtons()
	triggerServerEvent("cams:list", resourceRoot)
	triggerServerEvent("cams:recordings", resourceRoot)
	refreshTimer = setTimer(function()
		triggerServerEvent("cams:list", resourceRoot)
	end, REFRESH_INTERVAL, 0)
end

-- The window with the tabs is gone
function CamsWindow.close()
	if tabs then
		tabs, confirmDeleteID = nil, nil
		killTimer(refreshTimer)
	end
end

addEvent("cams:list", true)
addEventHandler("cams:list", resourceRoot, function(list)
	if tabs then
		local part = tabs.live
		fill(part, list, "camera", function(row, entry)
			setText(part, row, "kind", entry.kind)
			setText(part, row, "name", entry.name)
			setText(part, row, "area", entry.area)
			if entry.isInUse then
				setText(part, row, "status", entry.status, 0, 255, 0)
			else
				setText(part, row, "status", entry.status, 170, 170, 170)
			end
		end)
	end
end)

addEvent("cams:recordings", true)
addEventHandler("cams:recordings", resourceRoot, function(list, isLSPDLeader)
	if tabs then
		isLeader = isLSPDLeader
		local part = tabs.recordings
		fill(part, list, "id", function(row, recording)
			setText(part, row, "kind", Cams.NAMES[recording.kind] or "Dash cam")
			setText(part, row, "name", recording.name)
			setText(part, row, "area", recording.area)
			setText(part, row, "date", Cams.formatDate(recording.recorded))
			setText(part, row, "givenBy", recording.givenBy)
		end)
	end
end)
