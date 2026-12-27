--[[
	The 3D editor for LSPD CCTVs: a panel, a camera around the CCTV, and arrows and rings to place it with. It can also
	stick to the wall under the mouse, and show what the LSPD will see.

	A CCTV that already exists is hidden for the editing player only, who sees a copy instead. Nobody else notices
	anything until it is saved.
]]

local WINDOW_WIDTH, WINDOW_HEIGHT = 300, 276

local MOVE_STEP, BIG_MOVE_STEP = 0.05, 0.5 -- metres per click on - and +, and with Shift held
local TURN_STEP, BIG_TURN_STEP = 1, 15 -- degrees, the same. Shift also makes the rings snap to the big step.
local PICK_DISTANCE = 10 -- pixels
local WALL_DISTANCE = 300 -- metres from the camera that a wall can be

-- A new CCTV goes on the wall in front of the player, or in the air if there is none.
local NEW_WALL_DISTANCE, NEW_AIR_DISTANCE = 8, 2
local NEW_HEIGHT, LOW_NEW_HEIGHT = 2, 0.5 -- above the middle of the player
local SPACE_ABOVE = 0.8 -- what the model needs below a ceiling

local CAMERA_SPEED, FAST_CAMERA_SPEED = 4, 12 -- metres per second, and with Shift held
local CAMERA_MAX_DISTANCE = 100 -- metres the camera can be moved away from the CCTV

local VIEW_LENGTH = 6 -- metres of the yellow lines that show what the CCTV sees

local FIELDS = { "x", "y", "z", "rx", "ry", "rz" }
local TOOLS = { { "move", "Move" }, { "turn", "Turn" }, { "wall", "On a wall" } }

local ROWS = {
	move = { { "x", "X" }, { "y", "Y" }, { "z", "Z (height)" } },
	turn = { { "rz", "Turn (blue)" }, { "ry", "Tilt (green)" }, { "rx", "Lean (red)" } },
}
ROWS.wall = ROWS.move

-- The directions of the arrows are away from the wall, along the wall, and up.
local AXES = {
	{ tip = "Out", turnField = "rx", color = { 255, 80, 80 } },
	{ tip = "Side", turnField = "ry", color = { 90, 230, 90 } },
	{ tip = "Up", turnField = "rz", color = { 90, 160, 255 } },
}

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

local HELP = {
	move = "Drag an arrow to move the CCTV",
	turn = "Drag a ring to turn the CCTV  |  Shift: steps of 15 degrees",
	wall = "Point at a wall or a ceiling and click to put the CCTV there",
}

local screenWidth, screenHeight = guiGetScreenSize()

local editor = nil -- everything about the open editor
local closeEditor

-- THE CCTV

local function round(value, step)
	return math.floor(value / step + 0.5) * step
end

-- The same angle between -180 and 180 degrees.
local function getShortAngle(angle)
	angle = (angle + 180) % 360 - 180
	return angle == -180 and 180 or angle
end

local function copyPlace(place)
	local copy = {}
	for _, field in ipairs(FIELDS) do
		copy[field] = place[field]
	end
	return copy
end

local function getMiddle()
	local box = Cctv.BOX
	return Cctv.toWorld(editor.place, (box[1] + box[4]) / 2, (box[2] + box[5]) / 2, (box[3] + box[6]) / 2)
end

local function getArrowDirections()
	local axes = Cctv.getAxes(0, 0, editor.place.rz)
	local right = axes[1]
	return { { -right[1], -right[2], 0 }, axes[2], axes[3] }
end

local function placeObject()
	local place = editor.place
	setElementPosition(editor.object, place.x, place.y, place.z)
	setElementRotation(editor.object, place.rx, place.ry, place.rz)
end

local function setLength(x, y, z)
	local length = math.sqrt(x * x + y * y + z * z)
	return { x / length, y / length, z / length }
end

