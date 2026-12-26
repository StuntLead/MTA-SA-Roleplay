-- The window of the map editor: the list of objects, the values of what is selected, and the removed buildings.

EditorPanel = {}

local WIDTH, HEIGHT = 300, 562
local MAX_LISTED = 300 -- a longer list takes too long to fill
local CONFIRM_TIME = 3000 -- ms

local MOVE_STEPS = { 0, 0.05, 0.1, 0.25, 0.5, 1, 2, 5 } -- metres, 0 = no fixed steps
local TURN_STEPS = { 0, 1, 5, 10, 15, 30, 45, 90 } -- degrees

local ROWS = {
	{ field = "x", label = "X" },
	{ field = "y", label = "Y" },
	{ field = "z", label = "Z (height)" },
	{ field = "rz", label = "Turn (blue)", axis = 3 },
	{ field = "rx", label = "Tilt (red)", axis = 1 },
	{ field = "ry", label = "Tilt (green)", axis = 2 },
	{ field = "scale", label = "Size" },
	{ field = "visible", label = "Visible %" },
}

local screenWidth, screenHeight = guiGetScreenSize()

local gui
local typing -- the text box that is being used, and what was selected then
local finishTyping

local function setText(element, text)
	if guiGetText(element) ~= text then
		guiSetText(element, text)
	end
end

local function formatNumber(value)
	return (("%.3f"):format(value):gsub("%.?0+$", ""))
end

local function describe(model)
	return EditorObjects.getName(model) .. " (" .. model .. ")"
end

function EditorPanel.isOver(x, y)
	local windowX, windowY = guiGetPosition(gui.window, false)
	local width, height = guiGetSize(gui.window, false)
	return x >= windowX and x <= windowX + width and y >= windowY and y <= windowY + height
end

function EditorPanel.isTyping()
	return typing ~= nil
end

-- Otherwise the keys that move the camera would still type into the last used text box.
function EditorPanel.stopTyping()
	if typing then
		local edit = typing.edit
		finishTyping()
		guiBlur(edit)
	end
end

-- THE LIST OF OBJECTS

local function refreshObjects()
	local selected = guiComboBoxGetSelected(gui.category)
	local category = selected and selected > 0 and EditorObjects.categories[selected] or nil
	local found, count = EditorObjects.find(guiGetText(gui.search), category, MAX_LISTED)
	guiGridListClear(gui.objects)
	for _, object in ipairs(found) do
		local row = guiGridListAddRow(gui.objects)
		guiGridListSetItemText(gui.objects, row, 1, tostring(object.model), false, true)
		guiGridListSetItemText(gui.objects, row, 2, object.name, false, false)
	end
	local hint = "Click one, then click where it should stand."
	if count > #found then
		hint = "Showing " .. #found .. " of " .. count .. ". Type more to narrow it down."
	elseif count == 0 then
		hint = "Nothing found."
	end
	setText(gui.objectsHint, hint)
end

local function fillCategories()
	guiComboBoxClear(gui.category)
	guiComboBoxAddItem(gui.category, "All categories")
	for _, category in ipairs(EditorObjects.categories) do
		guiComboBoxAddItem(gui.category, category)
	end
	guiComboBoxSetSelected(gui.category, 0)
	refreshObjects()
end

local function placeSelectedObject()
	local row = guiGridListGetSelectedItem(gui.objects)
	local model = row and row >= 0 and tonumber(guiGridListGetItemText(gui.objects, row, 1))
	if not model then
		EditorTools.stopPlacing()
		return
	end
	local x, y, z = getCameraMatrix()
	local isPlacing = EditorTools.startPlacing({ {
		kind = "object", model = model, x = x, y = y, z = z, rx = 0, ry = 0, rz = 0, scale = 1, alpha = 255,
		solid = true, breakable = false, doublesided = false, interior = Editor.interior, dimension = Editor.dimension,
	} })
	if not isPlacing then
		outputChatBox("There is no object with ID " .. model .. ".", 255, 0, 0)
	end
	EditorPanel.refresh()
