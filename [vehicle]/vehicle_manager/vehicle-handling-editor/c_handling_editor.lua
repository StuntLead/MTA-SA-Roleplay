--[[
	The window of the handling editor: tuning to wanted results, buttons for how the car feels, comparing versions, and all
	values one by one.

	A change counts for the driver at once, and for the server a moment later. It is only stored in the database with
	"Save to database". Values that were not changed are never sent, so they stay exactly as they are.
]]

local WINDOW_WIDTH, WINDOW_HEIGHT = 430, 516
local SYNC_DELAY = 300 -- ms, so that moving a slider doesn't send every step
local MAX_UNDO = 100
local MAX_VERSIONS = 9
local DATABASE_VERSION = "In the database"
local PREVIOUS_VERSION_KEY, NEXT_VERSION_KEY = "[", "]"

local COLOR_SAME = { 120, 230, 120 }
local COLOR_NORMAL = { 255, 255, 255 }

local editor

---- Texts

local function formatValue(ref, value)
	return ref == "driveType" and value or tostring(value)
end

-- For example "Traction Loss 0.85 to 0.87, Steering Lock 30 to 33".
local function describeChanges(from, to)
	local parts = {}
	local function add(ref)
		if to[ref] ~= nil and from[ref] ~= to[ref] then
			table.insert(parts, ("%s %s to %s"):format(Handling.getName(ref), formatValue(ref, from[ref]), formatValue(ref, to[ref])))
		end
	end
	for _, value in ipairs(handlingValues) do
		add(value.ref)
	end
	add("driveType")
	return table.concat(parts, ", ")
end

local function setMessage(text)
	guiSetText(editor.gui.message, text)
end

local function flash(text)
	editor.flash = { text = text, untilTick = getTickCount() + 2500 }
end

local function drawFlash()
	if editor.flash and getTickCount() < editor.flash.untilTick then
		local screenWidth, screenHeight = guiGetScreenSize()
		dxDrawText(editor.flash.text, 1, screenHeight * 0.8 + 1, screenWidth + 1, screenHeight, tocolor(0, 0, 0), 1.6, "default-bold", "center")
		dxDrawText(editor.flash.text, 0, screenHeight * 0.8, screenWidth, screenHeight, tocolor(255, 194, 14), 1.6, "default-bold", "center")
	end
end

---- Showing the current state

local function isSameHandling(first, second)
	return next(Handling.getChanges(first, second)) == nil
end

local function refreshValues()
	local list = editor.gui.values
	for row, ref in pairs(editor.rows) do
		guiGridListSetItemText(list, row, 2, formatValue(ref, editor.values[ref]), false, false)
	end
end

local function refreshSelectedValue()
	local gui = editor.gui
	local row = guiGridListGetSelectedItem(gui.values)
	local ref = editor.rows[row]
	editor.selected = ref
	local canChange = ref ~= nil and editor.canEdit
	for _, element in ipairs({ gui.valueEdit, gui.valueSet, gui.valueLess, gui.valueMore }) do
		guiSetEnabled(element, canChange)
	end
	guiSetEnabled(gui.valueSlider, canChange and ref ~= "driveType")
	if not ref then
		guiSetText(gui.valueName, "Choose a value from the list.")
		return
	end

	guiSetText(gui.valueEdit, formatValue(ref, editor.values[ref]))
	if ref == "driveType" then
		guiSetText(gui.valueName, "Drive Type: rwd (rear), fwd (front) or awd (all wheels)")
	else
		local definition = Handling.getDefinition(ref)
		guiSetText(gui.valueName, ("%s: %s to %s"):format(definition[1], definition[2], definition[3]))
		editor.isRefreshing = true
		guiScrollBarSetScrollPosition(gui.valueSlider, (editor.values[ref] - definition[2]) / (definition[3] - definition[2]) * 100)
		editor.isRefreshing = false
	end
end