-- The place where the wall plate lies flat on a surface. The last three numbers say which way the surface faces. On a
-- ceiling or a floor, the front of the model goes to a heading.
local function getPlaceOnSurface(x, y, z, faceX, faceY, faceZ, heading)
	local right, front = { -faceX, -faceY, -faceZ }, nil
	if math.abs(faceZ) > 0.9 then
		local angle = math.rad(heading)
		local frontX, frontY = -math.sin(angle), math.cos(angle)
		local slope = frontX * right[1] + frontY * right[2]
		front = setLength(frontX - right[1] * slope, frontY - right[2] * slope, -right[3] * slope)
	else
		front = setLength(faceY, -faceX, 0)
	end
	local up = {
		right[2] * front[3] - right[3] * front[2],
		right[3] * front[1] - right[1] * front[3],
		right[1] * front[2] - right[2] * front[1],
	}

	return {
		x = x + faceX * Cctv.PLATE_DEPTH, y = y + faceY * Cctv.PLATE_DEPTH, z = z + faceZ * Cctv.PLATE_DEPTH,
		rx = math.deg(math.asin(math.max(-1, math.min(1, front[3])))),
		ry = math.deg(math.atan2(-right[3], up[3])),
		rz = math.deg(math.atan2(-front[1], front[2])),
	}
end

-- What a line through the world hits first, not counting vehicles and people: its position and which way it faces.
local function findSurface(startX, startY, startZ, endX, endY, endZ)
	local isHit, x, y, z, _, faceX, faceY, faceZ = processLineOfSight(startX, startY, startZ, endX, endY, endZ,
		true, false, false, true, true)
	if isHit then
		return x, y, z, faceX, faceY, faceZ
	end
end

local function getNewPlace()
	local x, y, z = getElementPosition(localPlayer)
	local _, _, heading = getElementRotation(localPlayer)
	local directionX, directionY = -math.sin(math.rad(heading)), math.cos(math.rad(heading))

	local _, _, ceiling = findSurface(x, y, z, x, y, z + NEW_HEIGHT + SPACE_ABOVE)
	local highest = ceiling and math.max(0, ceiling - z - SPACE_ABOVE) or NEW_HEIGHT
	for _, height in ipairs({ highest, math.min(highest, LOW_NEW_HEIGHT) }) do
		local wallX, wallY, wallZ, faceX, faceY, faceZ = findSurface(x, y, z + height,
			x + directionX * NEW_WALL_DISTANCE, y + directionY * NEW_WALL_DISTANCE, z + height)
		if wallX and math.abs(faceZ) < 0.5 then
			return getPlaceOnSurface(wallX, wallY, wallZ, faceX, faceY, faceZ, heading)
		end
	end
	return {
		x = x + directionX * NEW_AIR_DISTANCE, y = y + directionY * NEW_AIR_DISTANCE, z = z + math.min(highest, 1),
		rx = 0, ry = 0, rz = getShortAngle(Cctv.getModelHeading(heading)),
	}
end

-- PANEL

local function setText(element, text)
	if guiGetText(element) ~= text then
		guiSetText(element, text)
	end
end

local function refreshButtons()
	local gui = editor.gui
	guiSetEnabled(gui.save, editor.changed and not editor.saving)
	setText(gui.close, editor.confirmClose and "Discard?" or "Close")
	setText(gui.look, editor.isLooking and "Back to placing" or "See what the LSPD sees")
	for tool, button in pairs(gui.tools) do
		guiSetProperty(button, "NormalTextColour", tool == editor.tool and "FF7CFC7C" or "FFFFFFFF")
	end
end

-- What was last written to a text box is remembered, to tell the user's input from our own updates.
local function showText(edit, text)
	editor.gui.shown[edit] = text
	setText(edit, text)
end

local function refreshHeight()
	local x, y, z = getMiddle()
	local ground = getGroundPosition(x, y, z)
	-- It is 0 when the ground isn't known, for example while it is still loading.
	setText(editor.gui.height, ground and ground ~= 0 and ("%.1f m above the ground"):format(z - ground) or "")
end

local function refreshRows()
	local gui = editor.gui
	for index, row in ipairs(ROWS[editor.tool]) do
		setText(gui.rowLabels[index], row[2])
		showText(gui.rowEdits[index], ("%.3f"):format(round(editor.place[row[1]], 0.001) + 0)) -- never -0.000
	end
	refreshHeight()
