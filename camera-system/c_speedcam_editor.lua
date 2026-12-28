--[[
	The 3D editor for speedcams: a panel, a free camera, and handles to drag. The blue handles are for the pole with the
	CCTV, the orange ones for the area where speed is measured, which is drawn on the ground.

	A speedcam that already exists is hidden for the editing player only, who sees a copy instead. Nobody else notices
	anything until it is saved.
]]

local WINDOW_WIDTH, WINDOW_HEIGHT = 300, 392
local ROW_COUNT = 5

local TURN_STEP, BIG_TURN_STEP = 1, 15 -- degrees per click on - and +, and with Shift held
local PICK_DISTANCE = 12 -- pixels
local MAX_REACH = 150 -- metres from the player, because the ground isn't loaded further away

-- A new speedcam
local NEW_LENGTH, NEW_WIDTH, NEW_POLE_HEIGHT = 24, 12, 4.2

local CAMERA_SPEED = 0.6 -- how much of its distance the camera moves per second. Shift makes it 3 times faster.
local MIN_CAMERA_SPEED = 4
local MIN_CAMERA_DISTANCE, MAX_CAMERA_DISTANCE = 4, 200
local FIELD_OF_VIEW = 70 -- of the CCTV

-- The area on the ground
local AREA_CORNERS = 40 -- around its edge
local AREA_RING_WIDTH, AREA_MAX_RINGS = 3, 10
local WALL_HEIGHT = 0.8
local BELOW_AREA, ABOVE_AREA = 2, 5 -- metres below the lowest and above the highest ground that still count
local MAX_GROUND_RISE, MAX_GROUND_DROP = 2.5, 6 -- between a point of the ground and the next one

local BLUE, ORANGE, YELLOW = { 80, 190, 255 }, { 255, 165, 40 }, { 255, 255, 120 }

local CAMERA_KEYS = { -- forward, to the right, and up
	w = { 1, 0, 0 },
	s = { -1, 0, 0 },
	d = { 0, 1, 0 },
	a = { 0, -1, 0 },
	e = { 0, 0, 1 },
	q = { 0, 0, -1 },
}
local CAMERA_BACK_KEY = "home"

local screenWidth, screenHeight = guiGetScreenSize()

local editor = nil -- everything about the open editor
local closeEditor

-- SMALL HELPERS

local function round(value, step)
	return math.floor(value / step + 0.5) * step
end

local function limitTo(value, lowest, highest)
	return math.max(lowest, math.min(highest, value))
end

local function getShortAngle(angle)
	angle = (angle + 180) % 360 - 180
	return angle == -180 and 180 or angle
end

local function isShiftHeld()
	return getKeyState("lshift") or getKeyState("rshift")
end

local function copy(source)
	local result = {}
	for key, value in pairs(source) do
		result[key] = value
	end
	return result
end

-- The heading as a direction, to its front and to its right.
local function getDirections(rz)
	local sin, cos = math.sin(math.rad(rz)), math.cos(math.rad(rz))
	return -sin, cos, cos, sin
end

-- THE GROUND

-- What a line through the world hits first, not counting vehicles and people: its position and how much it faces up.
local function findSurface(startX, startY, startZ, endX, endY, endZ)
	local isHit, x, y, z, _, _, _, faceZ = processLineOfSight(startX, startY, startZ, endX, endY, endZ, true, false, false, true, false)
	if isHit then
		return x, y, z, faceZ
	end
end

-- The ground at a point, close to the height of the ground next to it. Looking from higher up would find bridges.
local function getGround(x, y, nearby)
	local _, _, z = findSurface(x, y, nearby + MAX_GROUND_RISE, x, y, nearby - MAX_GROUND_DROP)
	return z or nearby
end

-- THE AREA

-- The edge as a list of points, seen from the middle. The first and the last one are the same.
local function getOutline(area)
	local points = {}
	if area.shape == "circle" then
		for corner = 0, AREA_CORNERS do
			local angle = math.rad(corner * 360 / AREA_CORNERS)
			points[corner] = { math.cos(angle) * area.length / 2, math.sin(angle) * area.length / 2 }
		end
		return points
	end

	local corners, perSide = Speedcam.getCorners(area), AREA_CORNERS / 4
	for corner = 0, AREA_CORNERS do
		local side = math.floor(corner / perSide) % 4
		local from, to = corners[side + 1], corners[(side + 1) % 4 + 1]
		local part = corner % perSide / perSide
		points[corner] = { from[1] + (to[1] - from[1]) * part - area.x, from[2] + (to[2] - from[2]) * part - area.y }
	end
	return points
