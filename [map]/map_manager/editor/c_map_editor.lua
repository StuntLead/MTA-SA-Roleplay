--[[
	The map editor: /mapeditor lists all maps, and opening one starts the editor with its free camera.

	While it is open, the global Editor has everything the other parts need to know. It is nil otherwise. The changes
	stay on this player's screen until the map is saved, and other players only ever see maps that are on.
]]

Editor = nil

local LIST_WIDTH, LIST_HEIGHT = 640, 440
local SEND_SPEED = 1000000 -- bytes per second
local CONFIRM_TIME = 3000 -- ms
local BACKUP_TIME = 30000 -- ms
local UNFREEZE_DELAY = 1000 -- ms until the ground below the character is loaded again
local GO_TO_DISTANCE = 100 -- metres. The camera flies to a map that is further away than this.

local screenWidth, screenHeight = guiGetScreenSize()

local list -- the window with all maps
local backupToRestore -- unsaved changes that will be shown as soon as their map is open
local unfreezeTimer

local function say(text, isGood)
	outputChatBox(text, isGood and 0 or 255, isGood and 255 or 0, 0)
end

-- THE LIST OF MAPS

local function closeList()
	if list then
		destroyElement(list.window)
		list = nil
		showCursor(false)
		guiSetInputMode("allow_binds")
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function getSelectedMap()
	for _, map in ipairs(list.maps) do
		if map.id == list.selectedId then
			return map
		end
	end
end

local function refreshListButtons()
	local map = getSelectedMap()
	local isFree = map ~= nil and not map.editor
	local isSaved = isFree and not map.file
	guiSetEnabled(list.open, isFree)
	guiSetEnabled(list.power, isSaved)
	guiSetEnabled(list.delete, isSaved)
	guiSetText(list.power, map and map.enabled == 1 and "Turn off" or "Turn on")
	local isAsking = map and list.askedFor == map.id and getTickCount() - list.askedAt < CONFIRM_TIME
	guiSetText(list.delete, isAsking and "Click again!" or "Delete")
end

local function refreshList()
	local search = guiGetText(list.search):lower()
	guiGridListClear(list.grid)
	for _, map in ipairs(list.maps) do
		if ("#" .. map.id .. " " .. map.name):lower():find(search, 1, true) then
			local status = map.file and "Ready-made" or map.enabled == 1 and "On" or map.approved == 0 and "Waiting for approval" or map.approved == 2 and "Declined" or "Off"
			local row = guiGridListAddRow(list.grid)
			guiGridListSetItemText(list.grid, row, 1, tostring(map.id), false, true)
			guiGridListSetItemText(list.grid, row, 2, map.name, false, false)
			guiGridListSetItemText(list.grid, row, 3, map.editor and "Open: " .. map.editor or status, false, false)
			guiGridListSetItemText(list.grid, row, 4, tostring(map.objects), false, true)
			guiGridListSetItemText(list.grid, row, 5, map.maker or "-", false, false)
			guiGridListSetItemData(list.grid, row, 1, map.id)
			if map.enabled == 1 then
				guiGridListSetItemColor(list.grid, row, 3, 90, 230, 90)
			end
			if list.selectedId == map.id then
				guiGridListSetSelectedItem(list.grid, row, 1)
			end
		end
	end
	refreshListButtons()
end

local function openMap(mapId, backup)
	backupToRestore = backup
	triggerServerEvent("mapEditor:open", resourceRoot, mapId)
end

local startEditor

local function openReadyMap(map)
	EditorReady.load(map, function(entries)
		if not list then
			return
		elseif entries then
			startEditor(nil, map.name, false, entries, false, true)
		else
			say("This map couldn't be loaded. Try it again.")
		end
	end)
end

local function openSelectedMap(map)
	if map.file then
		openReadyMap(map)
	else
		openMap(map.id)
	end
end

local function continueBackup()
	local backup = list.backup
	if backup.mapId then
		openMap(backup.mapId, backup)
	else
		startEditor(nil, backup.name, false, MapEditor.unpack(backup.content), true)
	end
end

local function selectClickedMap()
	local row = guiGridListGetSelectedItem(list.grid)
	list.selectedId = row and row >= 0 and guiGridListGetItemData(list.grid, row, 1) or nil
	refreshListButtons()
end

