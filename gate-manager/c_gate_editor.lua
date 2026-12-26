--[[
	The 3D gate editor: a panel, a camera around the gate, and arrows and rings to place it with.

	The gate itself is hidden for the editing player only. They see two copies instead, one closed and one open. The
	one being edited is solid and the other one see-through. Both have an outline that also shows through walls and
	the ground, and a third outline keeps moving from closed to open. Nobody else notices anything until the gate is
	saved.
]]

local WINDOW_WIDTH, WINDOW_HEIGHT = 300, 484

local MOVE_STEP, BIG_MOVE_STEP = 0.05, 0.5 -- metres per click on - and +, and with Shift held
local TURN_STEP, BIG_TURN_STEP = 1, 15 -- degrees, the same. Shift also makes the rings snap to the big step.
local PICK_DISTANCE = 10 -- pixels
local NEW_GATE_MODEL = 980
local NEW_GATE_DISTANCE = 8 -- metres in front of the player
local COPY_DISTANCE = 20 -- metres. A copy goes next to a gate this close, and otherwise in front of the player.
local TEST_PAUSE = 1000 -- ms the gate stays open during a test

local CAMERA_SPEED, FAST_CAMERA_SPEED = 4, 12 -- metres per second, and with Shift held
local CAMERA_MAX_DISTANCE = 100 -- metres the camera can be moved away from the gate

local PREVIEW_TIME, PREVIEW_PAUSE = 2500, 700 -- ms the moving outline takes to open, and how long it stays open
local SEE_THROUGH = 150 -- alpha of the gate that is not being edited

local ZONE_CORNERS = 48
local ZONE_RING_WIDTH = 4 -- metres. The zone follows the ground between its rings.
local ZONE_MAX_RISE, ZONE_MAX_DROP = 2, 4 -- metres the ground may differ from one ring to the next
local PLAYER_HEIGHT = 1 -- the middle of a player above the ground
local WALL_HEIGHT = 1.2

local DEFAULT_BOX = { -3, -0.2, -2, 3, 0.2, 2 } -- while the size of a model is not known

local STATES = { "closed", "open" }
local STATE_LABELS = { closed = "Closed", open = "Open" }
local TOOL_LABELS = { move = "Move", turn = "Turn" }

-- The three numbers shown for each state and tool. The open gate is compared to the closed one, so it comes along
-- when that is moved: sideways, forward and up as seen from the closed gate, and how far it turns.
local ROWS = {
	closed = {
		move = { { "x", "X" }, { "y", "Y" }, { "z", "Z (height)" } },
		turn = { { "rz", "Turn (blue)" }, { "rx", "Tilt (red)" }, { "ry", "Tilt (green)" } },
	},
	open = {
		move = { { "side", "Sideways" }, { "front", "Forward" }, { "up", "Up" } },
		turn = { { "turnZ", "Turn (blue)" }, { "turnX", "Tilt (red)" }, { "turnY", "Tilt (green)" } },
	},
}

local AXES = {
	{ tip = "Side", moveField = "side", closedTurn = "rx", openTurn = "turnX", color = { 255, 80, 80 } },
	{ tip = "Front", moveField = "front", closedTurn = "ry", openTurn = "turnY", color = { 90, 230, 90 } },
	{ tip = "Up", moveField = "up", closedTurn = "rz", openTurn = "turnZ", color = { 90, 160, 255 } },
}

-- The corner is where the red square to drag is, counted from the front of the gate.
local ZONES = {
	{ field = "footRange", label = "On foot", alpha = 70, corner = 24 },
	{ field = "carRange", label = "In a car", alpha = 35, corner = 29 },
}

local function formatRange(value)
	return value == 0 and "Off" or ("%g m"):format(value)
end

local SLIDERS = {
	{ field = "footRange", label = "On foot", min = 0, max = 50, step = 1, text = formatRange },
	{ field = "carRange", label = "In a car", min = 0, max = 50, step = 1, text = formatRange },
	{ field = "openingTime", label = "Opening time", min = 0.5, max = 20, step = 0.5, text = function(value) return ("%g s"):format(value) end },
	{ field = "closeAfter", label = "Closes after", min = 0, max = 100, step = 1, text = function(value) return value == 0 and "Never" or ("%g s"):format(value) end },
}

local PRESETS = { "Slide", "Up", "Down", "Swing", "Tilt" }

-- How the camera moves: forward, to the right, and up.
local CAMERA_KEYS = {
	w = { 1, 0, 0 },
	s = { -1, 0, 0 },
	d = { 0, 1, 0 },
	a = { 0, -1, 0 },
	e = { 0, 0, 1 },
	q = { 0, 0, -1 },
}
local CAMERA_BACK_KEY = "home"

-- The corners of a box are numbered from 0 to 7: 1 is added for the right side, 2 for the front and 4 for the top.
local BOX_EDGES = { { 0, 1 }, { 2, 3 }, { 4, 5 }, { 6, 7 }, { 0, 2 }, { 1, 3 }, { 4, 6 }, { 5, 7 }, { 0, 4 }, { 1, 5 }, { 2, 6 }, { 3, 7 } }
local BOX_SIDES = { { 0, 1, 2, 3 }, { 4, 5, 6, 7 }, { 0, 1, 4, 5 }, { 2, 3, 6, 7 }, { 0, 2, 4, 6 }, { 1, 3, 5, 7 } }

local screenWidth, screenHeight = guiGetScreenSize()

local editor = nil -- everything about the open editor

function isGateEditorOpen()
	return editor ~= nil
end

-- THE GATE

local function round(value, step)
	return math.floor(value / step + 0.5) * step
end

local function getBox()
	local minX, minY, minZ, maxX, maxY, maxZ = getElementBoundingBox(editor.objects.closed)
	if minX and maxX > minX then
		return minX, minY, minZ, maxX, maxY, maxZ
	end
	return unpack(DEFAULT_BOX)
end

-- The directions of the arrows: along the closed gate, away from it, and up.
local function getGateAxes()
	local gate = editor.gate
	return Gates.getMatrix(gate.x, gate.y, gate.z, 0, 0, gate.rz)
end

-- The position and rotation of the closed or the open gate in the world.
local function getPlacement(state)
	local gate = editor.gate
	if state == "closed" then
		return gate.x, gate.y, gate.z, gate.rx, gate.ry, gate.rz
	end
	local x, y, z = Gates.toWorld(getGateAxes(), gate.side, gate.front, gate.up)
	return x, y, z, gate.rx + gate.turnX, gate.ry + gate.turnY, gate.rz + gate.turnZ
end

