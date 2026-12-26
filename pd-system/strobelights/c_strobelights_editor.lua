-- The /managestrobelights editor: a panel, a camera around the vehicle, and arrows to drag a light with.

local WINDOW_WIDTH, WINDOW_HEIGHT = 300, 556
local PICKER_ID = "strobelights"

local STEP, BIG_STEP = 0.01, 0.1 -- metres per click on - and +, and with Shift held
local RANDOM_PERIOD_MIN, RANDOM_PERIOD_MAX = 300, 900 -- ms, for the Randomize button
local AXIS_PICK_DISTANCE = 10 -- pixels
local LIGHT_PICK_DISTANCE = 14 -- pixels

local KIND_LABELS = {
	factory = "Built in (no item needed)",
	emergency = "With Emergency Light Strobes",
	orange = "With Orange Light Strobes",
}

local PATTERN_LABELS = {
	blink = "Blink",
	double = "Double flash",
	triple = "Triple flash",
	strobe = "Fast strobe",
	police = "Cop strobe",
	fade = "Fade in and out",
	steady = "Always on",
}

local AXES = {
	{ field = "x", row = 1, label = "Left / Right", tip = "Right", color = { 255, 80, 80 } },
	{ field = "y", row = 2, label = "Back / Front", tip = "Front", color = { 90, 230, 90 } },
	{ field = "z", row = 3, label = "Down / Up", tip = "Up", color = { 90, 160, 255 } },
}

local COLORS = {
	{ "Red", 255, 0, 0 },
	{ "Blue", 0, 0, 255 },
	{ "White", 255, 255, 255 },
	{ "Amber", 255, 128, 0 },
}

local SLIDERS = {
	{ field = "brightness", label = "Brightness", text = function(value) return ("%d%%"):format(value * 100 + 0.5) end },
	{ field = "size", label = "Size", text = function(value) return ("%.2f m"):format(value) end },
	{ field = "period", label = "Cycle time", text = function(value) return ("%d ms"):format(value + 0.5) end },
	{ field = "delay", label = "Start delay", text = function(value) return ("%d%%"):format(value * 100 + 0.5) end },
}

local screenWidth, screenHeight = guiGetScreenSize()

local editor = nil -- everything about the open editor

local function getLights()
	return editor.sets[editor.kind].lights
end

local function getSelectedLight()
	return editor.selected and getLights()[editor.selected]
end

-- PANEL

local function setButtonText(button, text)
	if guiGetText(button) ~= text then
		guiSetText(button, text)
	end
end