end

-- Follows the ground from the middle to the edge, for drawing it and to know its lowest and highest ground.
local function buildArea()
	local area = editor.area
	local outline = getOutline(area)
	local rings = limitTo(math.ceil(math.max(area.length, area.width) / 2 / AREA_RING_WIDTH), 1, AREA_MAX_RINGS)
	local base = getGround(area.x, area.y, area.z)
	local lowest, highest = base, base
	local color = tocolor(ORANGE[1], ORANGE[2], ORANGE[3], 70)

	local strips, previous = {}, nil
	for ring = 0, rings do
		local points = {}
		for corner = 0, AREA_CORNERS do
			local x, y = area.x + outline[corner][1] * ring / rings, area.y + outline[corner][2] * ring / rings
			local z = ring == 0 and base or getGround(x, y, previous[corner][3])
			lowest, highest = math.min(lowest, z), math.max(highest, z)
			points[corner] = { x, y, z + 0.08, color }
		end
		if previous then
			local strip = {}
			for corner = 0, AREA_CORNERS do
				table.insert(strip, previous[corner])
				table.insert(strip, points[corner])
			end
			table.insert(strips, strip)
		end
		previous = points
	end

	-- A low wall around it, to see the edge from any angle.
	local wall = {}
	for corner = 0, AREA_CORNERS do
		local point = previous[corner]
		table.insert(wall, { point[1], point[2], point[3], tocolor(ORANGE[1], ORANGE[2], ORANGE[3], 150) })
		table.insert(wall, { point[1], point[2], point[3] + WALL_HEIGHT, tocolor(ORANGE[1], ORANGE[2], ORANGE[3], 0) })
	end
	table.insert(strips, wall)

	editor.built = { at = getTickCount(), strips = strips, edge = previous }
	area.floor, area.ceiling = lowest - BELOW_AREA, highest + ABOVE_AREA
end

local function drawArea()
	-- Again every second, because the ground may still have been loading.
	local built = editor.built
	if not built or getTickCount() - built.at > (editor.areaOutdated and 40 or 1000) then
		editor.areaOutdated = false
		buildArea()
		built = editor.built
	end
	for _, strip in ipairs(built.strips) do
		dxDrawPrimitive3D("trianglestrip", false, unpack(strip))
	end
	for corner = 1, AREA_CORNERS do
		local from, to = built.edge[corner - 1], built.edge[corner]
		dxDrawLine3D(from[1], from[2], from[3], to[1], to[2], to[3], tocolor(ORANGE[1], ORANGE[2], ORANGE[3], 230), 3)
	end
end

-- THE POLE

local function placeObjects()
	local pole, objects = editor.pole, editor.objects
	local x, y, z, scale = Speedcam.getPolePlace(pole)
	setElementPosition(objects.pole, x, y, z)
	setElementRotation(objects.pole, 0, 0, pole.rz)
	setObjectScale(objects.pole, 1, 1, scale)
	setElementPosition(objects.cctv, Speedcam.getCctvPlace(pole))
	setElementRotation(objects.cctv, 0, 0, pole.rz)
end

-- PANEL

local function setText(element, text)
	if guiGetText(element) ~= text then
		guiSetText(element, text)
	end
end

local function setMetres(target, key, lowest, highest)
	return function(value)
		editor[target][key] = lowest and limitTo(value, lowest, highest) or value
	end
end

-- Moving something with the numbers also puts it on the ground there.
local function setPlace(target, key)
	return function(value)
		local thing = editor[target]
		thing[key] = value
		thing.z = getGround(thing.x, thing.y, thing.z)
	end
end

local function setPoleTurn(value)
	editor.pole.rz = getShortAngle(value)
	editor.isAiming = false
end

local function setAreaTurn(value)
	editor.area.rz = getShortAngle(value)
end

local function setDiameter(radius)
	local diameter = limitTo(radius * 2, Speedcam.MIN_SIZE, Speedcam.MAX_SIZE)
	editor.area.length, editor.area.width = diameter, diameter
end

local MIN_SIZE, MAX_SIZE = Speedcam.MIN_SIZE, Speedcam.MAX_SIZE