local function onListClick(button)
	if button ~= "left" then
		return
	end
	local map = getSelectedMap()
	if source == list.close then
		closeList()
	elseif source == list.new then
		startEditor(nil, "New map", false, {})
	elseif source == list.open and map then
		openSelectedMap(map)
	elseif source == list.power and map then
		triggerServerEvent("mapEditor:turn", resourceRoot, map.id, map.enabled ~= 1)
	elseif source == list.delete and map then
		if list.askedFor == map.id and getTickCount() - list.askedAt < CONFIRM_TIME then
			list.askedFor = nil
			triggerServerEvent("mapEditor:delete", resourceRoot, map.id)
		else
			list.askedFor, list.askedAt = map.id, getTickCount()
			setTimer(function()
				if list then
					refreshListButtons()
				end
			end, CONFIRM_TIME + 50, 1)
		end
		refreshListButtons()
	elseif source == list.continue then
		continueBackup()
	elseif source == list.forget then
		EditorMap.deleteBackup()
		for _, element in ipairs({ list.backupLabel, list.continue, list.forget }) do
			guiSetVisible(element, false)
		end
	elseif source == list.grid then
		selectClickedMap()
	end
end

local function onListDoubleClick()
	if source ~= list.grid then
		return
	end
	selectClickedMap()
	local map = getSelectedMap()
	if map and not map.editor then
		openSelectedMap(map)
	end
end

local function openList()
	list = { maps = {}, backup = EditorMap.readBackup() }
	local window = guiCreateWindow((screenWidth - LIST_WIDTH) / 2, (screenHeight - LIST_HEIGHT) / 2, LIST_WIDTH, LIST_HEIGHT, "Map editor", false)
	guiWindowSetSizable(window, false)
	list.window = window

	guiCreateLabel(10, 29, 50, 20, "Search", false, window)
	list.search = guiCreateEdit(60, 25, 570, 24, "", false, window)
	list.grid = guiCreateGridList(10, 55, 620, list.backup and 302 or 336, false, window)
	guiGridListSetSortingEnabled(list.grid, false)
	guiGridListAddColumn(list.grid, "ID", 0.08)
	guiGridListAddColumn(list.grid, "Name", 0.38)
	guiGridListAddColumn(list.grid, "Status", 0.22)
	guiGridListAddColumn(list.grid, "Objects", 0.11)
	guiGridListAddColumn(list.grid, "Made by", 0.16)

	if list.backup then
		local time = getRealTime(list.backup.time)
		local text = ("Unsaved changes to \"%s\" from %02d:%02d on %d/%d."):format(list.backup.name:sub(1, 40), time.hour, time.minute, time.monthday, time.month + 1)
		list.backupLabel = guiCreateLabel(10, 368, 400, 20, text, false, window)
		guiLabelSetColor(list.backupLabel, 255, 200, 90)
		list.continue = guiCreateButton(420, 363, 103, 28, "Continue", false, window)
		list.forget = guiCreateButton(527, 363, 103, 28, "Throw away", false, window)
	end

	for index, button in ipairs({ { "new", "New map" }, { "open", "Open" }, { "power", "Turn on" }, { "delete", "Delete" }, { "close", "Close" } }) do
		list[button[1]] = guiCreateButton(10 + (index - 1) * 125, 400, 120, 30, button[2], false, window)
	end
	refreshListButtons()

	addEventHandler("onClientGUIClick", window, onListClick)
	addEventHandler("onClientGUIDoubleClick", window, onListDoubleClick)
	addEventHandler("onClientGUIChanged", list.search, refreshList, false)
	showCursor(true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)
	triggerServerEvent("mapEditor:requestList", resourceRoot)
end

addEvent("mapEditor:list", true)
addEventHandler("mapEditor:list", resourceRoot, function(maps)
	if list and maps then
		for index, map in ipairs(EditorReady.maps) do
			table.insert(maps, index, map)
		end
		list.maps = maps
		refreshList()
	elseif list then
		say("The list of maps couldn't be loaded.")
	end
end)

addCommandHandler("mapeditor", function()
	if not canUseMapEditor(localPlayer) then
		return
	end
	if Editor then
		say("The map editor is already open.")
	elseif list then
		closeList()
	elseif getElementData(localPlayer, "exclusiveGUI") then
		say("Close the other window first.")
	else
		openList()
	end
end, false)