end

local function markChanged()
	editor.changed = true
	editor.confirmClose = false
	refreshButtons()
end

local function onMoved()
	markChanged()
	placeObject()
	refreshRows()
end

-- On a wall, the CCTV follows the mouse until the player clicks. Without a click it goes back to where it was.
local function setPreview(place)
	if place then
		editor.beforePreview = editor.beforePreview or editor.place
		editor.place = place
	elseif editor.beforePreview then
		editor.place, editor.beforePreview = editor.beforePreview, nil
	else
		return
	end
	placeObject()
	refreshRows()
end

local function setTool(tool)
	setPreview(nil)
	editor.tool = tool
	editor.drag = nil
	refreshButtons()
	refreshRows()
end

local function setLooking(isLooking)
	setPreview(nil)
	editor.isLooking = isLooking
	editor.drag, editor.turning = nil, nil
	refreshButtons()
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

-- Where the camera is going: to the CCTV, until the player moves it somewhere else.
local function updateCameraTarget(seconds)
	local camera = editor.camera
	local forward, right, up = 0, 0, 0
	for key, direction in pairs(CAMERA_KEYS) do
		if isCameraKeyHeld(key) then
			forward, right, up = forward + direction[1], right + direction[2], up + direction[3]
		end
	end

	local middleX, middleY, middleZ = getMiddle()
	local length = math.sqrt(forward * forward + right * right + up * up)
	if length > 0 then
		if not camera.isFree then
			camera.isFree = true
			camera.target = { unpack(camera.focus) }
		end
		local distance = (isShiftHeld() and FAST_CAMERA_SPEED or CAMERA_SPEED) * seconds / length
		local sin, cos = math.sin(math.rad(camera.yaw)), math.cos(math.rad(camera.yaw))
		local oldX, oldY, oldZ = unpack(camera.target)
		local x = oldX + (sin * forward - cos * right) * distance
		local y = oldY + (-cos * forward - sin * right) * distance
		local z = oldZ + up * distance
		local newDistance = getDistanceBetweenPoints3D(x, y, z, middleX, middleY, middleZ)
		if newDistance <= CAMERA_MAX_DISTANCE or newDistance < getDistanceBetweenPoints3D(oldX, oldY, oldZ, middleX, middleY, middleZ) then
			camera.target = { x, y, z }
		end
	elseif not camera.isFree and not editor.beforePreview then
		camera.target = { middleX, middleY, middleZ }
	end
end

local function updateCamera(timeSlice)
	if editor.isLooking then
		local x, y, z, heading, pitch = Cctv.getLens(editor.place)
		heading, pitch = math.rad(heading), math.rad(pitch)
		setCameraMatrix(x, y, z,
			x - math.sin(heading) * math.cos(pitch), y + math.cos(heading) * math.cos(pitch), z + math.sin(pitch),
			0, Cctv.FIELD_OF_VIEW)
		return
	end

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

local function isOverWindow(x, y)
	local windowX, windowY = guiGetPosition(editor.gui.window, false)
	return x >= windowX and x <= windowX + WINDOW_WIDTH and y >= windowY and y <= windowY + WINDOW_HEIGHT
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
	local x, y, z = getMiddle()
	local direction, length = getArrowDirections()[axisIndex], getHandleLength(x, y, z)
	local startX, startY = getScreenPoint(x + direction[1] * length * 0.2, y + direction[2] * length * 0.2, z + direction[3] * length * 0.2)
	local endX, endY = getScreenPoint(x + direction[1] * length, y + direction[2] * length, z + direction[3] * length)
	if startX and endX then
		return startX, startY, endX, endY
	end
end

-- The line a ring turns around, and two directions in the plane of the ring. An object turns around the vertical line
-- first, then around its own right side, and then around its own front.
local function getRingDirections(axisIndex)
	local flat, leaning = Cctv.getAxes(0, 0, editor.place.rz), Cctv.getAxes(editor.place.rx, 0, editor.place.rz)
	if axisIndex == 1 then
		return flat[1], flat[2], flat[3]
	elseif axisIndex == 2 then
		return leaning[2], leaning[3], leaning[1]
	end
	return flat[3], { 1, 0, 0 }, { 0, 1, 0 }