local function refreshButtons()
	local gui = editor.gui
	local hasLight = getSelectedLight() ~= nil
	local isFull = #getLights() >= StrobeLights.MAX_LIGHTS

	guiSetEnabled(gui.add, not isFull)
	guiSetEnabled(gui.copy, hasLight and not isFull)
	guiSetEnabled(gui.mirror, hasLight and not isFull)
	guiSetEnabled(gui.delete, hasLight)
	guiSetEnabled(gui.randomize, #getLights() > 0)

	local hasChanges = false
	for _, set in pairs(editor.sets) do
		hasChanges = hasChanges or set.changed
	end
	guiSetEnabled(gui.save, hasChanges)
	setButtonText(gui.reset, editor.confirm == "reset" and "Click again" or "Reset")
	setButtonText(gui.close, editor.confirm == "close" and "Discard?" or "Close")
end

-- What was last written to a control is remembered, to tell the user's input from our own updates.
local function showValue(control, value)
	local gui = editor.gui
	if gui.axisOfEdit[control] then
		local text = ("%.3f"):format(value)
		gui.shown[control] = text
		guiSetText(control, text)
	else
		local slider = gui.sliderOf[control]
		local limit = StrobeLights.LIMITS[slider.field]
		gui.shown[control] = false
		guiScrollBarSetScrollPosition(control, (value - limit[1]) / (limit[2] - limit[1]) * 100)
		gui.shown[control] = guiScrollBarGetScrollPosition(control)
		guiSetText(gui.sliderLabels[slider.field], slider.label .. ": " .. slider.text(value))
	end
end

local function refreshPosition()
	local light = getSelectedLight()
	for _, axis in ipairs(AXES) do
		if light then
			showValue(editor.gui.edits[axis.field], light[axis.field])
		end
	end
end

local function refreshDetails()
	local gui = editor.gui
	local light = getSelectedLight()

	for _, control in ipairs(gui.lightControls) do
		guiSetEnabled(control, light ~= nil)
	end
	if light then
		refreshPosition()
		for _, slider in ipairs(SLIDERS) do
			showValue(gui.sliders[slider.field], light[slider.field])
		end
		for index, pattern in ipairs(StrobeLights.PATTERNS) do
			if pattern == light.pattern then
				guiComboBoxSetSelected(gui.pattern, index - 1)
			end
		end
	end
	refreshButtons()
end

local function refreshRow(index)
	local light = getLights()[index]
	local grid = editor.gui.grid
	guiGridListSetItemText(grid, index - 1, 1, "Light " .. index, false, false)
	guiGridListSetItemColor(grid, index - 1, 1, light.r, light.g, light.b)
	guiGridListSetItemText(grid, index - 1, 2, PATTERN_LABELS[light.pattern], false, false)
end

local function refreshList()
	guiGridListClear(editor.gui.grid)
	for index in ipairs(getLights()) do
		guiGridListAddRow(editor.gui.grid)
		refreshRow(index)
	end
end

local function selectLight(index)
	editor.selected = getLights()[index] and index or nil
	editor.drag = nil
	local light = getSelectedLight()
	if light then
		editor.camera.target = { light.x, light.y, light.z }
		if guiGridListGetSelectedItem(editor.gui.grid) ~= index - 1 then
			guiGridListSetSelectedItem(editor.gui.grid, index - 1, 1)
		end
	end
	refreshDetails()
end

local function closeColorPicker()
	editor.picking = nil
	exports.colorblender:closePicker(PICKER_ID)
end

local function showSet(kind)
	closeColorPicker()
	editor.kind = kind
	StrobeLights.preview = { vehicle = editor.vehicle, lights = getLights() }
	refreshList()
	selectLight(1)
end

local function markChanged()
	local set = editor.sets[editor.kind]
	set.changed = true
	set.saving = false
	editor.confirm = nil
	refreshButtons()
end

-- CHANGING LIGHTS

local function setField(light, field, value)
	light[field] = StrobeLights.clamp(field, value)
	markChanged()
end

local function setColor(light, r, g, b)
	light.r, light.g, light.b = r, g, b
	markChanged()
	for index, other in ipairs(getLights()) do
		if other == light then
			refreshRow(index)
		end
	end
end

local function insertLight(light)
	table.insert(getLights(), light)
	markChanged()
	refreshList()
	selectLight(#getLights())
end

local function addLight()
	-- In the middle of the roof, where it is easy to find.
	local _, _, _, _, _, top = getElementBoundingBox(editor.vehicle)
	insertLight({
		x = 0, y = 0, z = StrobeLights.clamp("z", top or 1),
		r = 0, g = 0, b = 255,
		brightness = 1, size = 0.5, period = 500, delay = 0, pattern = "blink",
	})
end

local function duplicateLight(isMirror)
	local light = StrobeLights.copyLights({ getSelectedLight() })[1]
	if isMirror then
		light.x = -light.x
	else
		light.z = StrobeLights.clamp("z", light.z + 0.1)
	end
	insertLight(light)
end

local function deleteLight()
	closeColorPicker()
	table.remove(getLights(), editor.selected)
	markChanged()
	refreshList()
	selectLight(math.min(editor.selected, #getLights()))
end

-- Values between 0 and 1 in random order, spread out so that no two are nearly the same.
local function getSpreadValues(count)
	local values = {}
	for index = 1, count do
		local value = (index - 0.75 + math.random() * 0.5) / count
		table.insert(values, math.random(index), value)
	end
	return values
end

-- Lights with the same cycle time keep blinking in step, so every light gets its own.
local function randomizeTiming()
	local lights = getLights()
	local periods, delays = getSpreadValues(#lights), getSpreadValues(#lights)
	for index, light in ipairs(lights) do
		light.period = math.floor(RANDOM_PERIOD_MIN + periods[index] * (RANDOM_PERIOD_MAX - RANDOM_PERIOD_MIN))
		light.delay = delays[index]
	end
	markChanged()
	refreshDetails()
end

-- Gives every light in the set the pattern of the selected one.
local function usePatternForAll()
	local pattern = getSelectedLight().pattern
	for index, light in ipairs(getLights()) do
		light.pattern = pattern
		refreshRow(index)
	end
	markChanged()
end

local function openColorPicker()
	local light = getSelectedLight()
	closeColorPicker()
	editor.picking = { light = light, r = light.r, g = light.g, b = light.b }
	exports.colorblender:openPicker(PICKER_ID, ("#%02X%02X%02X"):format(light.r, light.g, light.b), "Colour of light " .. editor.selected)
end

local function onColorChange(id, _, r, g, b)
	if id == PICKER_ID and editor.picking then
		setColor(editor.picking.light, r, g, b)
	end
end

local function onColorCancel(id)
	local picking = editor.picking
	if id == PICKER_ID and picking then
		editor.picking = nil
		setColor(picking.light, picking.r, picking.g, picking.b)
	end
end

-- CAMERA AND ARROWS

local function updateCamera()
	if not isElement(editor.vehicle) then
		return
	end

	local camera = editor.camera
	for index = 1, 3 do
		camera.focus[index] = camera.focus[index] + (camera.target[index] - camera.focus[index]) * 0.15
	end

	local x, y, z = StrobeLights.toWorld(getElementMatrix(editor.vehicle), camera.focus[1], camera.focus[2], camera.focus[3])
	local yaw, pitch = math.rad(camera.yaw), math.rad(camera.pitch)
	setCameraMatrix(
		x - math.sin(yaw) * math.cos(pitch) * camera.distance,
		y + math.cos(yaw) * math.cos(pitch) * camera.distance,
		z + math.sin(pitch) * camera.distance,
		x, y, z)
end

local function getCursor()
	local x, y = getCursorPosition()
	if x then
		return x * screenWidth, y * screenHeight
	end
end

local function isOverWindow(x, y)
	local windowX, windowY = guiGetPosition(editor.gui.window, false)
	return x >= windowX and x <= windowX + WINDOW_WIDTH and y >= windowY and y <= windowY + WINDOW_HEIGHT
end

local function getArrowLength(x, y, z)
	-- Longer when further away, so the arrows keep the same size on screen.
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	return getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, x, y, z) * 0.15
end

-- Where the arrow of an axis starts and ends on screen, or nil if it is out of view.
local function getArrow(matrix, light, axis)
	local x, y, z = StrobeLights.toWorld(matrix, light.x, light.y, light.z)
	local direction, length = matrix[axis.row], getArrowLength(x, y, z)
	local startX, startY = getScreenFromWorldPosition(
		x + direction[1] * length * 0.2, y + direction[2] * length * 0.2, z + direction[3] * length * 0.2, 1000, false)
	local endX, endY = getScreenFromWorldPosition(
		x + direction[1] * length, y + direction[2] * length, z + direction[3] * length, 1000, false)
	if startX and endX then
		return startX, startY, endX, endY
	end
end

local function getDistanceToSegment(x, y, startX, startY, endX, endY)
	local dx, dy = endX - startX, endY - startY
	local lengthSquared = dx * dx + dy * dy
	local position = lengthSquared > 0 and ((x - startX) * dx + (y - startY) * dy) / lengthSquared or 0
	position = math.max(0, math.min(1, position))
	return getDistanceBetweenPoints2D(x, y, startX + dx * position, startY + dy * position)
end

local function getAxisUnderCursor(matrix, cursorX, cursorY)
	local light = getSelectedLight()
	if not light then
		return nil
	end

	local best, bestDistance = nil, AXIS_PICK_DISTANCE
	for _, axis in ipairs(AXES) do
		local startX, startY, endX, endY = getArrow(matrix, light, axis)
		if startX then
			local distance = getDistanceToSegment(cursorX, cursorY, startX, startY, endX, endY)
			if distance <= bestDistance then
				best, bestDistance = axis, distance
			end
		end
	end
	return best
end

local function getLightUnderCursor(matrix, cursorX, cursorY)
	local best, bestDistance = nil, LIGHT_PICK_DISTANCE
	for index, light in ipairs(getLights()) do
		local x, y = getScreenFromWorldPosition(StrobeLights.toWorld(matrix, light.x, light.y, light.z))
		if x then
			local distance = getDistanceBetweenPoints2D(cursorX, cursorY, x, y)
			if distance <= bestDistance then
				best, bestDistance = index, distance
			end
		end
	end
	return best
end

-- How far along the axis the cursor points: the spot on the axis closest to the line from the camera
-- through the cursor. Nil when looking straight along the axis.
local function getPositionOnAxis(matrix, origin, axis, cursorX, cursorY)
	local originX, originY, originZ = StrobeLights.toWorld(matrix, origin.x, origin.y, origin.z)
	local direction = matrix[axis.row]
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local rayX, rayY, rayZ = getWorldFromScreenPosition(cursorX, cursorY, 50)
	rayX, rayY, rayZ = rayX - cameraX, rayY - cameraY, rayZ - cameraZ
	local rayLength = math.sqrt(rayX * rayX + rayY * rayY + rayZ * rayZ)
	rayX, rayY, rayZ = rayX / rayLength, rayY / rayLength, rayZ / rayLength

	local offsetX, offsetY, offsetZ = originX - cameraX, originY - cameraY, originZ - cameraZ
	local alignment = direction[1] * rayX + direction[2] * rayY + direction[3] * rayZ
	local offsetOnAxis = direction[1] * offsetX + direction[2] * offsetY + direction[3] * offsetZ
	local offsetOnRay = rayX * offsetX + rayY * offsetY + rayZ * offsetZ
	local divisor = 1 - alignment * alignment
	if divisor < 0.001 then
		return nil
	end
	return (alignment * offsetOnRay - offsetOnAxis) / divisor
end

local function updateDrag(matrix, cursorX, cursorY)
	local drag = editor.drag
	if cursorX == drag.cursorX and cursorY == drag.cursorY then
		return
	end
	drag.cursorX, drag.cursorY = cursorX, cursorY

	local position = getPositionOnAxis(matrix, drag.origin, drag.axis, cursorX, cursorY)
	if position then
		local value = StrobeLights.clamp(drag.axis.field, drag.origin[drag.axis.field] + position - drag.grabbedAt)
		if value ~= drag.light[drag.axis.field] then
			setField(drag.light, drag.axis.field, value)
			refreshPosition()
		end
	end
end

local function drawArrows(matrix, cursorX, cursorY)
	local light = getSelectedLight()
	if not light then
		return
	end

	local active = editor.drag and editor.drag.axis
	if not active and cursorX and not isOverWindow(cursorX, cursorY) then
		active = getAxisUnderCursor(matrix, cursorX, cursorY)
	end
	for _, axis in ipairs(AXES) do
		local startX, startY, endX, endY = getArrow(matrix, light, axis)
		if startX then
			local color = axis == active and tocolor(255, 255, 120) or tocolor(unpack(axis.color))
			dxDrawLine(startX, startY, endX, endY, color, axis == active and 5 or 3)
			dxDrawRectangle(endX - 5, endY - 5, 10, 10, color)
			dxDrawText(axis.tip, endX + 9, endY - 7, endX + 9, endY - 7, color, 1, "default-bold")
		end
	end
end

local function drawLightMarks(matrix)
	for index, light in ipairs(getLights()) do
		local x, y = getScreenFromWorldPosition(StrobeLights.toWorld(matrix, light.x, light.y, light.z))
		if x then
			local size = index == editor.selected and 12 or 8
			dxDrawRectangle(x - size / 2 - 1, y - size / 2 - 1, size + 2, size + 2, tocolor(0, 0, 0, 220))
			dxDrawRectangle(x - size / 2, y - size / 2, size, size, tocolor(light.r, light.g, light.b))
			dxDrawText(tostring(index), x + 1, y - 21, x + 1, y - 21, tocolor(0, 0, 0), 1, "default-bold", "center")
			dxDrawText(tostring(index), x, y - 22, x, y - 22, tocolor(255, 255, 255), 1, "default-bold", "center")
		end
	end
end

local closeEditor

local function updateEditor()
	if not isElement(editor.vehicle) or getPedOccupiedVehicle(localPlayer) ~= editor.vehicle then
		closeEditor(true)
		return
	end

	-- The buttons are checked here, because no event tells us about a button released above a window.
	local cursorX, cursorY = getCursor()
	local matrix = getElementMatrix(editor.vehicle)
	if not getKeyState("mouse1") then
		editor.drag = nil
	end
	if not getKeyState("mouse2") then
		editor.turning = nil
	end

	if cursorX and editor.drag then
		updateDrag(matrix, cursorX, cursorY)
	elseif cursorX and editor.turning then
		local camera, last = editor.camera, editor.turning
		camera.yaw = camera.yaw - (cursorX - last.x) * 0.3
		camera.pitch = math.max(-10, math.min(85, camera.pitch + (cursorY - last.y) * 0.3))
		last.x, last.y = cursorX, cursorY
	end

	drawArrows(matrix, cursorX, cursorY)
	drawLightMarks(matrix)

	local hint = "Drag an arrow to move the light  |  Click a number to select it  |  Hold right mouse: turn the camera  |  Wheel: zoom"
	dxDrawText(hint, 1, screenHeight - 59, screenWidth + 1, screenHeight - 59, tocolor(0, 0, 0), 1, "default-bold", "center")
	dxDrawText(hint, 0, screenHeight - 60, screenWidth, screenHeight - 60, tocolor(255, 255, 255), 1, "default-bold", "center")
end

local function onWorldClick(button, state)
	local cursorX, cursorY = getCursor()
	if state ~= "down" or not cursorX or isOverWindow(cursorX, cursorY) or not isElement(editor.vehicle) then
		return
	end

	if button == "right" then
		editor.turning = { x = cursorX, y = cursorY }
	elseif button == "left" then
		local matrix = getElementMatrix(editor.vehicle)
		local axis = getAxisUnderCursor(matrix, cursorX, cursorY)
		if axis then
			local light = getSelectedLight()
			local origin = { x = light.x, y = light.y, z = light.z }
			local grabbedAt = getPositionOnAxis(matrix, origin, axis, cursorX, cursorY)
			if grabbedAt then
				editor.drag = { light = light, axis = axis, origin = origin, grabbedAt = grabbedAt, cursorX = cursorX, cursorY = cursorY }
			end
			return
		end

		local index = getLightUnderCursor(matrix, cursorX, cursorY)
		if index then
			selectLight(index)
		end
	end
end

local function onWheel(key)
	local cursorX, cursorY = getCursor()
	if cursorX and not isOverWindow(cursorX, cursorY) then
		local factor = key == "mouse_wheel_up" and 0.88 or 1 / 0.88
		editor.camera.distance = math.max(1, math.min(25, editor.camera.distance * factor))
	end
end

-- PANEL INPUT

-- Buttons that ask for a second click before they do anything.
local function isConfirmed(action)
	if editor.confirm == action then
		editor.confirm = nil
		return true
	end
	editor.confirm = action
	refreshButtons()
	return false
end

local function saveChanges()
	for kind, set in pairs(editor.sets) do
		if set.changed then
			set.saving = true
			triggerServerEvent("strobelights:save", resourceRoot, kind, set.lights)
		end
	end
end

local function onPanelClick(button)
	if button ~= "left" then
		return
	end

	local gui = editor.gui
	local light = getSelectedLight()
	if source == gui.grid then
		selectLight(guiGridListGetSelectedItem(gui.grid) + 1)
	elseif source == gui.add then
		addLight()
	elseif source == gui.randomize then
		randomizeTiming()
	elseif source == gui.save then
		saveChanges()
	elseif source == gui.reset then
		if isConfirmed("reset") then
			refreshButtons()
			triggerServerEvent("strobelights:reset", resourceRoot, editor.kind)
		end
	elseif source == gui.close then
		if not guiGetEnabled(gui.save) or isConfirmed("close") then
			closeEditor(true)
		end
	elseif not light then
		return
	elseif source == gui.copy or source == gui.mirror then
		duplicateLight(source == gui.mirror)
	elseif source == gui.delete then
		deleteLight()
	elseif source == gui.patternForAll then
		usePatternForAll()
	elseif source == gui.customColor then
		openColorPicker()
	elseif gui.colorOf[source] then
		local color = gui.colorOf[source]
		setColor(light, color[2], color[3], color[4])
	elseif gui.stepOf[source] then
		local step = gui.stepOf[source]
		local isBig = getKeyState("lshift") or getKeyState("rshift")
		setField(light, step.field, light[step.field] + step.direction * (isBig and BIG_STEP or STEP))
		refreshPosition()
	end
end

local function onEditChanged()
	local axis = editor.gui.axisOfEdit[source]
	local light = getSelectedLight()
	local text = axis and guiGetText(source)
	if light and text and text ~= editor.gui.shown[source] and tonumber(text) then
		editor.gui.shown[source] = text
		setField(light, axis.field, tonumber(text))
	end
end

local function onSliderMoved()
	local gui = editor.gui
	local slider = gui.sliderOf[source]
	local light = getSelectedLight()
	local position = slider and guiScrollBarGetScrollPosition(source)
	if light and slider and gui.shown[source] and position ~= gui.shown[source] then
		gui.shown[source] = position
		local limit = StrobeLights.LIMITS[slider.field]
		setField(light, slider.field, limit[1] + position / 100 * (limit[2] - limit[1]))
		guiSetText(gui.sliderLabels[slider.field], slider.label .. ": " .. slider.text(light[slider.field]))
	end
end

local function onComboChosen()
	local gui = editor.gui
	local index = guiComboBoxGetSelected(source) + 1
	if source == gui.kind and editor.kinds[index] then
		editor.confirm = nil
		showSet(editor.kinds[index])
	elseif source == gui.pattern and StrobeLights.PATTERNS[index] then
		local light = getSelectedLight()
		if light and light.pattern ~= StrobeLights.PATTERNS[index] then
			light.pattern = StrobeLights.PATTERNS[index]
			markChanged()
			refreshRow(editor.selected)
		end
	end
end

local function createPanel(title)
	local gui = {
		edits = {}, axisOfEdit = {}, stepOf = {}, colorOf = {},
		sliders = {}, sliderOf = {}, sliderLabels = {},
		lightControls = {}, shown = {},
	}
	local window = guiCreateWindow(screenWidth - WINDOW_WIDTH - 20, math.max(0, (screenHeight - WINDOW_HEIGHT) / 2), WINDOW_WIDTH, WINDOW_HEIGHT, title, false)
	guiWindowSetSizable(window, false)
	gui.window = window

	-- Controls that only make sense while a light is selected.
	local function forLight(control)
		table.insert(gui.lightControls, control)
		return control
	end

	gui.kind = guiCreateComboBox(10, 26, 280, 90, "", false, window)
	for _, kind in ipairs(editor.kinds) do
		guiComboBoxAddItem(gui.kind, KIND_LABELS[kind])
	end

	gui.grid = guiCreateGridList(10, 56, 280, 128, false, window)
	guiGridListSetSortingEnabled(gui.grid, false)
	guiGridListAddColumn(gui.grid, "Light", 0.4)
	guiGridListAddColumn(gui.grid, "Pattern", 0.5)

	gui.add = guiCreateButton(10, 190, 67, 26, "Add", false, window)
	gui.copy = guiCreateButton(81, 190, 67, 26, "Copy", false, window)
	gui.mirror = guiCreateButton(152, 190, 67, 26, "Mirror", false, window)
	gui.delete = guiCreateButton(223, 190, 67, 26, "Delete", false, window)

	for index, axis in ipairs(AXES) do
		local y = 224 + (index - 1) * 27
		guiCreateLabel(10, y + 4, 90, 20, axis.label, false, window)
		local minus = forLight(guiCreateButton(102, y, 30, 24, "-", false, window))
		local edit = forLight(guiCreateEdit(136, y, 120, 24, "", false, window))
		local plus = forLight(guiCreateButton(260, y, 30, 24, "+", false, window))
		gui.stepOf[minus] = { field = axis.field, direction = -1 }
		gui.stepOf[plus] = { field = axis.field, direction = 1 }
		gui.edits[axis.field] = edit
		gui.axisOfEdit[edit] = axis
	end

	for index, color in ipairs(COLORS) do
		local button = forLight(guiCreateButton(10 + (index - 1) * 56, 309, 53, 26, color[1], false, window))
		gui.colorOf[button] = color
	end
	gui.customColor = forLight(guiCreateButton(234, 309, 56, 26, "Other", false, window))

	for index, slider in ipairs(SLIDERS) do
		local y = 372 + (index - 1) * 27
		gui.sliderLabels[slider.field] = guiCreateLabel(10, y + 2, 130, 20, slider.label, false, window)
		local bar = forLight(guiCreateScrollBar(142, y, 148, 20, true, false, window))
		gui.sliders[slider.field] = bar
		gui.sliderOf[bar] = slider
	end

	-- After the sliders, so that its open list is drawn over them.
	guiCreateLabel(10, 345, 90, 20, "Pattern", false, window)
	gui.patternForAll = forLight(guiCreateButton(234, 341, 56, 24, "For all", false, window))
	gui.pattern = forLight(guiCreateComboBox(102, 341, 128, 165, "", false, window))
	for _, pattern in ipairs(StrobeLights.PATTERNS) do
		guiComboBoxAddItem(gui.pattern, PATTERN_LABELS[pattern])
	end

	gui.randomize = guiCreateButton(10, 482, 280, 26, "Randomize timing of all lights", false, window)
	gui.save = guiCreateButton(10, 516, 90, 30, "Save", false, window)
	gui.reset = guiCreateButton(105, 516, 90, 30, "Reset", false, window)
	gui.close = guiCreateButton(200, 516, 90, 30, "Close", false, window)
	return gui
end

-- OPENING AND CLOSING

closeEditor = function(tellServer)
	if not editor then
		return
	end
	removeEventHandler("onClientPreRender", root, updateCamera)
	removeEventHandler("onClientRender", root, updateEditor)
	removeEventHandler("onClientClick", root, onWorldClick)
	removeEventHandler("onColorPickerChange", root, onColorChange)
	removeEventHandler("onColorPickerCancel", root, onColorCancel)
	unbindKey("mouse_wheel_up", "down", onWheel)
	unbindKey("mouse_wheel_down", "down", onWheel)

	closeColorPicker()
	destroyElement(editor.gui.window)
	editor = nil
	StrobeLights.preview = nil

	guiSetInputMode("allow_binds")
	showCursor(false)
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
	if tellServer then
		triggerServerEvent("strobelights:editorClosed", resourceRoot)
	end
end

addEvent("strobelights:openEditor", true)
addEventHandler("strobelights:openEditor", resourceRoot, function(vehicle, kinds, kindInUse)
	closeEditor(false)

	if getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		triggerServerEvent("strobelights:editorClosed", resourceRoot)
		return
	end

	local _, _, heading = getElementRotation(vehicle)
	editor = {
		vehicle = vehicle,
		kinds = {},
		sets = {},
		camera = { yaw = heading - 35, pitch = 15, distance = getElementRadius(vehicle) * 2 + 2, focus = { 0, 0, 0 }, target = { 0, 0, 0 } },
	}
	for index, set in ipairs(kinds) do
		editor.kinds[index] = set.kind
		editor.sets[set.kind] = { lights = StrobeLights.copyLights(set.lights), changed = false }
	end
	editor.gui = createPanel("Strobe lights - " .. getVehicleNameFromModel(getElementModel(vehicle)))

	showCursor(true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)

	addEventHandler("onClientGUIClick", editor.gui.window, onPanelClick)
	addEventHandler("onClientGUIChanged", editor.gui.window, onEditChanged)
	addEventHandler("onClientGUIScroll", editor.gui.window, onSliderMoved)
	addEventHandler("onClientGUIComboBoxAccepted", editor.gui.window, onComboChosen)
	addEventHandler("onClientPreRender", root, updateCamera)
	addEventHandler("onClientRender", root, updateEditor)
	addEventHandler("onClientClick", root, onWorldClick)
	addEventHandler("onColorPickerChange", root, onColorChange)
	addEventHandler("onColorPickerCancel", root, onColorCancel)
	bindKey("mouse_wheel_up", "down", onWheel)
	bindKey("mouse_wheel_down", "down", onWheel)

	for index, kind in ipairs(editor.kinds) do
		if kind == kindInUse then
			guiComboBoxSetSelected(editor.gui.kind, index - 1)
		end
	end
	showSet(kindInUse)
end)

addEvent("strobelights:closeEditor", true)
addEventHandler("strobelights:closeEditor", resourceRoot, function()
	closeEditor(false)
end)

addEvent("strobelights:saved", true)
addEventHandler("strobelights:saved", resourceRoot, function(kind)
	local set = editor and editor.sets[kind]
	if set and set.saving then
		set.saving = false
		set.changed = false
		refreshButtons()
	end
end)

addEvent("strobelights:wasReset", true)
addEventHandler("strobelights:wasReset", resourceRoot, function(kind, lights)
	if editor and editor.sets[kind] then
		editor.sets[kind] = { lights = StrobeLights.copyLights(lights), changed = false }
		showSet(editor.kind)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	closeEditor(false)
end)