-- The rows of the panel: the number, its name, the steps of - and + (without and with Shift), and how to change it.
local ROWS = {
	pole = {
		{ "x", "X", 0.1, 1, setPlace("pole", "x") },
		{ "y", "Y", 0.1, 1, setPlace("pole", "y") },
		{ "z", "Z (ground)", 0.05, 0.5, setMetres("pole", "z") },
		{ "height", "CCTV height", 0.1, 1, setMetres("pole", "height", Speedcam.MIN_HEIGHT, Speedcam.MAX_HEIGHT) },
		{ "rz", "CCTV turn", TURN_STEP, BIG_TURN_STEP, setPoleTurn },
	},
	box = {
		{ "x", "X", 0.1, 1, setPlace("area", "x") },
		{ "y", "Y", 0.1, 1, setPlace("area", "y") },
		{ "length", "Length", 0.5, 5, setMetres("area", "length", MIN_SIZE, MAX_SIZE) },
		{ "width", "Width", 0.5, 5, setMetres("area", "width", MIN_SIZE, MAX_SIZE) },
		{ "rz", "Turn", TURN_STEP, BIG_TURN_STEP, setAreaTurn },
	},
	circle = {
		{ "x", "X", 0.1, 1, setPlace("area", "x") },
		{ "y", "Y", 0.1, 1, setPlace("area", "y") },
		{ "radius", "Radius", 0.5, 5, setDiameter },
	},
}

local function getRows()
	return ROWS[editor.part == "pole" and "pole" or editor.area.shape]
end

local function getValue(row)
	if row[1] == "radius" then
		return editor.area.length / 2
	end
	return editor[editor.part][row[1]]
end

local function refreshButtons()
	local gui = editor.gui
	local isPole = editor.part == "pole"
	guiSetEnabled(gui.save, editor.changed and not editor.saving)
	setText(gui.close, editor.confirmClose and "Discard?" or "Close")
	setText(gui.look, editor.isLooking and "Back to placing" or "See what the LSPD sees")
	for part, button in pairs(gui.parts) do
		guiSetProperty(button, "NormalTextColour", part == editor.part and "FF7CFC7C" or "FFFFFFFF")
	end
	guiSetVisible(gui.aim, isPole)
	guiSetEnabled(gui.aim, not editor.isAiming)
	setText(gui.aim, editor.isAiming and "Looks at the area" or "Look at the area")
	for shape, button in pairs(gui.shapes) do
		guiSetVisible(button, not isPole)
		guiSetProperty(button, "NormalTextColour", shape == editor.area.shape and "FF7CFC7C" or "FFFFFFFF")
	end
end

-- What was last written to a text box is remembered, to tell the user's input from our own updates.
local function showText(edit, text)
	editor.gui.shown[edit] = text
	setText(edit, text)
end

-- Not the text box the user is typing in
local function refreshRows(typedIn)
	local rows = getRows()
	for index, element in ipairs(editor.gui.rows) do
		local row = rows[index]
		for _, part in pairs(element) do
			guiSetVisible(part, row ~= nil)
		end
		if row then
			setText(element.label, row[2])
			if element.edit ~= typedIn then
				showText(element.edit, ("%.2f"):format(round(getValue(row), 0.01) + 0)) -- never -0.00
			end
		end
	end
end

local function onChanged(typedIn)
	editor.changed = true
	editor.confirmClose = false
	editor.areaOutdated = true
	if editor.isAiming then
		editor.pole.rz = Speedcam.getRotationTo(editor.pole, editor.area.x, editor.area.y)
	end
	placeObjects()
	refreshButtons()
	refreshRows(typedIn)
end

local function setPart(part)
	if editor.part ~= part then
		editor.part = part
		refreshButtons()
		refreshRows()
	end
end

-- CAMERA

-- Far enough to see the whole area and the pole
local function resetCamera()
	local camera, pole, area = editor.camera, editor.pole, editor.area
	local size = math.max(area.length, area.width, getDistanceBetweenPoints2D(pole.x, pole.y, area.x, area.y) * 1.5)
	camera.target = { area.x, area.y, area.z + 1 }
	camera.distance = limitTo(size * 1.6, 25, MAX_CAMERA_DISTANCE)
end

local function isCameraKeyHeld(key)
	local pressed = editor.camera.pressed
	if pressed[key] and not getKeyState(key) then
		pressed[key] = nil
	end
	return pressed[key]
end