local function getSelectedVersion()
	local row = guiGridListGetSelectedItem(editor.gui.versions)
	return editor.versions[row + 1], row + 1
end

local function refreshDifferences()
	local version = getSelectedVersion()
	local text = "Choose a version to see how it differs from the car now."
	if version then
		text = describeChanges(editor.values, version.values)
		if text == "" then
			text = isSameHandling(editor.values, version.values) and "The car has this version now." or "Only values that are not in the list differ."
		else
			text = "Using it changes: " .. text
		end
	end
	guiSetText(editor.gui.differences, text)
	guiSetEnabled(editor.gui.useVersion, version ~= nil and editor.canEdit)
	guiSetEnabled(editor.gui.replaceVersion, version ~= nil and version.name ~= DATABASE_VERSION)
	guiSetEnabled(editor.gui.deleteVersion, version ~= nil and version.name ~= DATABASE_VERSION)
end

local function refreshVersions()
	local list = editor.gui.versions
	local selected = guiGridListGetSelectedItem(list)
	guiGridListClear(list)
	for _, version in ipairs(editor.versions) do
		local row = guiGridListAddRow(list)
		local color = isSameHandling(editor.values, version.values) and COLOR_SAME or COLOR_NORMAL
		guiGridListSetItemText(list, row, 1, version.name, false, false)
		guiGridListSetItemColor(list, row, 1, unpack(color))
		for column, result in ipairs(HandlingTuner.RESULTS) do
			guiGridListSetItemText(list, row, column + 1, HandlingTuner.format(result.key, HandlingTuner.getMeasured(result.key, version.values)), false, false)
			guiGridListSetItemColor(list, row, column + 1, unpack(color))
		end
	end
	if selected >= 0 and selected < #editor.versions then
		guiGridListSetSelectedItem(list, selected, 1)
	end
	refreshDifferences()
end