local function getMiddle(state)
	local minX, minY, minZ, maxX, maxY, maxZ = getBox()
	return Gates.toWorld(Gates.getMatrix(getPlacement(state)), (minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
end

-- How far the closed gate reaches from its own position to each side, seen along the arrows.
local function getExtents()
	local gate = editor.gate
	local box = { getBox() }
	local matrix = Gates.getMatrix(0, 0, 0, gate.rx, gate.ry, 0)
	local lowest, highest = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for corner = 0, 7 do
		local point = { Gates.toWorld(matrix,
			box[corner % 2 == 0 and 1 or 4],
			box[math.floor(corner / 2) % 2 == 0 and 2 or 5],
			box[corner < 4 and 3 or 6]) }
		for index = 1, 3 do
			lowest[index] = math.min(lowest[index], point[index])
			highest[index] = math.max(highest[index], point[index])
		end
	end
	return lowest, highest
end

local function placeObjects()
	for _, state in ipairs(STATES) do
		local x, y, z, rx, ry, rz = getPlacement(state)
		setElementPosition(editor.objects[state], x, y, z)
		setElementRotation(editor.objects[state], rx, ry, rz)
		setElementAlpha(editor.objects[state], state == editor.state and 255 or SEE_THROUGH)
	end
end

local function setTurn(field, value)
	local gate = editor.gate
	gate[field] = Gates.getTurn(0, value)
end

-- PANEL

local function setButtonActive(button, isActive)
	guiSetProperty(button, "NormalTextColour", isActive and "FF7CFC7C" or "FFFFFFFF")
end

local function setText(element, text)
	if guiGetText(element) ~= text then
		guiSetText(element, text)
	end
end

local function refreshButtons()
	local gui = editor.gui
	guiSetEnabled(gui.save, editor.changed and not editor.saving)
	setText(gui.test, editor.test and "Stop" or "Test")
	setText(gui.close, editor.confirmClose and "Discard?" or "Close")
end

-- What was last written to a control is remembered, to tell the user's input from our own updates.
local function showText(edit, text)
	editor.gui.shown[edit] = text
	setText(edit, text)
end

local function refreshRows()
	local gui = editor.gui
	for index, row in ipairs(ROWS[editor.state][editor.tool]) do
		setText(gui.rowLabels[index], row[2])
		showText(gui.rowEdits[index], ("%.3f"):format(editor.gate[row[1]]))
	end
end

local function refreshSlider(slider)
	local gui = editor.gui
	local bar, value = gui.sliders[slider.field], editor.gate[slider.field]
	gui.shown[bar] = nil
	guiScrollBarSetScrollPosition(bar, math.max(0, math.min(100, (value - slider.min) / (slider.max - slider.min) * 100)))
	gui.shown[bar] = guiScrollBarGetScrollPosition(bar)
	setText(gui.sliderLabels[slider.field], slider.label .. ": " .. slider.text(value))
end

local function refreshCode()
	local gui = editor.gui
	local label = Gates.TYPES[editor.gate.type].code
	setText(gui.codeLabel, label or "Code")
	guiSetEnabled(gui.code, label ~= nil)
end

local function refreshModel()
	setText(editor.gui.modelLabel, "Model " .. editor.gate.model .. ": " .. getGateModelName(editor.gate.model))
end

local function refreshMode()
	local gui = editor.gui
	for state, button in pairs(gui.states) do
		setButtonActive(button, state == editor.state)
	end
	for tool, button in pairs(gui.tools) do
		setButtonActive(button, tool == editor.tool)
	end
	refreshRows()
end

local function stopTest()
	local test = editor.test
	if test then
		editor.test = nil
		if isTimer(test.timer) then
			killTimer(test.timer)
		end
		stopObject(editor.objects.closed)
		placeObjects()
	end
end

local function markChanged()
	stopTest()
	editor.changed = true
	editor.confirmClose = false
	editor.zonesOutdated = true
	refreshButtons()
end

local function onGateMoved()
	markChanged()
	placeObjects()
	refreshRows()
end

local function setState(state)
	editor.state = state
	editor.drag = nil
	refreshMode()
	if not editor.test then
		placeObjects()
	end
end

local function setTool(tool)
	editor.tool = tool
	editor.drag = nil
	refreshMode()
end

-- WAYS TO OPEN

-- Fills in where the gate opens to. Using the same one again gives the other direction.
local function usePreset(name)
	local gate = editor.gate
	local lowest, highest = getExtents()
	local try = editor.presetName == name and editor.presetTry + 1 or 0
	editor.presetName, editor.presetTry = name, try

	local isOther = try % 2 == 1
	local side, front, up, turnY, turnZ = 0, 0, 0, 0, 0
	if name == "Slide" then
		side = (highest[1] - lowest[1]) * (isOther and -1 or 1)
	elseif name == "Up" then
		up = highest[3] - lowest[3]
	elseif name == "Down" then
		up = lowest[3] - highest[3]
	elseif name == "Tilt" then
		turnY = isOther and -90 or 90
	elseif name == "Swing" then
		-- Around one end of the gate, both ways, and then around the other end. The end where the gate has its
		-- own position goes first, because that is where models that are meant to swing have their hinges.
		turnZ = isOther and -90 or 90
		local isLowFirst = math.abs(lowest[1]) <= math.abs(highest[1])
		local isSecondEnd = try % 4 >= 2
		local hingeX = isLowFirst ~= isSecondEnd and lowest[1] or highest[1]
		local hingeY = (lowest[2] + highest[2]) / 2
		local sin, cos = math.sin(math.rad(turnZ)), math.cos(math.rad(turnZ))
		side = hingeX - (hingeX * cos - hingeY * sin)
		front = hingeY - (hingeX * sin + hingeY * cos)
	end

	gate.side, gate.front, gate.up = side, front, up
	gate.turnX, gate.turnY, gate.turnZ = 0, turnY, turnZ
	onGateMoved()
	setState("open")
end

-- Used by the model list. Keeps the bottom of the gate where it is.
function setEditedGateModel(model)
	if not editor or model == editor.gate.model then
		return editor ~= nil
	end

	local lowest = getExtents()
	for _, state in ipairs(STATES) do
		if not setElementModel(editor.objects[state], model) then
			setElementModel(editor.objects.closed, editor.gate.model)
			return false
		end
	end
	local newLowest = getExtents()
	editor.gate.model = model
	editor.gate.z = editor.gate.z + lowest[3] - newLowest[3]

	-- A slide or a swing depends on the size of the gate.
	if editor.presetName then
		local state = editor.state
		editor.presetTry = editor.presetTry - 1
		usePreset(editor.presetName)
		setState(state)
	end
	onGateMoved()
	refreshModel()
	return true
end

function getEditedGateModel()
	return editor and editor.gate.model
end

-- TEST

local function moveTestObject(from, to, whenDone)
	local x, y, z, rx, ry, rz = getPlacement(to)
	local _, _, _, fromX, fromY, fromZ = getPlacement(from)
	local time = editor.gate.openingTime * 1000
	moveObject(editor.objects.closed, time, x, y, z, Gates.getTurn(fromX, rx), Gates.getTurn(fromY, ry), Gates.getTurn(fromZ, rz))
	editor.test.timer = setTimer(whenDone, time + TEST_PAUSE, 1)
end

local function startTest()
	placeObjects()
	setElementAlpha(editor.objects.closed, 255)
	setElementAlpha(editor.objects.open, 0)
	editor.test = {}
	editor.drag = nil
	moveTestObject("closed", "open", function()
		moveTestObject("open", "closed", function()
			stopTest()
			refreshButtons()
		end)
	end)
	refreshButtons()
end

-- RED ZONES

-- The ground at a point, close to the height of the ground next to it. Looking from higher up would find roofs.
local function getGround(x, y, nearby)
	local z = getGroundPosition(x, y, nearby + ZONE_MAX_RISE)
	return z and z > nearby - ZONE_MAX_DROP and z <= nearby + ZONE_MAX_RISE and z or nearby
end

-- The area on the ground from which the gate can be opened, or nil if there is none.
local function buildZone(zone)
	local range = editor.gate[zone.field]
	local middleX, middleY, middleZ = getMiddle("closed")
	local lowest = getExtents()
	local base = getGround(middleX, middleY, editor.gate.z + lowest[3])

	-- The distance is measured in 3D, so on the ground it is a little less.
	local function getReach(ground)
		return math.sqrt(math.max(0, range * range - (ground + PLAYER_HEIGHT - middleZ) ^ 2))
	end
	local radius = getReach(base)
	if radius <= 0 then
		return nil
	end

	local rings = math.max(1, math.min(8, math.ceil(radius / ZONE_RING_WIDTH)))
	local color = tocolor(255, 0, 0, zone.alpha)
	local strips, previous = {}, nil
	local directions = {}
	for corner = 0, ZONE_CORNERS do
		local angle = math.rad(editor.gate.rz + 90 + corner * 360 / ZONE_CORNERS)
		directions[corner] = { math.cos(angle), math.sin(angle) }
	end
	for ring = 0, rings do
		local points = {}
		for corner = 0, ZONE_CORNERS do
			local direction = directions[corner]
			local nearby = previous and previous[corner][3] or base
			local distance = radius * ring / rings
			if ring == rings then
				distance = getReach(getGround(middleX + direction[1] * radius, middleY + direction[2] * radius, nearby))
			end
			local x, y = middleX + direction[1] * distance, middleY + direction[2] * distance
			points[corner] = { x, y, getGround(x, y, nearby) + 0.06, color }
		end
		if previous then
			local strip = {}
			for corner = 0, ZONE_CORNERS do
				table.insert(strip, previous[corner])
				table.insert(strip, points[corner])
			end
			table.insert(strips, strip)
		end
		previous = points
	end

	-- A low wall around it, to see the edge from any angle.
	local wall = {}
	for corner = 0, ZONE_CORNERS do
		local point = previous[corner]
		table.insert(wall, { point[1], point[2], point[3], tocolor(255, 0, 0, zone.alpha * 2) })
		table.insert(wall, { point[1], point[2], point[3] + WALL_HEIGHT, tocolor(255, 0, 0, 0) })
	end
	table.insert(strips, wall)

	return { strips = strips, edge = previous, handle = previous[zone.corner], direction = directions[zone.corner], middleX = middleX, middleY = middleY, middleZ = middleZ }
end

local function updateZones()
	-- Again every second, because the ground may still have been loading.
	local now = getTickCount()
	if not editor.zones or now - editor.zones.builtAt > (editor.zonesOutdated and 50 or 1000) then
		editor.zones = { builtAt = now }
		editor.zonesOutdated = false
		for _, zone in ipairs(ZONES) do
			editor.zones[zone.field] = buildZone(zone)
		end
	end
end

local function drawZones()
	for _, zone in ipairs(ZONES) do
		local built = editor.zones[zone.field]
		if built then
			for _, strip in ipairs(built.strips) do
				dxDrawPrimitive3D("trianglestrip", false, unpack(strip))
			end
			for corner = 1, ZONE_CORNERS do
				local from, to = built.edge[corner - 1], built.edge[corner]
				dxDrawLine3D(from[1], from[2], from[3], to[1], to[2], to[3], tocolor(255, 40, 40, 200), 2)
			end
		end
	end
end

-- CAMERA

local function isShiftHeld()
	return getKeyState("lshift") or getKeyState("rshift")
end

local function isCameraKeyHeld(key)
	local pressed = editor.camera.pressed
	if pressed[key] and not getKeyState(key) then
		pressed[key] = nil
	end
	return pressed[key]
end

-- Where the camera is going: to the gate being edited, until the player moves it somewhere else.
local function updateCameraTarget(seconds)
	local camera = editor.camera
	local forward, right, up = 0, 0, 0
	for key, direction in pairs(CAMERA_KEYS) do
		if isCameraKeyHeld(key) then
			forward, right, up = forward + direction[1], right + direction[2], up + direction[3]
		end
	end

	local length = math.sqrt(forward * forward + right * right + up * up)
	if length > 0 then
		if not camera.isFree then
			camera.isFree = true
			camera.target = { unpack(camera.focus) }
		end
		local distance = (isShiftHeld() and FAST_CAMERA_SPEED or CAMERA_SPEED) * seconds / length
		local sin, cos = math.sin(math.rad(camera.yaw)), math.cos(math.rad(camera.yaw))
		local x = camera.target[1] + (sin * forward - cos * right) * distance
		local y = camera.target[2] + (-cos * forward - sin * right) * distance
		local z = camera.target[3] + up * distance
		local middleX, middleY, middleZ = getMiddle("closed")
		local newDistance = getDistanceBetweenPoints3D(x, y, z, middleX, middleY, middleZ)
		local oldDistance = getDistanceBetweenPoints3D(camera.target[1], camera.target[2], camera.target[3], middleX, middleY, middleZ)
		if newDistance <= CAMERA_MAX_DISTANCE or newDistance < oldDistance then
			camera.target = { x, y, z }
		end
	elseif not camera.isFree then
		camera.target = { getMiddle(editor.state) }
	end
end

local function updateCamera(timeSlice)
	local camera = editor.camera
	if not editor.drag then
		updateCameraTarget(math.min(timeSlice, 100) / 1000)
		for index = 1, 3 do
			camera.focus[index] = camera.focus[index] + (camera.target[index] - camera.focus[index]) * 0.15
		end
	end

	local yaw, pitch = math.rad(camera.yaw), math.rad(camera.pitch)
	local x, y, z = unpack(camera.focus)
	setCameraMatrix(
		x - math.sin(yaw) * math.cos(pitch) * camera.distance,
		y + math.cos(yaw) * math.cos(pitch) * camera.distance,
		z + math.sin(pitch) * camera.distance,
		x, y, z)

	updateZones()
	drawZones()
end

-- Only pressing is bound, because that does nothing while the player is typing in the panel.
local function onCameraKey(key)
	if key == CAMERA_BACK_KEY then
		editor.camera.isFree = false
	else
		editor.camera.pressed[key] = true
	end
end

local function getCursor()
	local x, y = getCursorPosition()
	if x then
		return x * screenWidth, y * screenHeight
	end
end

local function getWindows()
	return { editor.gui.window, getGateModelWindow() }
end

-- Otherwise the keys that move the camera would still type into the last used text box.
local function stopTyping()
	for _, window in ipairs(getWindows()) do
		for _, edit in ipairs(getElementChildren(window, "gui-edit")) do
			guiBlur(edit)
		end
	end
end

local function isOverWindow(x, y)
	for _, window in ipairs(getWindows()) do
		local windowX, windowY = guiGetPosition(window, false)
		local width, height = guiGetSize(window, false)
		if x >= windowX and x <= windowX + width and y >= windowY and y <= windowY + height then
			return true
		end
	end
	return false
end

-- ARROWS AND RINGS

-- Longer when further away, so that they keep the same size on screen.
local function getHandleLength(x, y, z)
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	return getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, x, y, z) * 0.17
end

local function getScreenPoint(x, y, z)
	return getScreenFromWorldPosition(x, y, z, 1000, false)
end

-- Where the arrow of an axis starts and ends on screen, or nil if it is out of view.
local function getArrow(axisIndex)
	local x, y, z = getMiddle(editor.state)
	local direction, length = getGateAxes()[axisIndex], getHandleLength(x, y, z)
	local startX, startY = getScreenPoint(x + direction[1] * length * 0.2, y + direction[2] * length * 0.2, z + direction[3] * length * 0.2)
	local endX, endY = getScreenPoint(x + direction[1] * length, y + direction[2] * length, z + direction[3] * length)
	if startX and endX then
		return startX, startY, endX, endY
	end
end

-- The line a ring turns around, and two directions in the plane of the ring. A gate turns around the vertical
-- line first, then around its own side, and then around its own front.
local function getRingDirections(axisIndex)
	local _, _, _, rx, _, rz = getPlacement(editor.state)
	local flat, tilted = Gates.getMatrix(0, 0, 0, 0, 0, rz), Gates.getMatrix(0, 0, 0, rx, 0, rz)
	if axisIndex == 1 then
		return flat[1], flat[2], flat[3]
	elseif axisIndex == 2 then
		return tilted[2], tilted[3], tilted[1]
	end
	return flat[3], { 1, 0, 0 }, { 0, 1, 0 }
end

local function getRingPoints(axisIndex)
	local x, y, z = getPlacement(editor.state)
	local _, u, v = getRingDirections(axisIndex)
	local radius = getHandleLength(x, y, z)
	local points = {}
	for step = 0, 36 do
		local cos, sin = math.cos(math.rad(step * 10)) * radius, math.sin(math.rad(step * 10)) * radius
		local pointX, pointY = getScreenPoint(x + u[1] * cos + v[1] * sin, y + u[2] * cos + v[2] * sin, z + u[3] * cos + v[3] * sin)
		points[step] = pointX and { pointX, pointY }
	end
	return points
end

local function getDistanceToSegment(x, y, startX, startY, endX, endY)
	local dx, dy = endX - startX, endY - startY
	local lengthSquared = dx * dx + dy * dy
	local position = lengthSquared > 0 and ((x - startX) * dx + (y - startY) * dy) / lengthSquared or 0
	position = math.max(0, math.min(1, position))
	return getDistanceBetweenPoints2D(x, y, startX + dx * position, startY + dy * position)
end

local function getDistanceToAxis(axisIndex, cursorX, cursorY)
	if editor.tool == "move" then
		local startX, startY, endX, endY = getArrow(axisIndex)
		return startX and getDistanceToSegment(cursorX, cursorY, startX, startY, endX, endY) or math.huge
	end

	local nearest = math.huge
	local points = getRingPoints(axisIndex)
	for step = 1, 36 do
		local from, to = points[step - 1], points[step]
		if from and to then
			nearest = math.min(nearest, getDistanceToSegment(cursorX, cursorY, from[1], from[2], to[1], to[2]))
		end
	end
	return nearest
end

local function getAxisUnderCursor(cursorX, cursorY)
	local best, bestDistance = nil, PICK_DISTANCE
	for index in ipairs(AXES) do
		local distance = getDistanceToAxis(index, cursorX, cursorY)
		if distance <= bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

local function getZoneUnderCursor(cursorX, cursorY)
	for _, zone in ipairs(ZONES) do
		local built = editor.zones and editor.zones[zone.field]
		if built then
			local x, y = getScreenPoint(built.handle[1], built.handle[2], built.handle[3])
			if x and getDistanceBetweenPoints2D(cursorX, cursorY, x, y) <= PICK_DISTANCE then
				return zone, built
			end
		end
	end
end

local function getCursorRay(cursorX, cursorY)
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local x, y, z = getWorldFromScreenPosition(cursorX, cursorY, 50)
	x, y, z = x - cameraX, y - cameraY, z - cameraZ
	local length = math.sqrt(x * x + y * y + z * z)
	return cameraX, cameraY, cameraZ, x / length, y / length, z / length
end

-- How far along a line the cursor points: the spot on the line closest to the line from the camera through the
-- cursor. Nil when looking straight along it.
local function getPositionOnLine(origin, direction, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, rayX, rayY, rayZ = getCursorRay(cursorX, cursorY)
	local offsetX, offsetY, offsetZ = origin[1] - cameraX, origin[2] - cameraY, origin[3] - cameraZ
	local alignment = direction[1] * rayX + direction[2] * rayY + direction[3] * rayZ
	local offsetOnLine = direction[1] * offsetX + direction[2] * offsetY + direction[3] * offsetZ
	local offsetOnRay = rayX * offsetX + rayY * offsetY + rayZ * offsetZ
	local divisor = 1 - alignment * alignment
	if divisor < 0.001 then
		return nil
	end
	return (alignment * offsetOnRay - offsetOnLine) / divisor
end

-- The angle on a ring that the cursor points at, in degrees. Nil when looking at the ring from the side.
local function getAngleOnRing(origin, ring, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, rayX, rayY, rayZ = getCursorRay(cursorX, cursorY)
	local axis, u, v = ring[1], ring[2], ring[3]
	local slope = axis[1] * rayX + axis[2] * rayY + axis[3] * rayZ
	if math.abs(slope) < 0.05 then
		return nil
	end
	local offsetX, offsetY, offsetZ = cameraX - origin[1], cameraY - origin[2], cameraZ - origin[3]
	local distance = -(axis[1] * offsetX + axis[2] * offsetY + axis[3] * offsetZ) / slope
	local x, y, z = offsetX + rayX * distance, offsetY + rayY * distance, offsetZ + rayZ * distance
	return math.deg(math.atan2(v[1] * x + v[2] * y + v[3] * z, u[1] * x + u[2] * y + u[3] * z))
end

-- DRAGGING

local function startMoving(axisIndex, cursorX, cursorY)
	local origin, direction = { getMiddle(editor.state) }, getGateAxes()[axisIndex]
	local grabbedAt = getPositionOnLine(origin, direction, cursorX, cursorY)
	if not grabbedAt then
		return
	end

	local gate, field = editor.gate, AXES[axisIndex].moveField
	local startX, startY, startZ, startValue = gate.x, gate.y, gate.z, gate[field]
	editor.drag = { axis = axisIndex, update = function(x, y)
		local position = getPositionOnLine(origin, direction, x, y)
		if not position then
			return
		end
		local distance = position - grabbedAt
		if editor.state == "closed" then
			gate.x, gate.y, gate.z = startX + direction[1] * distance, startY + direction[2] * distance, startZ + direction[3] * distance
		else
			gate[field] = startValue + distance
			editor.presetName = nil
		end
		onGateMoved()
	end }
end

local function startTurning(axisIndex, cursorX, cursorY)
	local origin, ring = { getPlacement(editor.state) }, { getRingDirections(axisIndex) }
	local last = getAngleOnRing(origin, ring, cursorX, cursorY)
	if not last then
		return
	end

	local field = AXES[axisIndex][editor.state .. "Turn"]
	local startValue, turned = editor.gate[field], 0
	editor.drag = { axis = axisIndex, update = function(x, y)
		local angle = getAngleOnRing(origin, ring, x, y)
		if not angle then
			return
		end
		turned = turned + Gates.getTurn(last, angle)
		last = angle
		setTurn(field, round(startValue + turned, isShiftHeld() and BIG_TURN_STEP or 0.1))
		if editor.state == "open" then
			editor.presetName = nil
		end
		onGateMoved()
	end }
end

local function startResizing(zone, built, cursorX, cursorY)
	local origin, direction = { built.middleX, built.middleY, built.handle[3] }, { built.direction[1], built.direction[2], 0 }
	local grabbedAt = getPositionOnLine(origin, direction, cursorX, cursorY)
	if not grabbedAt then
		return
	end

	local startValue = editor.gate[zone.field]
	editor.drag = { zone = zone, update = function(x, y)
		local position = getPositionOnLine(origin, direction, x, y)
		if not position then
			return
		end
		-- Not below one metre here, because a zone without an edge could not be dragged back.
		editor.gate[zone.field] = math.max(1, Gates.clamp(zone.field, round(startValue + position - grabbedAt, 1)))
		markChanged()
		for _, slider in ipairs(SLIDERS) do
			if slider.field == zone.field then
				refreshSlider(slider)
			end
		end
	end }
end

local function updateDrag(cursorX, cursorY)
	local drag = editor.drag
	if cursorX ~= drag.cursorX or cursorY ~= drag.cursorY then
		drag.cursorX, drag.cursorY = cursorX, cursorY
		drag.update(cursorX, cursorY)
	end
end

-- DRAWING ON THE SCREEN

local function drawText(text, x, y, color, alignX)
	dxDrawText(text, x + 1, y + 1, x + 1, y + 1, tocolor(0, 0, 0), 1, "default-bold", alignX)
	dxDrawText(text, x, y, x, y, color, 1, "default-bold", alignX)
end

local function drawAxes(cursorX, cursorY)
	local active = editor.drag and editor.drag.axis
	if not editor.drag and cursorX and not isOverWindow(cursorX, cursorY) then
		active = getAxisUnderCursor(cursorX, cursorY)
	end
	for index, axis in ipairs(AXES) do
		local color = index == active and tocolor(255, 255, 120) or tocolor(unpack(axis.color))
		local width = index == active and 5 or 3
		if editor.tool == "move" then
			local startX, startY, endX, endY = getArrow(index)
			if startX then
				dxDrawLine(startX, startY, endX, endY, color, width)
				dxDrawRectangle(endX - 5, endY - 5, 10, 10, color)
				drawText(axis.tip, endX + 9, endY - 7, color, "left")
			end
		else
			local points = getRingPoints(index)
			for step = 1, 36 do
				local from, to = points[step - 1], points[step]
				if from and to then
					dxDrawLine(from[1], from[2], to[1], to[2], color, width)
				end
			end
		end
	end
end

local function drawZoneHandles()
	for _, zone in ipairs(ZONES) do
		local built = editor.zones and editor.zones[zone.field]
		if built then
			local x, y = getScreenPoint(built.handle[1], built.handle[2], built.handle[3])
			if x then
				local isActive = editor.drag and editor.drag.zone == zone
				dxDrawRectangle(x - 7, y - 7, 14, 14, tocolor(0, 0, 0, 220))
				dxDrawRectangle(x - 6, y - 6, 12, 12, isActive and tocolor(255, 255, 120) or tocolor(255, 60, 60))
				drawText(zone.label .. ": " .. formatRange(editor.gate[zone.field]), x + 12, y - 7, tocolor(255, 255, 255), "left")
			end
		end
	end
end

-- A line between two points in the world, drawn on the screen so that nothing in the world can hide it.
local function drawVisibleLine(from, to, color, width)
	local cameraX, cameraY, cameraZ, lookX, lookY, lookZ = getCameraMatrix()
	lookX, lookY, lookZ = lookX - cameraX, lookY - cameraY, lookZ - cameraZ
	local length = math.sqrt(lookX * lookX + lookY * lookY + lookZ * lookZ)
	local function getDepth(point)
		return ((point[1] - cameraX) * lookX + (point[2] - cameraY) * lookY + (point[3] - cameraZ) * lookZ) / length
	end

	-- What is behind the camera has no place on the screen, so the line is cut off just in front of it.
	local nearest = 0.3
	local fromDepth, toDepth = getDepth(from), getDepth(to)
	if fromDepth < nearest and toDepth < nearest then
		return
	end
	local function cut(point, other, depth, otherDepth)
		if depth >= nearest then
			return point[1], point[2], point[3]
		end
		local part = (nearest - depth) / (otherDepth - depth)
		return point[1] + (other[1] - point[1]) * part, point[2] + (other[2] - point[2]) * part, point[3] + (other[3] - point[3]) * part
	end

	-- The ends may be far off the screen while the middle is on it.
	local x, y, z = cut(from, to, fromDepth, toDepth)
	local fromX, fromY = getScreenFromWorldPosition(x, y, z, 20000, false)
	x, y, z = cut(to, from, toDepth, fromDepth)
	local toX, toY = getScreenFromWorldPosition(x, y, z, 20000, false)
	if fromX and toX then
		dxDrawLine(fromX, fromY, toX, toY, color, width)
	end
end

-- The corners of the gate on its way from closed (0) to open (1).
local function getCorners(progress)
	local closed, open, now = { getPlacement("closed") }, { getPlacement("open") }, {}
	for index = 1, 6 do
		now[index] = closed[index] + (open[index] - closed[index]) * progress
	end
	local matrix = Gates.getMatrix(unpack(now))
	local minX, minY, minZ, maxX, maxY, maxZ = getBox()
	local corners = {}
	for corner = 0, 7 do
		corners[corner] = { Gates.toWorld(matrix,
			corner % 2 == 0 and minX or maxX,
			math.floor(corner / 2) % 2 == 0 and minY or maxY,
			corner < 4 and minZ or maxZ) }
	end
	return corners
end

local function drawOutline(corners, color, width)
	for _, edge in ipairs(BOX_EDGES) do
		drawVisibleLine(corners[edge[1]], corners[edge[2]], color, width)
	end
end

local function fillBox(corners, color)
	local points = {}
	for corner = 0, 7 do
		local x, y = getScreenPoint(unpack(corners[corner]))
		if not x then
			return
		end
		points[corner] = { x, y, color }
	end
	for _, side in ipairs(BOX_SIDES) do
		dxDrawPrimitive("trianglestrip", false, points[side[1]], points[side[2]], points[side[3]], points[side[4]])
	end
end

local function drawGates()
	local open = getCorners(1)
	fillBox(open, tocolor(70, 230, 110, 28))
	drawOutline(getCorners(0), tocolor(255, 255, 255, 110), 1)
	drawOutline(open, tocolor(70, 230, 110, 230), 2)

	local progress = math.min(1, getTickCount() % (PREVIEW_TIME + PREVIEW_PAUSE) / PREVIEW_TIME)
	drawOutline(getCorners(progress), tocolor(255, 255, 120, 170), 1)
	drawVisibleLine({ getMiddle("closed") }, { getMiddle("open") }, tocolor(255, 255, 120, 170), 2)
end

-- The names above both gates. A click on one selects it.
local function getTag(state)
	local x, y, z = getMiddle(state)
	local lowest, highest = getExtents()
	local tagX, tagY = getScreenPoint(x, y, z + (highest[3] - lowest[3]) / 2 + 0.3)
	if tagX then
		return tagX - 32, tagY - 22 - (state == "open" and 22 or 0), 64, 20
	end
end

local function drawTags()
	for _, state in ipairs(STATES) do
		local x, y, width, height = getTag(state)
		if x then
			local isActive = state == editor.state
			dxDrawRectangle(x, y, width, height, isActive and tocolor(35, 95, 190, 235) or tocolor(0, 0, 0, 170))
			drawText(STATE_LABELS[state], x + width / 2, y + 3, state == "open" and tocolor(70, 230, 110) or tocolor(255, 255, 255), "center")
		end
	end
end

local closeEditor

local function updateEditor()
	local gate = editor.gate
	if getElementDimension(localPlayer) ~= gate.dimension or getElementInterior(localPlayer) ~= gate.interior then
		closeEditor()
		return
	end

	-- The buttons are checked here, because no event tells us about a button released above a window.
	local cursorX, cursorY = getCursor()
	if not getKeyState("mouse1") then
		editor.drag = nil
	end
	if not getKeyState("mouse2") then
		editor.turning = nil
	end

	if cursorX and editor.drag then
		updateDrag(cursorX, cursorY)
	elseif cursorX and editor.turning then
		local camera, last = editor.camera, editor.turning
		camera.yaw = camera.yaw - (cursorX - last.x) * 0.3
		camera.pitch = math.max(-10, math.min(88, camera.pitch + (cursorY - last.y) * 0.3))
		last.x, last.y = cursorX, cursorY
	end

	if not editor.test then
		drawGates()
		drawAxes(cursorX, cursorY)
		drawZoneHandles()
		drawTags()
	end
	drawText("Drag an arrow, a ring or a red square  |  Click Closed or Open to switch",
		screenWidth / 2, screenHeight - 78, tocolor(255, 255, 255), "center")
	drawText("Camera:  W A S D: move  |  Q / E: down / up  |  Shift: faster  |  Home: back to the gate  |  Hold right mouse: turn  |  Wheel: zoom",
		screenWidth / 2, screenHeight - 60, tocolor(255, 255, 255), "center")
end

local function onWorldClick(button, state)
	local cursorX, cursorY = getCursor()
	if state ~= "down" or not cursorX or isOverWindow(cursorX, cursorY) then
		return
	end
	stopTyping()

	if button == "right" then
		editor.turning = { x = cursorX, y = cursorY }
	elseif button == "left" and not editor.test then
		for _, name in ipairs(STATES) do
			local x, y, width, height = getTag(name)
			if x and cursorX >= x and cursorX <= x + width and cursorY >= y and cursorY <= y + height then
				setState(name)
				return
			end
		end

		local zone, built = getZoneUnderCursor(cursorX, cursorY)
		local axis = getAxisUnderCursor(cursorX, cursorY)
		if zone then
			startResizing(zone, built, cursorX, cursorY)
		elseif axis and editor.tool == "move" then
			startMoving(axis, cursorX, cursorY)
		elseif axis then
			startTurning(axis, cursorX, cursorY)
		end
		if editor.drag then
			-- A click alone changes nothing.
			editor.drag.cursorX, editor.drag.cursorY = cursorX, cursorY
		end
	end
end

local function onWheel(key)
	local cursorX, cursorY = getCursor()
	if cursorX and not isOverWindow(cursorX, cursorY) then
		local factor = key == "mouse_wheel_up" and 0.88 or 1 / 0.88
		editor.camera.distance = math.max(2, math.min(120, editor.camera.distance * factor))
	end
end

-- PANEL INPUT

-- The gate the way the server wants it.
local function describeGate()
	local gate = editor.gate
	return {
		id = gate.id or false,
		model = gate.model,
		interior = gate.interior,
		dimension = gate.dimension,
		closed = { getPlacement("closed") },
		open = { getPlacement("open") },
		type = gate.type,
		code = gate.code,
		footRange = gate.footRange,
		carRange = gate.carRange,
		openingTime = gate.openingTime,
		closeAfter = gate.closeAfter,
		sound = gate.sound,
		note = gate.note,
	}
end

local function save()
	local codeLabel = Gates.TYPES[editor.gate.type].code
	if codeLabel and editor.gate.code == "" then
		outputChatBox("Fill in the " .. codeLabel .. " first, or let everyone open the gate.", 255, 0, 0)
		return
	end
	editor.saving = true
	refreshButtons()
	triggerServerEvent("gates:save", resourceRoot, describeGate())
end

local function setRow(index, value)
	local field = ROWS[editor.state][editor.tool][index][1]
	if editor.tool == "turn" then
		setTurn(field, value)
	else
		editor.gate[field] = value
	end
	if editor.state == "open" then
		editor.presetName = nil
	end
end

local function onPanelClick(button)
	if button ~= "left" then
		return
	end

	local gui = editor.gui
	if source == gui.chooseModel then
		toggleGateModelList()
	elseif gui.stateOf[source] then
		setState(gui.stateOf[source])
	elseif gui.toolOf[source] then
		setTool(gui.toolOf[source])
	elseif gui.presetOf[source] then
		usePreset(gui.presetOf[source])
	elseif gui.stepOf[source] then
		local step = gui.stepOf[source]
		local small, big = MOVE_STEP, BIG_MOVE_STEP
		if editor.tool == "turn" then
			small, big = TURN_STEP, BIG_TURN_STEP
		end
		local field = ROWS[editor.state][editor.tool][step.row][1]
		setRow(step.row, editor.gate[field] + step.direction * (isShiftHeld() and big or small))
		onGateMoved()
	elseif source == gui.test then
		if editor.test then
			stopTest()
			refreshButtons()
		else
			startTest()
		end
	elseif source == gui.save then
		save()
	elseif source == gui.close then
		if editor.changed and not editor.confirmClose then
			editor.confirmClose = true
			refreshButtons()
		else
			closeEditor()
		end
	end
end

local function onTextChanged()
	local gui = editor.gui
	local text = guiGetText(source)
	if text == gui.shown[source] then
		return
	end

	if gui.rowOf[source] then
		local value = tonumber(text)
		if value and math.abs(value) < 100000 then
			gui.shown[source] = text
			setRow(gui.rowOf[source], value)
			markChanged()
			placeObjects()
		end
	elseif gui.textFieldOf[source] then
		gui.shown[source] = text
		editor.gate[gui.textFieldOf[source]] = text
		markChanged()
	end
end

local function onSliderMoved()
	local gui = editor.gui
	local slider = gui.sliderOf[source]
	local position = slider and guiScrollBarGetScrollPosition(source)
	if slider and gui.shown[source] and position ~= gui.shown[source] then
		gui.shown[source] = position
		local value = round(slider.min + position / 100 * (slider.max - slider.min), slider.step)
		editor.gate[slider.field] = Gates.clamp(slider.field, value)
		setText(gui.sliderLabels[slider.field], slider.label .. ": " .. slider.text(editor.gate[slider.field]))
		markChanged()
	end
end

local function onComboChosen()
	local gui = editor.gui
	local index = guiComboBoxGetSelected(source) + 1
	if source == gui.type and Gates.TYPES[index] and index ~= editor.gate.type then
		editor.gate.type = index
		refreshCode()
		markChanged()
	elseif source == gui.sound and Gates.SOUNDS[index] and Gates.SOUNDS[index] ~= editor.gate.sound then
		editor.gate.sound = Gates.SOUNDS[index]
		markChanged()
	end
end

local function createPanel(title)
	local gui = {
		shown = {}, states = {}, stateOf = {}, tools = {}, toolOf = {}, presetOf = {}, rowLabels = {}, rowEdits = {}, rowOf = {}, stepOf = {},
		sliders = {}, sliderLabels = {}, sliderOf = {}, textFieldOf = {},
	}
	local window = guiCreateWindow(screenWidth - WINDOW_WIDTH - 20, math.max(0, (screenHeight - WINDOW_HEIGHT) / 2), WINDOW_WIDTH, WINDOW_HEIGHT, title, false)
	guiWindowSetSizable(window, false)
	gui.window = window

	gui.modelLabel = guiCreateLabel(10, 30, 190, 20, "", false, window)
	gui.chooseModel = guiCreateButton(204, 26, 86, 24, "Choose...", false, window)

	for index, state in ipairs(STATES) do
		local button = guiCreateButton(10 + (index - 1) * 142, 58, 138, 28, STATE_LABELS[state] .. " position", false, window)
		gui.states[state], gui.stateOf[button] = button, state
	end
	for index, tool in ipairs({ "move", "turn" }) do
		local button = guiCreateButton(10 + (index - 1) * 142, 89, 138, 24, TOOL_LABELS[tool], false, window)
		gui.tools[tool], gui.toolOf[button] = button, tool
	end

	guiCreateLabel(10, 121, 44, 20, "Opens:", false, window)
	for index, name in ipairs(PRESETS) do
		local button = guiCreateButton(56 + (index - 1) * 47, 117, 46, 24, name, false, window)
		gui.presetOf[button] = name
	end

	for row = 1, 3 do
		local y = 147 + (row - 1) * 27
		gui.rowLabels[row] = guiCreateLabel(10, y + 4, 90, 20, "", false, window)
		gui.stepOf[guiCreateButton(102, y, 30, 24, "-", false, window)] = { row = row, direction = -1 }
		local edit = guiCreateEdit(136, y, 120, 24, "", false, window)
		gui.stepOf[guiCreateButton(260, y, 30, 24, "+", false, window)] = { row = row, direction = 1 }
		gui.rowEdits[row], gui.rowOf[edit] = edit, row
	end

	for index, slider in ipairs(SLIDERS) do
		local y = 288 + (index - 1) * 25
		gui.sliderLabels[slider.field] = guiCreateLabel(10, y + 2, 130, 20, slider.label, false, window)
		local bar = guiCreateScrollBar(142, y, 148, 20, true, false, window)
		gui.sliders[slider.field], gui.sliderOf[bar] = bar, slider
	end

	guiCreateLabel(10, 418, 90, 20, "Description", false, window)
	gui.note = guiCreateEdit(102, 414, 188, 24, "", false, window)
	gui.textFieldOf[gui.note] = "note"
	gui.codeLabel = guiCreateLabel(10, 263, 90, 20, "", false, window)
	gui.code = guiCreateEdit(102, 259, 188, 24, "", false, window)
	gui.textFieldOf[gui.code] = "code"

	gui.test = guiCreateButton(10, 446, 90, 28, "Test", false, window)
	gui.save = guiCreateButton(105, 446, 90, 28, "Save", false, window)
	gui.close = guiCreateButton(200, 446, 90, 28, "Close", false, window)

	-- Last, so that their open lists are drawn over the rest.
	guiCreateLabel(10, 392, 90, 20, "Sound", false, window)
	gui.sound = guiCreateComboBox(102, 388, 188, 85, "", false, window)
	for _, sound in ipairs(Gates.SOUNDS) do
		guiComboBoxAddItem(gui.sound, sound)
	end
	guiCreateLabel(10, 236, 90, 20, "Opens for", false, window)
	gui.type = guiCreateComboBox(102, 232, 188, 215, "", false, window)
	for index, gateType in ipairs(Gates.TYPES) do
		guiComboBoxAddItem(gui.type, "(" .. index .. ") " .. gateType.label)
	end
	return gui
end

local function fillPanel()
	local gui, gate = editor.gui, editor.gate
	refreshModel()
	refreshMode()
	for _, slider in ipairs(SLIDERS) do
		refreshSlider(slider)
	end
	guiComboBoxSetSelected(gui.type, gate.type - 1)
	for index, sound in ipairs(Gates.SOUNDS) do
		if sound == gate.sound then
			guiComboBoxSetSelected(gui.sound, index - 1)
		end
	end
	showText(gui.code, gate.code)
	showText(gui.note, gate.note)
	refreshCode()
	refreshButtons()
end

-- OPENING AND CLOSING

local function setRealGateHidden(isHidden)
	if isElement(editor.realGate) then
		setElementAlpha(editor.realGate, isHidden and 0 or 255)
		setElementCollisionsEnabled(editor.realGate, not isHidden)
	end
end

closeEditor = function()
	if not editor then
		return
	end
	removeEventHandler("onClientPreRender", root, updateCamera)
	removeEventHandler("onClientRender", root, updateEditor)
	removeEventHandler("onClientClick", root, onWorldClick)
	unbindKey("mouse_wheel_up", "down", onWheel)
	unbindKey("mouse_wheel_down", "down", onWheel)
	for key in pairs(CAMERA_KEYS) do
		unbindKey(key, "down", onCameraKey)
	end
	unbindKey(CAMERA_BACK_KEY, "down", onCameraKey)

	stopTest()
	closeGateModelList()
	setRealGateHidden(false)
	for _, object in pairs(editor.objects) do
		destroyElement(object)
	end
	destroyElement(editor.gui.window)
	editor = nil

	guiSetInputMode("allow_binds")
	showCursor(false)
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

-- A new gate starts in front of the player, square to where they are looking.
local function getNewGate()
	local x, y, z = getElementPosition(localPlayer)
	local _, _, heading = getElementRotation(localPlayer)
	local angle = math.rad(heading)
	return {
		model = NEW_GATE_MODEL,
		interior = getElementInterior(localPlayer),
		dimension = getElementDimension(localPlayer),
		x = x - math.sin(angle) * NEW_GATE_DISTANCE, y = y + math.cos(angle) * NEW_GATE_DISTANCE, z = z,
		rx = 0, ry = 0, rz = Gates.getTurn(0, heading),
		side = 0, front = 0, up = 0, turnX = 0, turnY = 0, turnZ = 0,
		type = 1, code = "", sound = "none", note = "",
		footRange = Gates.DEFAULT_FOOT_RANGE, carRange = Gates.DEFAULT_CAR_RANGE,
		openingTime = 3.5, closeAfter = 0,
	}
end

-- The gate from the server, with the open position compared to the closed one.
local function readGate(data)
	local gate = {}
	for _, field in ipairs({ "id", "model", "interior", "dimension", "type", "code", "sound", "note", "footRange", "carRange", "openingTime", "closeAfter" }) do
		gate[field] = data[field]
	end
	local closed, open = data.closed, data.open
	gate.x, gate.y, gate.z, gate.rx, gate.ry, gate.rz = unpack(closed)

	local axes = Gates.getMatrix(0, 0, 0, 0, 0, gate.rz)
	local offset = { open[1] - closed[1], open[2] - closed[2], open[3] - closed[3] }
	for index, axis in ipairs(AXES) do
		local direction = axes[index]
		gate[axis.moveField] = direction[1] * offset[1] + direction[2] * offset[2] + direction[3] * offset[3]
	end
	gate.turnX = Gates.getTurn(closed[4], open[4])
	gate.turnY = Gates.getTurn(closed[5], open[5])
	gate.turnZ = Gates.getTurn(closed[6], open[6])
	return gate
end

local function isNearPlayer(gate)
	local x, y, z = getElementPosition(localPlayer)
	return gate.interior == getElementInterior(localPlayer) and gate.dimension == getElementDimension(localPlayer)
		and getDistanceBetweenPoints3D(x, y, z, gate.x, gate.y, gate.z) <= COPY_DISTANCE
end

local function putOnGround()
	local gate = editor.gate
	local lowest = getExtents()
	gate.z = getGround(gate.x, gate.y, gate.z - PLAYER_HEIGHT) - lowest[3]
end

-- Moves a copy off the original, so that the two stand in line.
local function putNextToOriginal()
	local gate = editor.gate
	local lowest, highest = getExtents()
	local width, depth = highest[1] - lowest[1], highest[2] - lowest[2]
	if width >= depth then
		depth = 0
	else
		width = 0
	end
	gate.x, gate.y, gate.z = Gates.toWorld(getGateAxes(), width, depth, 0)
end

local function findRealGate(id)
	for _, object in ipairs(getElementsByType("object", resourceRoot)) do
		if id and tonumber(getElementData(object, "gate:id")) == id then
			return object
		end
	end
end

addEvent("gates:openEditor", true)
addEventHandler("gates:openEditor", resourceRoot, function(data)
	if editor then
		outputChatBox("The gate editor is already open.", 255, 0, 0)
		return
	end
	closeGateList()
	if getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		return
	end

	local gate = data and readGate(data) or getNewGate()
	local isCopy = data and data.copyOf
	local isNextToOriginal = isCopy and isNearPlayer(gate)
	if isCopy and not isNextToOriginal then
		local spot = getNewGate()
		for _, field in ipairs({ "interior", "dimension", "x", "y", "z", "rz" }) do
			gate[field] = spot[field]
		end
	end

	local objects = {}
	for _, state in ipairs(STATES) do
		local object = createObject(gate.model, gate.x, gate.y, gate.z)
		if not object then
			outputChatBox("The gate has a model that does not exist: " .. gate.model .. ".", 255, 0, 0)
			for _, other in pairs(objects) do
				destroyElement(other)
			end
			return
		end
		setElementInterior(object, gate.interior)
		setElementDimension(object, gate.dimension)
		setElementCollisionsEnabled(object, false)
		setObjectBreakable(object, false)
		objects[state] = object
	end

	editor = {
		gate = gate, objects = objects, realGate = findRealGate(gate.id),
		state = "closed", tool = "move", changed = false,
	}
	setRealGateHidden(true)
	editor.gui = createPanel(gate.id and "Gate #" .. gate.id or isCopy and "Copy of gate #" .. isCopy or "New gate")

	if isNextToOriginal then
		putNextToOriginal()
	elseif not gate.id then
		putOnGround()
	end
	if isCopy then
		markChanged() -- it can be saved right away
	elseif not data then
		usePreset("Slide")
		setState("closed")
	end
	fillPanel()
	placeObjects()

	local lowest, highest = getExtents()
	editor.camera = {
		yaw = gate.rz + 150, pitch = 25, distance = math.max(12, (highest[1] - lowest[1]) * 2),
		focus = { getMiddle("closed") },
		pressed = {},
	}

	showCursor(true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)

	addEventHandler("onClientGUIClick", editor.gui.window, onPanelClick)
	addEventHandler("onClientGUIChanged", editor.gui.window, onTextChanged)
	addEventHandler("onClientGUIScroll", editor.gui.window, onSliderMoved)
	addEventHandler("onClientGUIComboBoxAccepted", editor.gui.window, onComboChosen)
	addEventHandler("onClientPreRender", root, updateCamera)
	addEventHandler("onClientRender", root, updateEditor)
	addEventHandler("onClientClick", root, onWorldClick)
	bindKey("mouse_wheel_up", "down", onWheel)
	bindKey("mouse_wheel_down", "down", onWheel)
	for key in pairs(CAMERA_KEYS) do
		bindKey(key, "down", onCameraKey)
	end
	bindKey(CAMERA_BACK_KEY, "down", onCameraKey)
end)

addEvent("gates:saveResult", true)
addEventHandler("gates:saveResult", resourceRoot, function(isSaved)
	if editor and editor.saving then
		if isSaved then
			closeEditor()
		else
			editor.saving = false
			refreshButtons()
		end
	end
end)

addEventHandler("onClientPlayerWasted", localPlayer, function()
	closeEditor()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	closeEditor()
end)