local function moveCamera(seconds)
	local camera = editor.camera
	local forward, right, up = 0, 0, 0
	for key, direction in pairs(CAMERA_KEYS) do
		if isCameraKeyHeld(key) then
			forward, right, up = forward + direction[1], right + direction[2], up + direction[3]
		end
	end
	local length = math.sqrt(forward * forward + right * right + up * up)
	if length == 0 then
		return
	end

	local distance = math.max(MIN_CAMERA_SPEED, camera.distance * CAMERA_SPEED) * (isShiftHeld() and 3 or 1) * seconds / length
	local sin, cos = math.sin(math.rad(camera.yaw)), math.cos(math.rad(camera.yaw))
	local oldX, oldY, oldZ = unpack(camera.target)
	local x = oldX + (sin * forward - cos * right) * distance
	local y = oldY + (-cos * forward - sin * right) * distance
	local z = oldZ + up * distance
	local playerX, playerY, playerZ = getElementPosition(localPlayer)
	local newDistance = getDistanceBetweenPoints3D(x, y, z, playerX, playerY, playerZ)
	if newDistance <= MAX_REACH or newDistance < getDistanceBetweenPoints3D(oldX, oldY, oldZ, playerX, playerY, playerZ) then
		camera.target = { x, y, z }
	end
end

local function updateCamera(timeSlice)
	if editor.isLooking then
		local x, y, z, heading, pitch = Speedcam.getLens(editor.pole, editor.area)
		heading, pitch = math.rad(heading), math.rad(pitch)
		setCameraMatrix(x, y, z,
			x - math.sin(heading) * math.cos(pitch), y + math.cos(heading) * math.cos(pitch), z + math.sin(pitch),
			0, FIELD_OF_VIEW)
		return
	end

	local camera = editor.camera
	if not editor.drag then
		moveCamera(math.min(timeSlice, 100) / 1000)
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
end

-- Only pressing is bound, because that does nothing while the player is typing in the panel.
local function onCameraKey(key)
	if key == CAMERA_BACK_KEY then
		resetCamera()
	else
		editor.camera.pressed[key] = true
	end
end

-- THE MOUSE IN THE WORLD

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

local function getCursorRay(cursorX, cursorY)
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local x, y, z = getWorldFromScreenPosition(cursorX, cursorY, 50)
	x, y, z = x - cameraX, y - cameraY, z - cameraZ
	local length = math.sqrt(x * x + y * y + z * z)
	return cameraX, cameraY, cameraZ, x / length, y / length, z / length
end

local function isInReach(x, y)
	local playerX, playerY = getElementPosition(localPlayer)
	return getDistanceBetweenPoints2D(x, y, playerX, playerY) <= MAX_REACH
end

-- The ground under the cursor, or nil when that is a wall, the sky or too far away.
local function getGroundUnderCursor(cursorX, cursorY)
	local cameraX, cameraY, cameraZ, x, y, z = getCursorRay(cursorX, cursorY)
	local groundX, groundY, groundZ, faceZ = findSurface(cameraX, cameraY, cameraZ, cameraX + x * 500, cameraY + y * 500, cameraZ + z * 500)
	if groundX and faceZ > 0.5 and isInReach(groundX, groundY) then
		return groundX, groundY, groundZ
	end
end