end

-- WHAT IS SELECTED

-- The value that all selected objects share, or nil.
local function getSharedValue(getValue)
	local shared
	for index, key in ipairs(Editor.selection) do
		local value = getValue(EditorTools.getShown(key))
		if index > 1 and value ~= shared then
			return nil
		end
		shared = value
	end
	return shared
end

local function getVisible(entry)
	return EditorMath.round(entry.alpha / 2.55, 1)
end

local function getRowValue(row, middle)
	if row.field == "scale" then
		return getSharedValue(function(entry) return entry.scale end)
	elseif row.field == "visible" then
		return getSharedValue(getVisible)
	elseif #Editor.selection == 1 then
		local value = EditorTools.getShown(Editor.selection[1])[row.field]
		return row.axis and EditorMath.getShortAngle(value) or value
	elseif not row.axis and middle then
		return middle[({ x = 1, y = 2, z = 3 })[row.field]]
	end
end

-- Only the numbers, because this runs all the time while something is dragged.
function EditorPanel.refreshValues()
	local isObject = EditorTools.getSelectionKind() == "object"
	local middle = isObject and #Editor.selection > 1 and EditorTools.getSelectionMiddle()
	for index, row in ipairs(ROWS) do
		local edit = gui.edits[index]
		if not (typing and typing.edit == edit) then
			local value = isObject and getRowValue(row, middle)
			setText(edit, value and formatNumber(value) or "")
		end
	end
end

local function getResourceOfObject(element)
	local parent = getElementParent(element)
	while parent and getElementType(parent) ~= "root" do
		if getElementType(parent) == "resource" then
			return getElementID(parent)
		end
		parent = getElementParent(parent)
	end
end

local function getSelectionText(kind)
	local target = Editor.target
	if Editor.carry then
		return "Click where it should stand.\nWheel: turn  |  Shift: place more  |  Right click: stop"
	elseif target and target.element then
		local mapId = isElement(target.element) and exports.map_load:getMapOfObject(target.element)
		if mapId then
			return describe(target.entry.model) .. "\nPart of map #" .. mapId .. ". Open that map to change it."
		end
		local resourceName = isElement(target.element) and getResourceOfObject(target.element)
		return describe(target.entry.model) .. "\nPart of the script " .. (resourceName or "?") .. ", not of a map."
	elseif target then
		return describe(target.entry.model) .. "\nA building or object of the game itself."
	elseif kind == "removal" then
		return describe(EditorMap.get(Editor.selection[1]).model) .. "\nRemoved from the game."
	elseif #Editor.selection == 1 then
		return describe(EditorMap.get(Editor.selection[1]).model)
	elseif kind then
		return #Editor.selection .. " objects"
	end
	return "Nothing is selected. Click an object or a building, or drag a box around several objects."
end