local function refresh()
	local gui = editor.gui
	refreshValues()
	refreshVersions()
	for _, result in ipairs(HandlingTuner.RESULTS) do
		guiSetText(gui.now[result.key], HandlingTuner.format(result.key, HandlingTuner.getMeasured(result.key, editor.values)))
	end
	guiSetEnabled(gui.undo, #editor.undo > 0)
	guiSetEnabled(gui.redo, #editor.redo > 0)
end

---- Changing

local function sync()
	if editor and editor.pending and isElement(editor.vehicle) then
		triggerServerEvent("handlingSystem:setHandling", localPlayer, editor.vehicle, editor.pending)
	end
	if editor then
		editor.pending = nil
	end
end

local function apply(changes)
	if not editor.pending then
		editor.pending = {}
		setTimer(sync, SYNC_DELAY, 1)
	end
	for ref, value in pairs(changes) do
		editor.values[ref] = value
		editor.pending[ref] = value
	end
	Handling.write(editor.vehicle, changes)
end

local function copyValues()
	return Handling.getChanges({}, editor.values)
end

-- Several changes with the same slideKey shortly after each other are one step for undo.
local function change(changes, slideKey)
	changes = Handling.getChanges(editor.values, changes)
	if next(changes) == nil then
		return false
	end
	local isSameSlide = slideKey and editor.slideKey == slideKey and getTickCount() - editor.slideTick < 1000
	if not isSameSlide then
		table.insert(editor.undo, copyValues())
		if #editor.undo > MAX_UNDO then
			table.remove(editor.undo, 1)
		end
	end
	editor.slideKey, editor.slideTick = slideKey, getTickCount()
	editor.redo = {}
	apply(changes)
	refresh()
	return true
end

local function goBack(from, to, word)
	local values = table.remove(from)
	if values then
		table.insert(to, copyValues())
		local text = describeChanges(editor.values, values)
		editor.slideKey = nil
		apply(Handling.getChanges(editor.values, values))
		refresh()
		refreshSelectedValue()
		setMessage(word .. ": " .. text)
	end
end

---- Values one by one

local function setSelectedValue(value, slideKey)
	local ref = editor.selected
	if not ref then
		return
	end
	if ref == "driveType" then
		value = tostring(value):lower()
	else
		value = tonumber((tostring(value):gsub(",", ".")))
	end
	if not value or not Handling.isAllowed(ref, value) then
		playError()
		local definition = Handling.getDefinition(ref)
		setMessage(ref == "driveType" and "The drive type is rwd, fwd or awd." or ("%s must be between %s and %s."):format(definition[1], definition[2], definition[3]))
		return
	end

	local before = formatValue(ref, editor.values[ref])
	if change({ [ref] = value }, slideKey) then
		setMessage(("%s: %s to %s"):format(Handling.getName(ref), before, formatValue(ref, value)))
	end
	if slideKey ~= "slider" then
		refreshSelectedValue()
	else
		guiSetText(editor.gui.valueEdit, formatValue(ref, value))
	end
end

local function stepSelectedValue(direction)
	local ref = editor.selected
	if not ref then
		return
	elseif ref == "driveType" then
		for index, driveType in ipairs(driveTypes) do
			if driveType == editor.values.driveType then
				return setSelectedValue(driveTypes[(index - 1 + direction) % #driveTypes + 1])
			end
		end
	else
		local step = Handling.getDefinition(ref).step
		if getKeyState("lshift") or getKeyState("rshift") then
			step = step * 10
		end
		setSelectedValue(Handling.clean(Handling.clamp(ref, editor.values[ref] + direction * step)), "step " .. ref)
	end
end

local function onSliderMoved()
	if source == editor.gui.valueSlider and not editor.isRefreshing and editor.selected and editor.selected ~= "driveType" then
		local definition = Handling.getDefinition(editor.selected)
		local value = definition[2] + (definition[3] - definition[2]) * guiScrollBarGetScrollPosition(source) / 100
		value = Handling.clamp(editor.selected, math.floor(value / definition.step + 0.5) * definition.step)
		setSelectedValue(Handling.clean(value), "slider")
	end
end

---- Versions

local function keepVersion()
	if #editor.versions >= MAX_VERSIONS then
		playError()
		setMessage("You can keep up to " .. MAX_VERSIONS - 1 .. " versions. Delete or replace one first.")
		return
	end
	editor.keptVersions = editor.keptVersions + 1
	local name = "Version " .. editor.keptVersions
	table.insert(editor.versions, { name = name, values = copyValues() })
	refresh()
	guiGridListSetSelectedItem(editor.gui.versions, #editor.versions - 1, 1)
	refreshDifferences()
	setMessage("Kept as " .. name .. ". Switch between versions while driving with [ and ].")
end

local function useVersion(version)
	if change(version.values) then
		refreshSelectedValue()
	end
	setMessage("The car now has: " .. version.name)
	flash(version.name)
end

local function onVersionKey(key)
	if HandlingTests.isRunning() or not editor.canEdit or #editor.versions < 2 then
		return
	end
	local current = editor.versionIndex
	for index, version in ipairs(editor.versions) do
		if isSameHandling(editor.values, version.values) then
			current = index
			break
		end
	end
	editor.versionIndex = ((current or 1) - 1 + (key == NEXT_VERSION_KEY and 1 or -1)) % #editor.versions + 1
	useVersion(editor.versions[editor.versionIndex])
end

---- Tuning

local function refreshTuning()
	local problem = not editor.canEdit and "Only Vehicle Consultants and Admins can change handling." or HandlingTests.getProblem(editor.vehicle)
	guiSetEnabled(editor.gui.measure, not problem)
	guiSetEnabled(editor.gui.find, not problem)
	guiSetText(editor.gui.tuneHelp, problem or "Type what you want and press Find handling. The car then drives itself on the runway, changes several values "
		.. "at once and measures again, until it fits. An empty box means that it may change.\n\nMeasure first, to see what the car does now."
		.. (getRainLevel() > 0 and "\n\nIt is raining, so the car has less grip than on a dry road." or ""))
end

-- The M key shows and hides the mouse of the social resource, so this has to use the same one.
local function showMouse(isShown)
	exports.social:showCursor(isShown)
end

local function setWindowVisible(isVisible)
	guiSetVisible(editor.gui.window, isVisible)
	showMouse(isVisible)
end

local function onTestDone(reason)
	setWindowVisible(true)
	if reason then
		Handling.write(editor.vehicle, editor.values)
		playError()
		setMessage(reason .. " The handling is as it was before.")
	else
		playSuccess()
	end
	refreshTuning()
	refresh()
	return reason == nil
end

local function startMeasuring()
	sync()
	setWindowVisible(false)
	HandlingTuner.measure(editor.vehicle, copyValues(), function(reason)
		if onTestDone(reason) then
			setMessage("Measured. The results are next to your targets.")
		end
	end)
end

-- What the player typed under "Wanted", or nil and what is wrong with it.
local function readTargets()
	local targets = {}
	for _, result in ipairs(HandlingTuner.RESULTS) do
		local text = guiGetText(editor.gui.targets[result.key]):gsub(",", "."):gsub("%s", "")
		if text ~= "" then
			local target = tonumber(text)
			if not target or target < result.min or target > result.max then
				return nil, ("%s must be a number from %s to %s %s."):format(result.name, result.min, result.max, result.unit)
			end
			targets[result.key] = target
		end
	end
	if next(targets) == nil then
		return nil, "Type at least one result that you want."
	end
	local topSpeed = targets.top or HandlingTuner.getExpectedTopSpeed(editor.values)
	if (targets.time or targets.brake) and topSpeed < 110 then
		return nil, "The other tests need a car that reaches 100 km/h, so ask for a top speed of 110 or more."
	end
	return targets
end

local function startTuning()
	local targets, problem = readTargets()
	if not targets then
		playError()
		setMessage(problem)
		return
	end

	sync()
	setWindowVisible(false)
	HandlingTuner.find(editor.vehicle, copyValues(), targets, function(reason, best)
		if onTestDone(reason) then
			local text = describeChanges(editor.values, best.values)
			change(best.values)
			refreshSelectedValue()
			setMessage((best.isClose and "Found it. " or "This is as close as it gets. " .. best.explanation .. " ") .. (text == "" and "Nothing had to change." or text))
		end
	end)
end

---- Buttons

local function save()
	sync()
	local version = editor.versions[1]
	triggerServerEvent("handlingSystem:setHandling", localPlayer, editor.vehicle, Handling.getChanges(version.values, editor.values), editor.mode)
	version.values = copyValues()
	refresh()
	playSuccess()
	setMessage("Saved to the database.")
	if editor.mode == 0 then
		showConfirmReloadAllInstances(getElementData(editor.vehicle, "vehicle_shop_id"), exports.global:getVehicleName(editor.vehicle))
	end
end

-- For all vehicles of a kind this only changes the car, until it is saved. For a unique vehicle it deletes the saved
-- handling, so that needs a second click.
local function reset()
	if editor.mode == 1 and not editor.isResetAsked then
		editor.isResetAsked = true
		guiSetText(editor.gui.reset, "Click again")
		setMessage("This deletes the saved handling of this vehicle, so that it gets the normal one again. Click again to do that.")
		return
	end

	local vehicle, mode = editor.vehicle, editor.mode
	if mode == 1 then
		closeHandlingEditor()
	else
		sync()
	end
	triggerServerEvent("handlingSystem:resetHandling", localPlayer, vehicle, mode)
	playSuccess()
end

local function onClick(button)
	if button ~= "left" or not editor then
		return
	end
	local gui = editor.gui
	if editor.isResetAsked and source ~= gui.reset then
		editor.isResetAsked = false
		guiSetText(gui.reset, "Reset")
	end

	if source == gui.values then
		refreshSelectedValue()
	elseif source == gui.versions then
		refreshDifferences()
	elseif source == gui.undo then
		goBack(editor.undo, editor.redo, "Undone")
	elseif source == gui.redo then
		goBack(editor.redo, editor.undo, "Done again")
	elseif source == gui.measure then
		startMeasuring()
	elseif source == gui.find then
		startTuning()
	elseif source == gui.valueSet then
		setSelectedValue(guiGetText(gui.valueEdit))
	elseif source == gui.valueLess then
		stepSelectedValue(-1)
	elseif source == gui.valueMore then
		stepSelectedValue(1)
	elseif source == gui.keepVersion then
		keepVersion()
	elseif source == gui.useVersion then
		useVersion((getSelectedVersion()))
	elseif source == gui.replaceVersion then
		local version = getSelectedVersion()
		version.values = copyValues()
		refresh()
		setMessage(version.name .. " is now what the car has.")
	elseif source == gui.deleteVersion then
		local version, index = getSelectedVersion()
		table.remove(editor.versions, index)
		refresh()
		setMessage(version.name .. " is deleted.")
	elseif source == gui.save then
		save()
	elseif source == gui.reset then
		reset()
	elseif source == gui.close then
		closeHandlingEditor()
	elseif gui.feel[source] then
		local feel = gui.feel[source]
		local before = copyValues()
		if change(HandlingFeel.getChanges(feel, editor.values)) then
			refreshSelectedValue()
			setMessage(feel[1] .. ": " .. describeChanges(before, editor.values))
		else
			playError()
			setMessage(feel[1] .. ": this can't go any further.")
		end
	end
end

-- After Enter or a click next to the window, the keys work for driving again instead of typing in the box.
local function stopTyping()
	guiBlur(editor.gui.valueEdit)
	for _, edit in pairs(editor.gui.targets) do
		guiBlur(edit)
	end
end

local function onAccepted()
	if source == editor.gui.valueEdit then
		setSelectedValue(guiGetText(source))
	end
	stopTyping()
end

local function onWorldClick(_, state, clickX, clickY)
	local x, y = guiGetPosition(editor.gui.window, false)
	if state == "down" and (clickX < x or clickX > x + WINDOW_WIDTH or clickY < y or clickY > y + WINDOW_HEIGHT) then
		stopTyping()
	end
end

---- Window

local function createTuneTab(tab)
	local gui = editor.gui
	guiCreateLabel(140, 12, 110, 18, "Now", false, tab)
	guiCreateLabel(250, 12, 140, 18, "Wanted", false, tab)
	gui.now, gui.targets = {}, {}
	for index, result in ipairs(HandlingTuner.RESULTS) do
		local y = 8 + index * 30
		guiCreateLabel(12, y + 3, 125, 18, result.name, false, tab)
		gui.now[result.key] = guiCreateLabel(140, y + 3, 105, 18, "-", false, tab)
		gui.targets[result.key] = guiCreateEdit(250, y, 80, 24, "", false, tab)
		guiCreateLabel(338, y + 3, 50, 18, result.unit, false, tab)
	end
	gui.measure = guiCreateButton(12, 166, 180, 30, "Measure this car", false, tab)
	gui.find = guiCreateButton(204, 166, 180, 30, "Find handling", false, tab)
	gui.tuneHelp = guiCreateLabel(12, 206, 384, 130, "", false, tab)
	guiLabelSetHorizontalAlign(gui.tuneHelp, "left", true)
end

local function createFeelTab(tab)
	local gui = editor.gui
	guiCreateLabel(12, 10, 384, 18, "Drive, then click what is wrong. Click again for more, or press Undo.", false, tab)
	gui.feel = {}
	for index, feel in ipairs(HandlingFeel.BUTTONS) do
		local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
		local button = guiCreateButton(12 + column * 194, 34 + row * 36, 186, 30, feel[1], false, tab)
		guiSetEnabled(button, editor.canEdit)
		gui.feel[button] = feel
	end
end

local function createCompareTab(tab)
	local gui = editor.gui
	gui.versions = guiCreateGridList(8, 8, 392, 170, false, tab)
	guiGridListSetSortingEnabled(gui.versions, false)
	guiGridListAddColumn(gui.versions, "Version", 0.29)
	for _, name in ipairs({ "0 to 100", "Top speed", "Braking", "Grip" }) do
		guiGridListAddColumn(gui.versions, name, 0.16)
	end
	gui.keepVersion = guiCreateButton(8, 184, 128, 28, "Keep this version", false, tab)
	gui.useVersion = guiCreateButton(142, 184, 82, 28, "Use", false, tab)
	gui.replaceVersion = guiCreateButton(230, 184, 82, 28, "Replace", false, tab)
	gui.deleteVersion = guiCreateButton(318, 184, 82, 28, "Delete", false, tab)
	gui.differences = guiCreateLabel(12, 220, 384, 92, "", false, tab)
	guiLabelSetHorizontalAlign(gui.differences, "left", true)
	guiCreateLabel(12, 316, 384, 18, "While driving: [ and ] switch between the versions.", false, tab)
end

local function createValuesTab(tab)
	local gui = editor.gui
	gui.values = guiCreateGridList(8, 8, 392, 240, false, tab)
	guiGridListSetSortingEnabled(gui.values, false)
	guiGridListAddColumn(gui.values, "Name", 0.62)
	guiGridListAddColumn(gui.values, "Value", 0.28)
	editor.rows = {}
	for _, value in ipairs(handlingValues) do
		local row = guiGridListAddRow(gui.values)
		guiGridListSetItemText(gui.values, row, 1, value[1], false, false)
		editor.rows[row] = value.ref
	end
	local row = guiGridListAddRow(gui.values)
	guiGridListSetItemText(gui.values, row, 1, "Drive Type", false, false)
	editor.rows[row] = "driveType"

	gui.valueName = guiCreateLabel(12, 254, 384, 18, "", false, tab)
	gui.valueSlider = guiCreateScrollBar(8, 276, 392, 20, true, false, tab)
	gui.valueLess = guiCreateButton(8, 304, 40, 28, "-", false, tab)
	gui.valueMore = guiCreateButton(54, 304, 40, 28, "+", false, tab)
	gui.valueEdit = guiCreateEdit(104, 304, 110, 28, "", false, tab)
	gui.valueSet = guiCreateButton(220, 304, 60, 28, "Set", false, tab)
	guiCreateLabel(290, 310, 110, 18, "Shift: big steps", false, tab)
end

local function createWindow(title)
	local _, screenHeight = guiGetScreenSize()
	local gui = editor.gui
	gui.window = guiCreateWindow(0, screenHeight - WINDOW_HEIGHT, WINDOW_WIDTH, WINDOW_HEIGHT, title, false)
	guiWindowSetSizable(gui.window, false)

	local tabs = guiCreateTabPanel(8, 24, 414, 366, false, gui.window)
	createTuneTab(guiCreateTab("Auto-tune", tabs))
	createFeelTab(guiCreateTab("Feel", tabs))
	createCompareTab(guiCreateTab("Compare", tabs))
	createValuesTab(guiCreateTab("Values", tabs))

	gui.message = guiCreateLabel(12, 394, 406, 78, "", false, gui.window)
	guiLabelSetHorizontalAlign(gui.message, "left", true)

	local hasClose = editor.mode == 1
	gui.undo = guiCreateButton(8, 478, 60, 30, "Undo", false, gui.window)
	gui.redo = guiCreateButton(72, 478, 60, 30, "Redo", false, gui.window)
	gui.reset = guiCreateButton(136, 478, 92, 30, hasClose and "Reset" or "Load default", false, gui.window)
	gui.save = guiCreateButton(232, 478, hasClose and 122 or 190, 30, "Save to database", false, gui.window)
	if hasClose then
		gui.close = guiCreateButton(358, 478, 64, 30, "Close", false, gui.window)
	end
	guiSetEnabled(gui.save, editor.canEdit)
	guiSetEnabled(gui.keepVersion, editor.canEdit)
	guiSetEnabled(gui.reset, editor.canEdit or editor.mode == 0 and exports.integration:isPlayerVCTMember(localPlayer))
end

local function onVehicleGone()
	if source == editor.vehicle then
		closeHandlingEditor()
	end
end

local function onVehicleLeft(player)
	if player == localPlayer then
		closeHandlingEditor()
	end
end

-- mode 0 edits all vehicles of this kind, 1 edits only this vehicle.
function openHandlingEditor(vehicle, mode)
	if editor and editor.vehicle == vehicle and editor.mode == mode then
		if mode == 1 then
			return
		end
		-- The server has just loaded the default handling.
		local before = copyValues()
		editor.values = Handling.read(vehicle)
		editor.pending = nil
		if not isSameHandling(before, editor.values) then
			table.insert(editor.undo, before)
			editor.redo = {}
		end
		refresh()
		refreshSelectedValue()
		setMessage("The car has the default handling now. Undo brings back what it had.")
		return
	end
	closeHandlingEditor()

	editor = {
		vehicle = vehicle, mode = mode, gui = {}, values = Handling.read(vehicle), undo = {}, redo = {}, keptVersions = 0,
		canEdit = exports.integration:isPlayerVehicleConsultant(localPlayer) or exports.integration:isPlayerAdmin(localPlayer),
	}
	editor.versions = { { name = DATABASE_VERSION, values = copyValues() } }
	HandlingTuner.forgetMeasurements()

	local name = exports.global:getVehicleName(vehicle)
	createWindow(mode == 0 and "Handling of ALL #" .. getElementData(vehicle, "vehicle_shop_id") .. " (" .. name .. ")"
		or "Handling of only vehicle #" .. getElementData(vehicle, "dbid") .. " (" .. name .. ")")
	guiSetInputMode("no_binds_when_editing")
	refresh()
	refreshSelectedValue()
	refreshTuning()
	setMessage("Press M for the mouse, and M again to drive.")

	addEventHandler("onClientGUIClick", editor.gui.window, onClick)
	addEventHandler("onClientGUIScroll", editor.gui.window, onSliderMoved)
	addEventHandler("onClientGUIAccepted", editor.gui.window, onAccepted)
	addEventHandler("onClientGUITabSwitched", editor.gui.window, refreshTuning)
	addEventHandler("onClientClick", root, onWorldClick)
	addEventHandler("onClientRender", root, drawFlash)
	addEventHandler("onClientElementDestroy", root, onVehicleGone)
	addEventHandler("onClientVehicleExit", root, onVehicleLeft)
	bindKey(PREVIOUS_VERSION_KEY, "down", onVersionKey)
	bindKey(NEXT_VERSION_KEY, "down", onVersionKey)
end

function closeHandlingEditor()
	if not editor then
		return
	end
	HandlingTests.stop()
	sync()
	triggerServerEvent("handlingSystem:closed", localPlayer, editor.vehicle)
	removeEventHandler("onClientClick", root, onWorldClick)
	removeEventHandler("onClientRender", root, drawFlash)
	removeEventHandler("onClientElementDestroy", root, onVehicleGone)
	removeEventHandler("onClientVehicleExit", root, onVehicleLeft)
	unbindKey(PREVIOUS_VERSION_KEY, "down", onVersionKey)
	unbindKey(NEXT_VERSION_KEY, "down", onVersionKey)
	guiSetInputMode("allow_binds")
	destroyElement(editor.gui.window)
	editor = nil
	showMouse(false)
end