-- SAVING

function hasEditorChanged()
	return EditorMap.hasChanged() or Editor.name ~= Editor.savedName
end

-- Saves the map. It also turns it on or off if told to.
function saveEditor(shouldBeOn)
	if Editor.saving then
		return
	end
	local name = Editor.name:gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then
		say("Give the map a name first.")
		return
	end
	if EditorMap.getCount() > MapEditor.MAX_ENTRIES then
		say("This map has too many objects. The limit is " .. MapEditor.MAX_ENTRIES .. ".")
		return
	end
	EditorTools.release()
	Editor.saving = { state = EditorMap.getState(), name = Editor.name }
	triggerLatentServerEvent("mapEditor:save", SEND_SPEED, false, resourceRoot, Editor.mapId or false, name, EditorMap.getContent(), shouldBeOn)
	EditorPanel.refresh()
end

local function dropBackup()
	if Editor.hasBackup then
		Editor.hasBackup = false
		EditorMap.deleteBackup()
	end
end

addEvent("mapEditor:saved", true)
addEventHandler("mapEditor:saved", resourceRoot, function(isSaved, mapId, isOn)
	if not Editor or not Editor.saving then
		return
	end
	local saving = Editor.saving
	Editor.saving = nil
	if mapId and mapId ~= Editor.mapId then
		if Editor.mapId then
			exports.map_load:releaseMap(Editor.mapId)
		end
		Editor.mapId = mapId
		exports.map_load:holdMap(mapId)
	end
	if isSaved then
		Editor.isOn = isOn
		Editor.savedName = saving.name
		EditorMap.markSaved(saving.state)
		if not hasEditorChanged() then
			dropBackup()
		end
	end
	EditorPanel.refresh()
end)

local function updateBackup()
	if hasEditorChanged() and Editor.backedUp ~= EditorMap.getState() then
		Editor.backedUp = EditorMap.getState()
		Editor.hasBackup = true
		EditorMap.writeBackup()
	end
end

-- KEYS AND MOUSE

local function getCursor()
	local x, y = getCursorPosition()
	if x then
		return x * screenWidth, y * screenHeight
	end
end

local function isBusy()
	return Editor.drag ~= nil or Editor.press ~= nil
end

local function goToSelection()
	local middle = Editor.target and { Editor.target.entry.x, Editor.target.entry.y, Editor.target.entry.z } or EditorTools.getSelectionMiddle()
	if not middle and Editor.selection[1] then
		local entry = EditorMap.get(Editor.selection[1])
		middle = { entry.x, entry.y, entry.z }
	end
	if middle then
		EditorCamera.goTo(middle[1], middle[2], middle[3], 30)
	end
end

local KEYS = {
	mouse_wheel_up = function(cursorX) if cursorX then EditorCamera.zoom(1) end end,
	mouse_wheel_down = function(cursorX) if cursorX then EditorCamera.zoom(-1) end end,
	delete = function() if not isBusy() and not Editor.carry then EditorTools.deleteSelection() end end,
	backspace = function() EditorTools.stopPlacing() end,
	home = goToSelection,
	["1"] = function() EditorPanel.setTool("move") end,
	["2"] = function() EditorPanel.setTool("turn") end,
}
for key in pairs(EditorCamera.KEYS) do
	KEYS[key] = function()
		EditorCamera.press(key)
	end
end

local CTRL_KEYS = {
	z = function() EditorTools.stopPlacing() EditorTools.undo() end,
	y = function() EditorTools.stopPlacing() EditorTools.redo() end,
	c = function() EditorTools.copy() end,
	v = function() EditorTools.paste() end,
	s = function() saveEditor() end,
}

local function getWorldCursor()
	local x, y = getCursor()
	if x and not EditorPanel.isOver(x, y) then
		return x, y
	end
end

-- Bound keys do nothing while the player is typing.
local function onKey(key)
	local cursorX, cursorY = getWorldCursor()
	if Editor.carry and cursorX and key == "mouse_wheel_up" then
		EditorTools.turnCarry(1)
	elseif Editor.carry and cursorX and key == "mouse_wheel_down" then
		EditorTools.turnCarry(-1)
	else
		KEYS[key](cursorX, cursorY)
	end
end