-- Where the cursor points at a flat plane at a height, or nil when it points away from it.
local function getPointOnPlane(height, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, x, y, z = getCursorRay(cursorX, cursorY)
	local distance = math.abs(z) > 0.01 and (height - cameraZ) / z
	if distance and distance > 0 and distance < 500 then
		return cameraX + x * distance, cameraY + y * distance
	end
end

-- The height that the cursor points at on a vertical line, or nil when looking straight down.
local function getHeightOnLine(lineX, lineY, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, x, y, z = getCursorRay(cursorX, cursorY)
	local flat = x * x + y * y
	if flat > 0.001 then
		return cameraZ + z * ((lineX - cameraX) * x + (lineY - cameraY) * y) / flat
	end
end

-- HANDLES

--[[
	Each handle has the part it belongs to, a position, a text, and a function that starts dragging it. That function
	returns another one, which is called with the cursor while it moves, or nothing if it can't be dragged from there.
]]

-- Keeps the distance between the cursor and what is dragged, so that nothing jumps when it is grabbed.
local function dragOverGround(thing)
	return function(cursorX, cursorY)
		local startX, startY = getPointOnPlane(thing.z, cursorX, cursorY)
		local offsetX, offsetY = startX and thing.x - startX or 0, startX and thing.y - startY or 0
		return function(x, y)
			local groundX, groundY, groundZ = getGroundUnderCursor(x, y)
			if groundX then
				thing.x, thing.y = groundX + offsetX, groundY + offsetY
				thing.z = getGround(thing.x, thing.y, groundZ)
				return true
			end
		end
	end
end

local function dragHeight(cursorX, cursorY)
	local pole = editor.pole
	local start, startHeight = getHeightOnLine(pole.x, pole.y, cursorX, cursorY), pole.height
	return start and function(x, y)
		local height = getHeightOnLine(pole.x, pole.y, x, y)
		if height then
			pole.height = limitTo(round(startHeight + height - start, isShiftHeld() and 0.5 or 0.05), Speedcam.MIN_HEIGHT, Speedcam.MAX_HEIGHT)
			return true
		end
	end
end

local function dragTurn(thing, height, onTurned)
	return function(cursorX, cursorY)
		local function getAngle(x, y)
			local pointX, pointY = getPointOnPlane(height, x, y)
			return pointX and math.deg(math.atan2(thing.x - pointX, pointY - thing.y))
		end
		local start, startTurn = getAngle(cursorX, cursorY), thing.rz
		return start and function(x, y)
			local angle = getAngle(x, y)
			if angle then
				thing.rz = getShortAngle(round(startTurn + angle - start, isShiftHeld() and BIG_TURN_STEP or 0.5))
				if onTurned then
					onTurned()
				end
				return true
			end
		end
	end
end

-- One side of a box moves and the other side stays where it is. A circle grows on all sides.
local function dragEdge(directionX, directionY, field)
	return function(cursorX, cursorY)
		local area = editor.area
		local height, size = area.z, area[field]
		local middleX, middleY = area.x, area.y
		local function getReach(x, y)
			local pointX, pointY = getPointOnPlane(height, x, y)
			return pointX and (pointX - middleX) * directionX + (pointY - middleY) * directionY
		end
		local start = getReach(cursorX, cursorY)
		return start and function(x, y)
			local reach = getReach(x, y)
			if not reach then
				return false
			end
			local isCircle = area.shape == "circle"
			local grown = (reach - start) * (isCircle and 2 or 1)
			local newSize = limitTo(round(size + grown, isShiftHeld() and 1 or 0.1), MIN_SIZE, MAX_SIZE)
			if isCircle then
				area.length, area.width = newSize, newSize
			else
				area[field] = newSize
				area.x, area.y = middleX + directionX * (newSize - size) / 2, middleY + directionY * (newSize - size) / 2
				area.z = getGround(area.x, area.y, height)
			end
			return true
		end
	end
end

local function getHandles()
	local pole, area = editor.pole, editor.area
	local handles = {}
	local function add(part, text, x, y, z, start, isRound)
		table.insert(handles, { part = part, text = text, x = x, y = y, z = z, start = start, isRound = isRound })
	end

	add("pole", "Pole", pole.x, pole.y, pole.z + 0.1, dragOverGround(pole))
	add("pole", "Height", pole.x, pole.y, pole.z + pole.height, dragHeight)
	local frontX, frontY = getDirections(pole.rz + 55)
	add("pole", "Turn", pole.x + frontX * 4, pole.y + frontY * 4, pole.z + pole.height, dragTurn(pole, pole.z + pole.height, function()
		editor.isAiming = false
	end), true)

	add("area", "Area", area.x, area.y, area.z + 0.1, dragOverGround(area))
	local forwardX, forwardY, rightX, rightY = getDirections(area.rz)
	for _, side in ipairs({ { forwardX, forwardY, "length" }, { -forwardX, -forwardY, "length" }, { rightX, rightY, "width" }, { -rightX, -rightY, "width" } }) do
		local x, y = area.x + side[1] * area[side[3]] / 2, area.y + side[2] * area[side[3]] / 2
		add("area", nil, x, y, area.z + 0.1, dragEdge(side[1], side[2], side[3]))
	end
	if area.shape == "box" then
		local reach = area.length / 2 + 3
		add("area", "Turn", area.x + forwardX * reach, area.y + forwardY * reach, area.z + 0.1, dragTurn(area, area.z), true)
	end
	return handles
end

local function getHandleUnderCursor(handles, cursorX, cursorY)
	local best, bestDistance = nil, PICK_DISTANCE
	for index, handle in ipairs(handles) do
		local x, y = getScreenFromWorldPosition(handle.x, handle.y, handle.z, 0, false)
		local distance = x and getDistanceBetweenPoints2D(x, y, cursorX, cursorY)
		if distance and distance <= bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

-- DRAWING ON THE SCREEN

local function drawText(text, x, y, color, alignX)
	dxDrawText(text, x + 1, y + 1, x + 1, y + 1, tocolor(0, 0, 0), 1, "default-bold", alignX)
	dxDrawText(text, x, y, x, y, color, 1, "default-bold", alignX)
end

local function drawHandles(cursorX, cursorY)
	local handles = getHandles()
	local active = editor.drag and editor.drag.index
	if not editor.drag and cursorX and not isOverWindow(cursorX, cursorY) then
		active = getHandleUnderCursor(handles, cursorX, cursorY)
	end
	for index, handle in ipairs(handles) do
		local x, y = getScreenFromWorldPosition(handle.x, handle.y, handle.z, 0, false)
		if x then
			local color = tocolor(unpack(index == active and YELLOW or handle.part == "pole" and BLUE or ORANGE))
			local size = index == active and 8 or 6
			if handle.isRound then
				dxDrawCircle(x, y, size + 2, 0, 360, tocolor(0, 0, 0))
				dxDrawCircle(x, y, size, 0, 360, color)
			else
				dxDrawRectangle(x - size - 1, y - size - 1, size * 2 + 2, size * 2 + 2, tocolor(0, 0, 0))
				dxDrawRectangle(x - size, y - size, size * 2, size * 2, color)
			end
			if handle.text then
				drawText(handle.text, x + size + 6, y - 7, color, "left")
			end
		end
	end
end

-- From the lens to the middle of what the CCTV looks at.
local function drawView()
	local x, y, z, heading = Speedcam.getLens(editor.pole)
	local frontX, frontY = getDirections(heading)
	local reach = getDistanceBetweenPoints2D(x, y, editor.area.x, editor.area.y)
	dxDrawLine3D(x, y, z, x + frontX * reach, y + frontY * reach, editor.area.z + 0.1, tocolor(YELLOW[1], YELLOW[2], YELLOW[3], 180), 2)
end

local function updateEditor()
	if getElementDimension(localPlayer) ~= editor.dimension or getElementInterior(localPlayer) ~= editor.interior then
		closeEditor()
		return
	end

	drawArea()
	if editor.isLooking then
		drawText("This is what the LSPD sees first. They can also look around from here.", screenWidth / 2, screenHeight - 60, tocolor(255, 255, 255), "center")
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
		local drag = editor.drag
		if cursorX ~= drag.cursorX or cursorY ~= drag.cursorY then
			drag.cursorX, drag.cursorY = cursorX, cursorY
			if drag.update(cursorX, cursorY) then
				onChanged()
			end
		end
	elseif cursorX and editor.turning then
		local camera, last = editor.camera, editor.turning
		camera.yaw = camera.yaw - (cursorX - last.x) * 0.3
		camera.pitch = limitTo(camera.pitch + (cursorY - last.y) * 0.3, 2, 88)
		last.x, last.y = cursorX, cursorY
	end

	drawView()
	drawHandles(cursorX, cursorY)
	drawText("Blue: the pole with the CCTV  |  Orange: the area where speed is recorded  |  Drag a square to move or resize, a circle to turn  |  Shift: bigger steps",
		screenWidth / 2, screenHeight - 78, tocolor(255, 255, 255), "center")
	drawText("Camera:  W A S D: move  |  Q / E: down / up  |  Shift: faster  |  Home: back to the speedcam  |  Hold right mouse: turn  |  Wheel: zoom",
		screenWidth / 2, screenHeight - 60, tocolor(255, 255, 255), "center")
end

local function onWorldClick(button, state)
	local cursorX, cursorY = getCursor()
	if state ~= "down" or not cursorX or editor.isLooking or isOverWindow(cursorX, cursorY) then
		return
	end

	-- Otherwise the keys that move the camera would still type into the last used text box.
	for _, edit in ipairs(getElementChildren(editor.gui.window, "gui-edit")) do
		guiBlur(edit)
	end

	if button == "right" then
		editor.turning = { x = cursorX, y = cursorY }
	elseif button == "left" then
		local handles = getHandles()
		local index = getHandleUnderCursor(handles, cursorX, cursorY)
		if index then
			setPart(handles[index].part)
			local update = handles[index].start(cursorX, cursorY)
			-- A click alone changes nothing.
			editor.drag = update and { index = index, update = update, cursorX = cursorX, cursorY = cursorY } or nil
		end
	end
end

local function onWheel(key)
	local cursorX, cursorY = getCursor()
	if cursorX and not isOverWindow(cursorX, cursorY) then
		local factor = key == "mouse_wheel_up" and 0.88 or 1 / 0.88
		editor.camera.distance = limitTo(editor.camera.distance * factor, MIN_CAMERA_DISTANCE, MAX_CAMERA_DISTANCE)
	end
end

-- PANEL INPUT

local function save()
	local limit = tonumber(editor.limit)
	if not limit or limit < Speedcam.MIN_LIMIT or limit > Speedcam.MAX_LIMIT then
		outputChatBox(("The speed limit must be from %d to %d km/h."):format(Speedcam.MIN_LIMIT, Speedcam.MAX_LIMIT), 255, 0, 0)
		return
	end
	buildArea() -- for its floor and ceiling
	editor.saving = true
	refreshButtons()
	triggerServerEvent("speedcam:save", resourceRoot, {
		id = editor.id or false, name = editor.name, limit = limit, pole = editor.pole, area = editor.area,
	})
end

local function setShape(shape)
	local area = editor.area
	if area.shape == shape then
		return
	end
	area.shape = shape
	if shape == "circle" then
		area.length, area.width = math.max(area.length, area.width), math.max(area.length, area.width)
	end
	onChanged()
end

local function onPanelClick(button)
	if button ~= "left" then
		return
	end

	local gui = editor.gui
	if gui.partOf[source] then
		setPart(gui.partOf[source])
	elseif gui.shapeOf[source] then
		setShape(gui.shapeOf[source])
	elseif gui.stepOf[source] then
		local step = gui.stepOf[source]
		local row = getRows()[step.row]
		row[5](getValue(row) + step.direction * (isShiftHeld() and row[4] or row[3]))
		onChanged()
	elseif source == gui.aim then
		editor.isAiming = true
		onChanged()
	elseif source == gui.look then
		editor.isLooking = not editor.isLooking
		editor.drag, editor.turning = nil, nil
		refreshButtons()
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
			getRows()[gui.rowOf[source]][5](value)
			onChanged(source)
		end
	elseif source == gui.name or source == gui.limit then
		gui.shown[source] = text
		editor[source == gui.name and "name" or "limit"] = text
		editor.changed, editor.confirmClose = true, false
		refreshButtons()
	end
end

local function createPanel(title)
	local gui = { shown = {}, parts = {}, partOf = {}, shapes = {}, shapeOf = {}, rows = {}, rowOf = {}, stepOf = {} }
	local window = guiCreateWindow(screenWidth - WINDOW_WIDTH - 20, math.max(0, (screenHeight - WINDOW_HEIGHT) / 2), WINDOW_WIDTH, WINDOW_HEIGHT, title, false)
	guiWindowSetSizable(window, false)
	gui.window = window

	guiCreateLabel(10, 32, 85, 20, "Name", false, window)
	gui.name = guiCreateEdit(102, 28, 188, 24, "", false, window)
	guiEditSetMaxLength(gui.name, Speedcam.MAX_NAME_LENGTH)
	guiCreateLabel(10, 62, 85, 20, "Speed limit", false, window)
	gui.limit = guiCreateEdit(102, 58, 60, 24, "", false, window)
	guiEditSetMaxLength(gui.limit, 3)
	guiCreateLabel(170, 62, 120, 20, "km/h", false, window)

	for index, part in ipairs({ { "pole", "Pole and CCTV" }, { "area", "Recorded area" } }) do
		local button = guiCreateButton(10 + (index - 1) * 143, 94, 137, 28, part[2], false, window)
		gui.parts[part[1]], gui.partOf[button] = button, part[1]
	end

	for row = 1, ROW_COUNT do
		local y = 130 + (row - 1) * 27
		local element = {
			label = guiCreateLabel(10, y + 4, 90, 20, "", false, window),
			minus = guiCreateButton(102, y, 30, 24, "-", false, window),
			edit = guiCreateEdit(136, y, 120, 24, "", false, window),
			plus = guiCreateButton(260, y, 30, 24, "+", false, window),
		}
		gui.stepOf[element.minus], gui.stepOf[element.plus] = { row = row, direction = -1 }, { row = row, direction = 1 }
		gui.rows[row], gui.rowOf[element.edit] = element, row
	end

	-- Below the rows, either the button of the pole or those of the area.
	gui.aim = guiCreateButton(10, 272, 280, 28, "", false, window)
	for index, shape in ipairs({ { "box", "Rectangle" }, { "circle", "Circle" } }) do
		local button = guiCreateButton(10 + (index - 1) * 143, 272, 137, 28, shape[2], false, window)
		gui.shapes[shape[1]], gui.shapeOf[button] = button, shape[1]
	end

	gui.look = guiCreateButton(10, 308, 280, 28, "", false, window)
	gui.save = guiCreateButton(10, 350, 137, 28, "Save", false, window)
	gui.close = guiCreateButton(153, 350, 137, 28, "Close", false, window)
	return gui
end

-- OPENING AND CLOSING

local function getNewArea()
	local element = getPedOccupiedVehicle(localPlayer) or localPlayer
	local x, y, z = getElementPosition(element)
	local _, _, heading = getElementRotation(element)
	return { shape = "box", x = x, y = y, z = getGround(x, y, z - 1), length = NEW_LENGTH, width = NEW_WIDTH, rz = getShortAngle(round(heading, 0.5)) }
end

-- Next to the area on the right, at the end of it, so that it sees the cars come.
local function getNewPole(area)
	local forwardX, forwardY, rightX, rightY = getDirections(area.rz)
	local right, forward = math.min(area.width / 2, 12) + 2, area.shape == "box" and area.length / 2 or 0
	local x, y = area.x + rightX * right + forwardX * forward, area.y + rightY * right + forwardY * forward
	local pole = { x = x, y = y, z = getGround(x, y, area.z), rz = 0, height = NEW_POLE_HEIGHT }
	pole.rz = Speedcam.getRotationTo(pole, area.x, area.y)
	return pole
end

local function setRealObjectsHidden(isHidden)
	for _, object in pairs(editor.realObjects) do
		if isElement(object) then
			setElementAlpha(object, isHidden and 0 or 255)
			setElementCollisionsEnabled(object, not isHidden)
		end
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

	setRealObjectsHidden(false)
	destroyElement(editor.objects.pole)
	destroyElement(editor.objects.cctv)
	destroyElement(editor.gui.window)
	editor = nil

	guiSetInputMode("allow_binds")
	showCursor(false)
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

-- A speedcam without an ID is a new one. One from before this editor has an area but no pole.
addEvent("speedcam:openEditor", true)
addEventHandler("speedcam:openEditor", resourceRoot, function(data, realObjects)
	if editor or getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		return
	end

	local area = data.area and copy(data.area) or getNewArea()
	local pole = data.pole and copy(data.pole) or getNewPole(area)
	local objects = { pole = createObject(Speedcam.POLE_MODEL, pole.x, pole.y, pole.z), cctv = createObject(Speedcam.CCTV_MODEL, pole.x, pole.y, pole.z) }
	if not objects.pole or not objects.cctv then
		for _, object in pairs(objects) do
			if object then
				destroyElement(object)
			end
		end
		outputChatBox("The speedcam could not be shown. Try again.", 255, 0, 0)
		return
	end
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	for _, object in pairs(objects) do
		setElementInterior(object, interior)
		setElementDimension(object, dimension)
		setElementCollisionsEnabled(object, false)
	end

	editor = {
		id = data.id, name = data.name, limit = tostring(data.limit), pole = pole, area = area, objects = objects,
		realObjects = realObjects or {}, interior = interior, dimension = dimension,
		part = data.area and not data.pole and "pole" or "area", isLooking = false, changed = not data.pole,
		-- The CCTV keeps looking at the area while something moves, unless someone turned it away.
		isAiming = math.abs(getShortAngle(pole.rz - Speedcam.getRotationTo(pole, area.x, area.y))) < 1,
	}
	setRealObjectsHidden(true)
	placeObjects()
	editor.gui = createPanel(data.id and "Speedcam #" .. data.id or "New speedcam")
	showText(editor.gui.name, editor.name)
	showText(editor.gui.limit, editor.limit)
	refreshButtons()
	refreshRows()

	-- From behind the area, looking the way the cars drive.
	editor.camera = { yaw = area.rz + 180, pitch = 35, pressed = {} }
	resetCamera()
	editor.camera.focus = copy(editor.camera.target)

	if data.id and not data.pole then
		outputChatBox("This speedcam has no pole yet. Drag the blue square to the side of the road, then save.", 255, 194, 14)
	end

	showCursor(true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)

	addEventHandler("onClientGUIClick", editor.gui.window, onPanelClick)
	addEventHandler("onClientGUIChanged", editor.gui.window, onTextChanged)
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

addEvent("speedcam:saveResult", true)
addEventHandler("speedcam:saveResult", resourceRoot, function(isSaved)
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