end

local function getRingPoints(axisIndex)
	local x, y, z = editor.place.x, editor.place.y, editor.place.z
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

local function getCursorRay(cursorX, cursorY)
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local x, y, z = getWorldFromScreenPosition(cursorX, cursorY, 50)
	return cameraX, cameraY, cameraZ, setLength(x - cameraX, y - cameraY, z - cameraZ)
end

-- How far along a line the cursor points: the spot on the line closest to the line from the camera through the
-- cursor. Nil when looking straight along it.
local function getPositionOnLine(origin, direction, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, ray = getCursorRay(cursorX, cursorY)
	local offsetX, offsetY, offsetZ = origin[1] - cameraX, origin[2] - cameraY, origin[3] - cameraZ
	local alignment = direction[1] * ray[1] + direction[2] * ray[2] + direction[3] * ray[3]
	local offsetOnLine = direction[1] * offsetX + direction[2] * offsetY + direction[3] * offsetZ
	local offsetOnRay = ray[1] * offsetX + ray[2] * offsetY + ray[3] * offsetZ
	local divisor = 1 - alignment * alignment
	if divisor < 0.001 then
		return nil
	end
	return (alignment * offsetOnRay - offsetOnLine) / divisor
end

-- The angle on a ring that the cursor points at, in degrees. Nil when looking at the ring from the side.
local function getAngleOnRing(origin, ring, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, ray = getCursorRay(cursorX, cursorY)
	local axis, u, v = ring[1], ring[2], ring[3]
	local slope = axis[1] * ray[1] + axis[2] * ray[2] + axis[3] * ray[3]
	if math.abs(slope) < 0.05 then
		return nil
	end
	local offsetX, offsetY, offsetZ = cameraX - origin[1], cameraY - origin[2], cameraZ - origin[3]
	local distance = -(axis[1] * offsetX + axis[2] * offsetY + axis[3] * offsetZ) / slope
	local x, y, z = offsetX + ray[1] * distance, offsetY + ray[2] * distance, offsetZ + ray[3] * distance
	return math.deg(math.atan2(v[1] * x + v[2] * y + v[3] * z, u[1] * x + u[2] * y + u[3] * z))
end

-- DRAGGING

local function startMoving(axisIndex, cursorX, cursorY)
	local origin, direction = { getMiddle() }, getArrowDirections()[axisIndex]
	local grabbedAt = getPositionOnLine(origin, direction, cursorX, cursorY)
	if not grabbedAt then
		return
	end

	local place = editor.place
	local startX, startY, startZ = place.x, place.y, place.z
	editor.drag = { axis = axisIndex, update = function(x, y)
		local position = getPositionOnLine(origin, direction, x, y)
		if position then
			local distance = position - grabbedAt
			place.x, place.y, place.z = startX + direction[1] * distance, startY + direction[2] * distance, startZ + direction[3] * distance
			onMoved()
		end
	end }
end

local function startTurning(axisIndex, cursorX, cursorY)
	local place = editor.place
	local origin, ring = { place.x, place.y, place.z }, { getRingDirections(axisIndex) }
	local last = getAngleOnRing(origin, ring, cursorX, cursorY)
	if not last then
		return
	end

	local field = AXES[axisIndex].turnField
	local startValue, turned = place[field], 0
	editor.drag = { axis = axisIndex, update = function(x, y)
		local angle = getAngleOnRing(origin, ring, x, y)
		if angle then
			turned = turned + getShortAngle(angle - last)
			last = angle
			place[field] = getShortAngle(round(startValue + turned, isShiftHeld() and BIG_TURN_STEP or 0.1))
			onMoved()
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

local function updatePreview(cursorX, cursorY)
	local place
	if cursorX and not isOverWindow(cursorX, cursorY) then
		local cameraX, cameraY, cameraZ, ray = getCursorRay(cursorX, cursorY)
		local x, y, z, faceX, faceY, faceZ = findSurface(cameraX, cameraY, cameraZ,
			cameraX + ray[1] * WALL_DISTANCE, cameraY + ray[2] * WALL_DISTANCE, cameraZ + ray[3] * WALL_DISTANCE)
		if x then
			place = getPlaceOnSurface(x, y, z, faceX, faceY, faceZ, editor.camera.yaw + 180)
		end
	end
	setPreview(place)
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

-- Yellow lines from the lens to the corners of what the LSPD sees first.
local function drawView()
	local x, y, z, heading, pitch = Cctv.getLens(editor.place)
	local axes = Cctv.getAxes(pitch, 0, heading)
	local right, front, up = axes[1], axes[2], axes[3]
	local width = math.tan(math.rad(Cctv.FIELD_OF_VIEW / 2)) * VIEW_LENGTH
	local height = width * screenHeight / screenWidth
	local color = tocolor(255, 220, 90, 200)

	local previous
	for _, corner in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }) do
		local toRight, toTop = corner[1] * width, corner[2] * height
		local point = {
			x + front[1] * VIEW_LENGTH + right[1] * toRight + up[1] * toTop,
			y + front[2] * VIEW_LENGTH + right[2] * toRight + up[2] * toTop,
			z + front[3] * VIEW_LENGTH + right[3] * toRight + up[3] * toTop,
		}
		if previous then
			dxDrawLine3D(x, y, z, point[1], point[2], point[3], color, 1.5)
			dxDrawLine3D(previous[1], previous[2], previous[3], point[1], point[2], point[3], color, 1.5)
		end
		previous = point
	end
end

local function updateEditor()
	if getElementDimension(localPlayer) ~= editor.dimension or getElementInterior(localPlayer) ~= editor.interior then
		closeEditor()
		return
	end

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
		updateDrag(cursorX, cursorY)
	elseif cursorX and editor.turning then
		local camera, last = editor.camera, editor.turning
		camera.yaw = camera.yaw - (cursorX - last.x) * 0.3
		camera.pitch = math.max(-60, math.min(88, camera.pitch + (cursorY - last.y) * 0.3))
		last.x, last.y = cursorX, cursorY
	elseif editor.tool == "wall" then
		updatePreview(cursorX, cursorY)
	end

	drawView()
	if editor.tool ~= "wall" then
		drawAxes(cursorX, cursorY)
	end
	drawText(HELP[editor.tool], screenWidth / 2, screenHeight - 78, tocolor(255, 255, 255), "center")
	drawText("Camera:  W A S D: move  |  Q / E: down / up  |  Shift: faster  |  Home: back to the CCTV  |  Hold right mouse: turn  |  Wheel: zoom",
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
	elseif button == "left" and editor.tool == "wall" then
		updatePreview(cursorX, cursorY)
		if editor.beforePreview then
			editor.beforePreview = nil -- so that it stays here
			markChanged()
			setTool("move")
		end
	elseif button == "left" then
		local axis = getAxisUnderCursor(cursorX, cursorY)
		if axis and editor.tool == "move" then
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
		editor.camera.distance = math.max(1.5, math.min(60, editor.camera.distance * factor))
	end
end

-- PANEL INPUT

local function save()
	setPreview(nil)
	editor.saving = true
	refreshButtons()

	local data = copyPlace(editor.place)
	data.id, data.name = editor.id or false, editor.name
	triggerServerEvent("lspdcctv:save", resourceRoot, data)
end

local function setRow(index, value)
	local field = ROWS[editor.tool][index][1]
	editor.place[field] = editor.tool == "turn" and getShortAngle(value) or value
end

local function onPanelClick(button)
	if button ~= "left" then
		return
	end

	local gui = editor.gui
	if gui.toolOf[source] then
		if editor.isLooking and gui.toolOf[source] == "wall" then
			setLooking(false)
		end
		setTool(gui.toolOf[source])
	elseif gui.stepOf[source] then
		local step = gui.stepOf[source]
		local small, big = MOVE_STEP, BIG_MOVE_STEP
		if editor.tool == "turn" then
			small, big = TURN_STEP, BIG_TURN_STEP
		end
		setPreview(nil)
		setRow(step.row, editor.place[ROWS[editor.tool][step.row][1]] + step.direction * (isShiftHeld() and big or small))
		onMoved()
	elseif source == gui.look then
		setLooking(not editor.isLooking)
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
			placeObject()
			refreshHeight()
		end
	elseif source == gui.name then
		gui.shown[source] = text
		editor.name = text
		markChanged()
	end
end

local function createPanel(title)
	local gui = { shown = {}, tools = {}, toolOf = {}, rowLabels = {}, rowEdits = {}, rowOf = {}, stepOf = {} }
	local window = guiCreateWindow(screenWidth - WINDOW_WIDTH - 20, math.max(0, (screenHeight - WINDOW_HEIGHT) / 2), WINDOW_WIDTH, WINDOW_HEIGHT, title, false)
	guiWindowSetSizable(window, false)
	gui.window = window

	guiCreateLabel(10, 32, 50, 20, "Name", false, window)
	gui.name = guiCreateEdit(62, 28, 228, 24, "", false, window)
	guiEditSetMaxLength(gui.name, Cctv.MAX_NAME_LENGTH)

	for index, tool in ipairs(TOOLS) do
		local button = guiCreateButton(10 + (index - 1) * 95, 60, 90, 26, tool[2], false, window)
		gui.tools[tool[1]], gui.toolOf[button] = button, tool[1]
	end

	for row = 1, 3 do
		local y = 94 + (row - 1) * 27
		gui.rowLabels[row] = guiCreateLabel(10, y + 4, 90, 20, "", false, window)
		gui.stepOf[guiCreateButton(102, y, 30, 24, "-", false, window)] = { row = row, direction = -1 }
		local edit = guiCreateEdit(136, y, 120, 24, "", false, window)
		gui.stepOf[guiCreateButton(260, y, 30, 24, "+", false, window)] = { row = row, direction = 1 }
		gui.rowEdits[row], gui.rowOf[edit] = edit, row
	end
	gui.height = guiCreateLabel(102, 177, 188, 20, "", false, window)

	gui.look = guiCreateButton(10, 201, 280, 28, "", false, window)
	gui.save = guiCreateButton(10, 236, 137, 28, "Save", false, window)
	gui.close = guiCreateButton(153, 236, 137, 28, "Close", false, window)
	return gui
end

-- OPENING AND CLOSING

local function setRealObjectHidden(isHidden)
	if isElement(editor.realObject) then
		setElementAlpha(editor.realObject, isHidden and 0 or 255)
		setElementCollisionsEnabled(editor.realObject, not isHidden)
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

	setRealObjectHidden(false)
	destroyElement(editor.object)
	destroyElement(editor.gui.window)
	editor = nil

	guiSetInputMode("allow_binds")
	showCursor(false)
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

-- A CCTV without a position is a new one.
addEvent("lspdcctv:openEditor", true)
addEventHandler("lspdcctv:openEditor", resourceRoot, function(data, realObject)
	if editor or getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		return
	end

	local isNew = not data.id
	local place = isNew and getNewPlace() or copyPlace(data)
	local object = createObject(Cctv.MODEL, place.x, place.y, place.z, place.rx, place.ry, place.rz)
	if not object then
		outputChatBox("The CCTV could not be shown. Try again.", 255, 0, 0)
		return
	end
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	setElementInterior(object, interior)
	setElementDimension(object, dimension)
	setElementCollisionsEnabled(object, false)

	editor = {
		id = data.id, name = data.name, place = place, object = object, realObject = realObject,
		interior = interior, dimension = dimension,
		tool = "move", isLooking = false, changed = isNew,
	}
	setRealObjectHidden(true)
	editor.gui = createPanel(isNew and "New CCTV" or "CCTV #" .. data.id)
	showText(editor.gui.name, data.name)
	refreshButtons()
	refreshRows()

	-- In front of the wall, on the side that the lens looks away from.
	editor.camera = { yaw = place.rz + 125, pitch = 10, distance = 5, focus = { getMiddle() }, pressed = {} }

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

addEvent("lspdcctv:saveResult", true)
addEventHandler("lspdcctv:saveResult", resourceRoot, function(isSaved)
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