-- The combinations with Ctrl come first and stop the key from doing anything else. Y would open the team chat.
local function onAnyKey(key, isDown)
	local action = CTRL_KEYS[key]
	if not action or not isDown or not EditorCamera.isCtrlHeld() or EditorPanel.isTyping()
		or isChatBoxInputActive() or isConsoleActive() or isMainMenuActive() then
		return
	end
	cancelEvent()
	if not isBusy() then
		action()
		EditorPanel.refresh()
	end
end

local function onMouse(button, state)
	local cursorX, cursorY = getWorldCursor()
	if state ~= "down" or not cursorX then
		return
	end
	EditorPanel.stopTyping()
	if button == "right" then
		Editor.looking = { x = cursorX, y = cursorY, startedAt = getTickCount() }
	elseif button == "left" then
		EditorTools.onMouseDown(cursorX, cursorY)
	end
end

-- Holding the right mouse button looks around, and a short click stops placing.
local function updateLooking(cursorX, cursorY)
	local looking = Editor.looking
	if not looking then
		return
	end
	if getKeyState("mouse2") and cursorX then
		looking.hasMoved = looking.hasMoved or getDistanceBetweenPoints2D(cursorX, cursorY, looking.x, looking.y) > 4
		EditorCamera.look(cursorX, cursorY)
	else
		Editor.looking = nil
		EditorCamera.stopLooking()
		if not looking.hasMoved and getTickCount() - looking.startedAt < 400 then
			EditorTools.stopPlacing()
		end
	end
end

local closeByForce

local function onFrame()
	if getElementInterior(localPlayer) ~= Editor.interior or getElementDimension(localPlayer) ~= Editor.dimension then
		closeByForce()
		return
	end
	if not isElementFrozen(localPlayer) then
		setElementFrozen(localPlayer, true) -- the ground may be gone while the camera is far away
	end

	local cursorX, cursorY = getCursor()
	local worldX, worldY = getWorldCursor()
	updateLooking(cursorX, cursorY)
	EditorTools.update(cursorX, cursorY, worldX, worldY)

	local text = "Click: select  |  Ctrl+click: add  |  Drag a box: select several  |  Drag what is selected: move it over the ground"
	if Editor.carry then
		text = "Click: place it  |  Shift+click: place it and keep going  |  Wheel: turn  |  Right click: stop"
	elseif Editor.selection[1] or Editor.target then
		text = "Delete: remove  |  Ctrl+C, Ctrl+V: copy  |  Ctrl+Z, Ctrl+Y: undo, redo  |  Alt: no fixed steps  |  Home: go to it"
	end
	EditorTools.drawText(text, screenWidth / 2, screenHeight - 78, tocolor(255, 255, 255), "center")
	EditorTools.drawText("Camera:  W A S D: fly  |  Q / E: down / up  |  Shift: faster  |  Alt: slower  |  Hold right mouse: look around  |  Wheel: closer / further",
		screenWidth / 2, screenHeight - 60, tocolor(255, 255, 255), "center")
end

-- OPENING AND CLOSING

local function protectPlayer()
	cancelEvent()
end

local function unfreeze()
	unfreezeTimer = nil
	setElementFrozen(localPlayer, false)
end

function closeMapEditor()
	if not Editor then
		return
	end
	removeEventHandler("onClientPreRender", root, EditorCamera.update)
	removeEventHandler("onClientRender", root, onFrame)
	removeEventHandler("onClientClick", root, onMouse)
	removeEventHandler("onClientKey", root, onAnyKey)
	removeEventHandler("onClientPlayerDamage", localPlayer, protectPlayer)
	for key in pairs(KEYS) do
		unbindKey(key, "down", onKey)
	end
	killTimer(Editor.backupTimer)

	EditorTools.stopPlacing()
	EditorTools.select({})
	EditorPanel.destroy()
	EditorMap.clear()
	EditorCamera.stop()
	dropBackup()
	if Editor.mapId then
		exports.map_load:releaseMap(Editor.mapId)
	end
	local wasFrozen = Editor.wasFrozen
	Editor = nil

	triggerServerEvent("mapEditor:close", resourceRoot)
	showCursor(false)
	guiSetInputMode("allow_binds")
	setElementData(localPlayer, "exclusiveGUI", false, false)
	if not wasFrozen then
		unfreezeTimer = setTimer(unfreeze, UNFREEZE_DELAY, 1)
	end