local function refreshSelection()
	local kind = EditorTools.getSelectionKind()
	local target = Editor.target
	local isObject = kind == "object"
	setText(gui.info, getSelectionText(kind))
	for index, row in ipairs(ROWS) do
		guiSetEnabled(gui.edits[index], isObject and (not row.axis or #Editor.selection == 1))
		guiSetEnabled(gui.minus[index], isObject)
		guiSetEnabled(gui.plus[index], isObject)
	end
	guiSetEnabled(gui.walkThrough, isObject)
	guiCheckBoxSetSelected(gui.walkThrough, isObject and getSharedValue(function(entry) return entry.solid end) == false)
	guiSetEnabled(gui.copy, isObject or target ~= nil)
	setText(gui.delete, target and "Remove it" or kind == "removal" and "Bring it back" or "Delete")
	guiSetEnabled(gui.delete, kind ~= nil or (target ~= nil and not target.element))
	EditorPanel.refreshValues()
end

local function getAmount(row)
	local isBig = EditorCamera.isShiftHeld()
	if row.field == "scale" then
		return isBig and 1 or 0.1
	elseif row.field == "visible" then
		return isBig and 50 or 10
	elseif row.axis then
		return (Editor.turnStep > 0 and Editor.turnStep or 1) * (isBig and 5 or 1)
	end
	return (Editor.moveStep > 0 and Editor.moveStep or 0.05) * (isBig and 10 or 1)
end

local function clamp(value, low, high)
	return math.max(low, math.min(high, value))
end

-- The new entry with a value of a row, either set or added to.
local function withValue(entry, field, value, isAdded)
	if field == "scale" then
		return EditorMath.change(entry, { scale = clamp(isAdded and entry.scale + value or value, MapEditor.MIN_SCALE, MapEditor.MAX_SCALE) })
	elseif field == "visible" then
		return EditorMath.change(entry, { alpha = EditorMath.round(clamp(isAdded and getVisible(entry) + value or value, 0, 100) * 2.55, 1) })
	elseif field == "x" or field == "y" or field == "z" then
		return EditorMath.change(entry, { [field] = clamp(isAdded and entry[field] + value or value, -MapEditor.MAX_POSITION, MapEditor.MAX_POSITION) })
	end
	return EditorMath.change(entry, { [field] = EditorMath.getShortAngle(isAdded and entry[field] + value or value) })
end

local function step(row, direction)
	local amount = getAmount(row) * direction
	if row.axis and #Editor.selection > 1 then
		EditorTools.turnSelection(row.axis, amount)
		return
	end
	EditorTools.changeSelection(function(entry)
		return withValue(entry, row.field, amount, true)
	end)
end

-- Uses the number in a text box. With several objects, a position is the middle of all of them.
local function useText(index, text)
	local row = ROWS[index]
	local value = tonumber((text:gsub(",", ".")))
	if not value or value ~= value or math.abs(value) == math.huge then
		EditorPanel.refreshValues()
		return
	end
	local middle = not row.axis and #Editor.selection > 1 and EditorTools.getSelectionMiddle()
	local axis = ({ x = 1, y = 2, z = 3 })[row.field]
	if middle and axis then
		EditorTools.changeSelection(function(entry)
			return withValue(entry, row.field, value - middle[axis], true)
		end)
	elseif not row.axis or #Editor.selection == 1 then
		EditorTools.changeSelection(function(entry)
			return withValue(entry, row.field, value)
		end)
	end
end

-- THE REMOVED BUILDINGS

local function refreshRemovals()
	local removals = {}
	for key, entry in pairs(EditorMap.getAll()) do
		if entry.kind == "removal" then
			table.insert(removals, key)
		end
	end
	table.sort(removals)
	guiGridListClear(gui.removals)
	for _, key in ipairs(removals) do
		local entry = EditorMap.get(key)
		local row = guiGridListAddRow(gui.removals)
		guiGridListSetItemText(gui.removals, row, 1, describe(entry.model), false, false)
		guiGridListSetItemText(gui.removals, row, 2, getZoneName(entry.x, entry.y, entry.z), false, false)
		guiGridListSetItemData(gui.removals, row, 1, key)
		if Editor.selected[key] then
			guiGridListSetSelectedItem(gui.removals, row, 1)
		end
	end
	return #removals
end

local function getSelectedRemoval()
	local row = guiGridListGetSelectedItem(gui.removals)
	return row and row >= 0 and guiGridListGetItemData(gui.removals, row, 1) or nil
end

local function goToEntry(entry)
	EditorCamera.goTo(entry.x, entry.y, entry.z, 40)
end

-- THE REST OF THE WINDOW

function EditorPanel.refresh()
	if not gui then
		return
	end
	refreshSelection()
	local removals = refreshRemovals()
	local isRemovalSelected = EditorTools.getSelectionKind() == "removal"
	guiSetEnabled(gui.bringBack, isRemovalSelected)
	guiSetEnabled(gui.goThere, isRemovalSelected)

	guiSetProperty(gui.move, "NormalTextColour", Editor.tool == "move" and "FF7CFC7C" or "FFFFFFFF")
	guiSetProperty(gui.turn, "NormalTextColour", Editor.tool == "turn" and "FF7CFC7C" or "FFFFFFFF")
	setText(gui.directions, Editor.followsObject and "Arrows follow: the object" or "Arrows follow: the map")
	guiSetEnabled(gui.undo, EditorMap.canUndo())
	guiSetEnabled(gui.redo, EditorMap.canRedo())

	local isSaving, hasChanged = Editor.saving ~= nil, hasEditorChanged()
	setText(gui.save, isSaving and "Saving..." or "Save")
	guiSetEnabled(gui.save, not isSaving and (hasChanged or not Editor.mapId))
	setText(gui.power, Editor.isOn and "Turn off" or "Turn on")
	guiSetEnabled(gui.power, not isSaving)
	local isAsking = gui.askedAt and getTickCount() - gui.askedAt < CONFIRM_TIME
	setText(gui.close, isAsking and "Don't save?" or "Close")

	local objects = EditorMap.getCount() - removals
	setText(gui.status, objects .. " object" .. (objects == 1 and "" or "s") .. ", " .. removals .. " removed.  Map is "
		.. (Editor.isOn and "on" or "off") .. (hasChanged and ", not saved." or "."))
	guiLabelSetColor(gui.status, 255, hasChanged and 200 or 255, hasChanged and 90 or 255)
	setText(gui.window, "Map editor" .. (Editor.mapId and " - map #" .. Editor.mapId or " - new map"))
end

-- After something was selected. Usually that shows its values, but not after placing something from the list.
function EditorPanel.showSelection(keepsTab)
	if not gui then
		return
	end
	if not keepsTab and (EditorTools.getSelectionKind() or Editor.target) then
		guiSetSelectedTab(gui.tabs, gui.selectedTab)
	end
	EditorPanel.refresh()
end

local function onClick(button)
	if button ~= "left" then
		return
	end
	local index = gui.stepOf[source]
	if index then
		step(ROWS[index], source == gui.plus[index] and 1 or -1)
	elseif source == gui.objects then
		placeSelectedObject()
	elseif source == gui.walkThrough then
		local isSolid = not guiCheckBoxGetSelected(gui.walkThrough)
		EditorTools.changeSelection(function(entry)
			return EditorMath.change(entry, { solid = isSolid })
		end)
	elseif source == gui.copy then
		if EditorTools.copy() then
			EditorTools.paste()
		end
	elseif source == gui.delete then
		EditorTools.deleteSelection()
	elseif source == gui.removals then
		local key = getSelectedRemoval()
		if key then
			EditorTools.stopPlacing()
			EditorTools.select({ key })
			guiSetSelectedTab(gui.tabs, gui.removedTab)
		end
	elseif source == gui.bringBack then
		local key = getSelectedRemoval()
		if key then
			EditorTools.select({ key })
			EditorTools.deleteSelection()
			guiSetSelectedTab(gui.tabs, gui.removedTab)
		end
	elseif source == gui.goThere then
		local entry = EditorMap.get(getSelectedRemoval())
		if entry then
			goToEntry(entry)
		end
	elseif source == gui.move or source == gui.turn then
		EditorPanel.setTool(source == gui.move and "move" or "turn")
	elseif source == gui.directions then
		Editor.followsObject = not Editor.followsObject
		EditorPanel.refresh()
	elseif source == gui.linesUp then
		Editor.linesUp = guiCheckBoxGetSelected(gui.linesUp)
	elseif source == gui.undo then
		EditorTools.undo()
		EditorPanel.refresh()
	elseif source == gui.redo then
		EditorTools.redo()
		EditorPanel.refresh()
	elseif source == gui.save then
		saveEditor()
	elseif source == gui.power then
		saveEditor(not Editor.isOn)
	elseif source == gui.close then
		if hasEditorChanged() and not (gui.askedAt and getTickCount() - gui.askedAt < CONFIRM_TIME) then
			gui.askedAt = getTickCount()
			EditorPanel.refresh()
			setTimer(EditorPanel.refresh, CONFIRM_TIME + 50, 1)
		else
			closeMapEditor()
		end
	end
end

function EditorPanel.setTool(tool)
	Editor.tool = tool
	EditorPanel.refresh()
end

local function onDoubleClick()
	if source == gui.removals then
		local entry = EditorMap.get(getSelectedRemoval())
		if entry then
			goToEntry(entry)
		end
	end
end

local function onTextChanged()
	if source == gui.search then
		refreshObjects()
	elseif source == gui.name then
		Editor.name = guiGetText(gui.name)
		EditorPanel.refresh()
	end
end

-- A number counts after pressing Enter or after clicking somewhere else.
local function useTypedText()
	local index = gui.editOf[typing.edit]
	local text = guiGetText(typing.edit)
	if index and text ~= typing.text and typing.selection == Editor.selection then
		typing.text = text
		useText(index, text)
	end
end

finishTyping = function()
	useTypedText()
	typing = nil
	EditorPanel.refreshValues()
end

local function onFocus()
	if typing and typing.edit ~= source then
		finishTyping()
	end
	if getElementType(source) == "gui-edit" and not typing then
		typing = { edit = source, text = guiGetText(source), selection = Editor.selection }
	end
end

local function onAccepted()
	if typing and source == typing.edit then
		useTypedText()
	end
end

local function onBlur()
	if typing and source == typing.edit then
		finishTyping()
	end
end

local function onComboChosen()
	local selected = guiComboBoxGetSelected(source)
	if source == gui.category then
		refreshObjects()
	elseif source == gui.moveStep then
		Editor.moveStep = MOVE_STEPS[selected + 1] or 0
	elseif source == gui.turnStep then
		Editor.turnStep = TURN_STEPS[selected + 1] or 0
	end
end

local function createObjectsTab()
	local tab = guiCreateTab("Objects", gui.tabs)
	gui.search = guiCreateEdit(8, 8, 264, 24, "", false, tab)
	gui.objects = guiCreateGridList(8, 64, 264, 172, false, tab)
	guiGridListSetSortingEnabled(gui.objects, false)
	guiGridListAddColumn(gui.objects, "ID", 0.22)
	guiGridListAddColumn(gui.objects, "Name", 0.66)
	gui.objectsHint = guiCreateLabel(8, 240, 264, 20, "Loading the list...", false, tab)
	-- Last, so that its open list is drawn over the rest.
	gui.category = guiCreateComboBox(8, 36, 264, 220, "All categories", false, tab)
end

local function createSelectedTab()
	gui.selectedTab = guiCreateTab("Selected", gui.tabs)
	local tab = gui.selectedTab
	gui.info = guiCreateLabel(8, 5, 264, 34, "", false, tab)
	guiLabelSetHorizontalAlign(gui.info, "left", true)
	for index, row in ipairs(ROWS) do
		local y = 40 + (index - 1) * 22
		guiCreateLabel(8, y + 3, 84, 18, row.label, false, tab)
		gui.minus[index] = guiCreateButton(94, y, 28, 21, "-", false, tab)
		gui.edits[index] = guiCreateEdit(125, y, 116, 21, "", false, tab)
		gui.plus[index] = guiCreateButton(244, y, 28, 21, "+", false, tab)
		gui.stepOf[gui.minus[index]], gui.stepOf[gui.plus[index]] = index, index
		gui.editOf[gui.edits[index]] = index
	end
	gui.walkThrough = guiCreateCheckBox(8, 217, 264, 18, "Players can walk through it", false, false, tab)
	gui.copy = guiCreateButton(8, 237, 130, 24, "Copy", false, tab)
	gui.delete = guiCreateButton(142, 237, 130, 24, "Delete", false, tab)
end

local function createRemovedTab()
	gui.removedTab = guiCreateTab("Removed", gui.tabs)
	gui.removals = guiCreateGridList(8, 8, 264, 224, false, gui.removedTab)
	guiGridListSetSortingEnabled(gui.removals, false)
	guiGridListAddColumn(gui.removals, "Building", 0.55)
	guiGridListAddColumn(gui.removals, "Place", 0.35)
	gui.bringBack = guiCreateButton(8, 237, 130, 24, "Bring back", false, gui.removedTab)
	gui.goThere = guiCreateButton(142, 237, 130, 24, "Go there", false, gui.removedTab)
end

function EditorPanel.create()
	gui = { edits = {}, minus = {}, plus = {}, stepOf = {}, editOf = {} }
	local window = guiCreateWindow(screenWidth - WIDTH - 20, math.max(0, (screenHeight - HEIGHT) / 2), WIDTH, HEIGHT, "", false)
	guiWindowSetSizable(window, false)
	gui.window = window

	guiCreateLabel(10, 29, 40, 20, "Name", false, window)
	gui.name = guiCreateEdit(52, 25, 238, 24, Editor.name, false, window)
	guiEditSetMaxLength(gui.name, MapEditor.MAX_NAME_LENGTH)
	gui.tabs = guiCreateTabPanel(10, 54, 280, 302, false, window)
	createObjectsTab()
	createSelectedTab()
	createRemovedTab()

	gui.move = guiCreateButton(10, 360, 138, 24, "Move (1)", false, window)
	gui.turn = guiCreateButton(152, 360, 138, 24, "Turn (2)", false, window)
	gui.directions = guiCreateButton(10, 387, 280, 24, "", false, window)
	gui.linesUp = guiCreateCheckBox(10, 443, 280, 20, "Line up the edges with objects next to it", Editor.linesUp, false, window)
	gui.undo = guiCreateButton(10, 468, 138, 24, "Undo", false, window)
	gui.redo = guiCreateButton(152, 468, 138, 24, "Redo", false, window)
	gui.save = guiCreateButton(10, 498, 90, 28, "Save", false, window)
	gui.power = guiCreateButton(105, 498, 90, 28, "Turn on", false, window)
	gui.close = guiCreateButton(200, 498, 90, 28, "Close", false, window)
	gui.status = guiCreateLabel(10, 532, 280, 20, "", false, window)

	-- Last, so that their open lists are drawn over the rest.
	guiCreateLabel(10, 419, 40, 20, "Steps", false, window)
	gui.moveStep = guiCreateComboBox(52, 415, 117, 140, "", false, window)
	gui.turnStep = guiCreateComboBox(173, 415, 117, 140, "", false, window)
	for index, value in ipairs(MOVE_STEPS) do
		guiComboBoxAddItem(gui.moveStep, value == 0 and "Move freely" or formatNumber(value) .. " m")
		if value == Editor.moveStep then
			guiComboBoxSetSelected(gui.moveStep, index - 1)
		end
	end
	for index, value in ipairs(TURN_STEPS) do
		guiComboBoxAddItem(gui.turnStep, value == 0 and "Turn freely" or value .. " degrees")
		if value == Editor.turnStep then
			guiComboBoxSetSelected(gui.turnStep, index - 1)
		end
	end

	addEventHandler("onClientGUIClick", window, onClick)
	addEventHandler("onClientGUIDoubleClick", window, onDoubleClick)
	addEventHandler("onClientGUIChanged", window, onTextChanged)
	addEventHandler("onClientGUIFocus", window, onFocus)
	addEventHandler("onClientGUIBlur", window, onBlur)
	addEventHandler("onClientGUIAccepted", window, onAccepted)
	addEventHandler("onClientGUIComboBoxAccepted", window, onComboChosen)

	EditorObjects.load(function()
		if gui and gui.window == window then
			fillCategories()
			EditorPanel.refresh()
		end
	end)
	EditorPanel.refresh()
end

function EditorPanel.destroy()
	destroyElement(gui.window)
	gui, typing = nil, nil
end