end

-- When something else ends the editor, the changes are kept for the next time.
closeByForce = function()
	if not Editor then
		return
	end
	EditorTools.release()
	if hasEditorChanged() then
		EditorMap.writeBackup()
		Editor.hasBackup = false -- so that closing doesn't delete it
		say("The map editor was closed. Your unsaved changes are kept: type /mapeditor and press Continue.")
	end
	closeMapEditor()
end

local function getDistanceToMap(entries)
	local x, y, z = getCameraMatrix()
	local nearest = math.huge
	for _, entry in ipairs(entries) do
		nearest = math.min(nearest, getDistanceBetweenPoints3D(x, y, z, entry.x, entry.y, entry.z))
	end
	return nearest
end

-- Why the map can't be edited right now, or nil.
local function getProblem(entries)
	if isPedDead(localPlayer) then
		return "You can't use the map editor while you're dead."
	elseif isPedInVehicle(localPlayer) then
		return "Get out of the vehicle first."
	end
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	for _, entry in ipairs(entries) do
		if entry.kind == "object" then
			if entry.interior ~= interior or (entry.dimension ~= dimension and entry.dimension ~= -1) then
				return "This map is in interior " .. entry.interior .. ", dimension " .. entry.dimension .. ". Go there first, then open it."
			end
			return nil
		end
	end
end

-- Without an ID it is a new map. Entries from the backup or from a ready-made map count as unsaved changes.
startEditor = function(mapId, name, isOn, entries, isBackup, isReadyMade)
	local problem = getProblem(entries)
	if problem then
		say(problem)
		if mapId then
			triggerServerEvent("mapEditor:close", resourceRoot)
		end
		return
	end
	closeList()

	Editor = {
		mapId = mapId, name = name, savedName = name, isOn = isOn,
		interior = getElementInterior(localPlayer), dimension = getElementDimension(localPlayer),
		selection = {}, selected = {},
		tool = "move", followsObject = false, linesUp = true, moveStep = 0.1, turnStep = 5,
		hasBackup = isBackup == true,
	}
	if unfreezeTimer then
		killTimer(unfreezeTimer)
		unfreezeTimer = nil
		Editor.wasFrozen = false
	else
		Editor.wasFrozen = isElementFrozen(localPlayer)
	end
	setElementFrozen(localPlayer, true)

	if mapId then
		exports.map_load:holdMap(mapId)
	end
	EditorMap.load(entries)
	if isBackup or isReadyMade then
		EditorMap.markChanged()
	end

	EditorCamera.start()
	if #entries > 0 and getDistanceToMap(entries) > GO_TO_DISTANCE then
		EditorCamera.goTo(entries[1].x, entries[1].y, entries[1].z, 40)
	end
	showCursor(true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)
	EditorPanel.create()

	Editor.backupTimer = setTimer(updateBackup, BACKUP_TIME, 0)
	addEventHandler("onClientPreRender", root, EditorCamera.update)
	addEventHandler("onClientRender", root, onFrame)
	addEventHandler("onClientClick", root, onMouse)
	addEventHandler("onClientKey", root, onAnyKey)
	addEventHandler("onClientPlayerDamage", localPlayer, protectPlayer)
	for key in pairs(KEYS) do
		bindKey(key, "down", onKey)
	end
end

addEvent("mapEditor:opened", true)
addEventHandler("mapEditor:opened", resourceRoot, function(mapId, name, isOn, content)
	local backup = backupToRestore
	backupToRestore = nil
	local isBackup = backup ~= nil and backup.mapId == mapId
	local entries = MapEditor.unpack(isBackup and backup.content or content)
	if not list or not entries then
		if not Editor then
			triggerServerEvent("mapEditor:close", resourceRoot)
			if list then
				say("This map has something in it that the editor doesn't understand.")
			end
		end
		return
	end
	startEditor(mapId, isBackup and backup.name or name, isOn, entries, isBackup)
	if Editor and isBackup then
		Editor.savedName = name
	end
end)

addEventHandler("onClientPlayerWasted", localPlayer, function()
	closeByForce()
end)

addEvent("account:changingchar", true)
addEventHandler("account:changingchar", root, function()
	closeList()
	closeByForce()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	closeList()
	closeByForce()
	if unfreezeTimer then
		unfreeze()
	end
end)
