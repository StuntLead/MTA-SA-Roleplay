--[[
	What the mouse does in the map editor: selecting, moving and turning with the arrows and rings, dragging over the
	ground, placing new objects, and everything that is drawn for it.

	The settings and the selection are in Editor, so that the panel can show them. Editor.selection has the keys of
	entries that are all of one kind. Editor.target is something that isn't part of the map: a building of the game, or
	an object of another map or script.
]]

EditorTools = {}

local PICK_DISTANCE = 10 -- pixels
local DRAG_START = 6 -- pixels the mouse has to move until a click becomes a drag
local VIEW_DISTANCE = 500 -- metres
local PLACE_DISTANCE = 25 -- metres from the camera, when the cursor doesn't point at anything
local DOT_DISTANCE, MAX_DOTS = 150, 300
local MAX_OUTLINES = 100
local FIT_REACH = 0.5 -- metres
local NEIGHBOUR_DISTANCE, MAX_NEIGHBOURS = 80, 300
local CARRY_TURN = 15 -- degrees per notch of the wheel, when turning has no fixed steps

local REMOVAL_RADIUS, WIDE_REMOVAL_RADIUS = 1, 10 -- metres
local MIN_LOD_RADIUS = 5

local BOX_EDGES = { { 0, 1 }, { 2, 3 }, { 4, 5 }, { 6, 7 }, { 0, 2 }, { 1, 3 }, { 4, 6 }, { 5, 7 }, { 0, 4 }, { 1, 5 }, { 2, 6 }, { 3, 7 } }
local WORLD_AXES = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
local AXIS_COLORS = { { 255, 80, 80 }, { 90, 230, 90 }, { 90, 160, 255 } }

local pieces -- the selected objects with their corners, until something about them changes
local dots, dotsUpdatedAt = {}, 0

-- THE SELECTION

local function getShown(key)
	local drag = Editor.drag
	return drag and drag.now and drag.now[key] or EditorMap.get(key)
end

function EditorTools.refresh()
	pieces = nil
end

local function removeGhost()
	if isElement(Editor.ghost) then
		destroyElement(Editor.ghost)
	end
	Editor.ghost = nil
end

-- A stand-in for a building, to know how big it is and to show what was removed.
local function createGhost(entry, alpha)
	removeGhost()
	local ghost = EditorMap.createElement(entry)
	if ghost then
		setElementCollisionsEnabled(ghost, false)
		setElementAlpha(ghost, alpha)
	end
	Editor.ghost = ghost
end

local function onSelected(keepsTab)
	removeGhost()
	EditorTools.refresh()
	local entry = EditorMap.get(Editor.selection[1])
	if entry and entry.kind == "removal" then
		createGhost(entry, 130)
	elseif Editor.target and not Editor.target.element then
		createGhost(Editor.target.entry, 0)
	end
	EditorPanel.showSelection(keepsTab)
end

-- Selects entries. Only the ones of the same kind as the first can be selected together.
function EditorTools.select(keys, keepsTab)
	Editor.selection, Editor.selected, Editor.target = {}, {}, nil
	local kind
	for _, key in ipairs(keys) do
		local entry = EditorMap.get(key)
		if entry and not Editor.selected[key] and (not kind or entry.kind == kind) then
			kind = entry.kind
			table.insert(Editor.selection, key)
			Editor.selected[key] = true
		end
	end
	onSelected(keepsTab)
end

local function selectTarget(target)
	Editor.selection, Editor.selected, Editor.target = {}, {}, target
	onSelected()
end

function EditorTools.getSelectionKind()
	local entry = EditorMap.get(Editor.selection[1])
	return entry and entry.kind
end

local function getPieces()
	if not pieces then
		pieces = {}
		for _, key in ipairs(Editor.selection) do
			local entry, element = getShown(key), EditorMap.getElement(key)
			if element then
				table.insert(pieces, { key = key, entry = entry, corners = EditorMath.getCorners(entry, EditorMap.getBox(element, entry.model)) })
			end
		end
	end
	return pieces
end

local function getCornerLists(group)
	local lists = {}
	for index, piece in ipairs(group) do
		lists[index] = piece.corners
	end
	return lists
end

-- The middle of a group, and its lowest point.
local function getMiddle(group)
	local lists, middle, bottom = getCornerLists(group), {}, nil
	for index = 1, 3 do
		local low, high = EditorMath.getReach(lists, WORLD_AXES[index])
		middle[index] = (low + high) / 2
		bottom = low
	end
	return middle, bottom
end

-- The point that a selection moves from and turns around. A single object turns around its own position, which is the
-- hinge of a door for example.
local function getPivot(tool)
	local group = getPieces()
	if #group == 1 and tool == "turn" then
		return { group[1].entry.x, group[1].entry.y, group[1].entry.z }
	end
	return (getMiddle(group))
end

function EditorTools.getSelectionMiddle()
	local group = getPieces()
	return #group > 0 and getMiddle(group) or nil
end

-- The directions of the arrows: those of the map, or those of the object that was selected last.
local function getDirections()
	local group = getPieces()
	local last = group[#group]
	if Editor.followsObject and last then
		return EditorMath.getAxes(last.entry.rx, last.entry.ry, last.entry.rz)
	end
	return WORLD_AXES
end

-- CHANGING THE SELECTION

local function isSame(entry, other)
	for field, value in pairs(entry) do
		if other[field] ~= value then
			return false
		end
	end
	return true
end

-- Changes all selected entries as one step. The function gets an entry and its key, and returns the new entry.
function EditorTools.changeSelection(getNew)
	local changes = {}
	for _, key in ipairs(Editor.selection) do
		local entry = EditorMap.get(key)
		local new = entry and getNew(entry, key)
		if new and not isSame(entry, new) then
			table.insert(changes, { key, new })
		end
	end
	EditorMap.change(changes)
	EditorTools.refresh()
	EditorPanel.refresh()
end

function EditorTools.moveSelection(x, y, z)
	EditorTools.changeSelection(function(entry)
		return EditorMath.change(entry, { x = entry.x + x, y = entry.y + y, z = entry.z + z })
	end)
end

function EditorTools.turnSelection(axisIndex, angle)
	local pivot = getPivot("turn")
	EditorTools.changeSelection(function(entry)
		return EditorMath.turnEntry(entry, pivot, WORLD_AXES[axisIndex], angle)
	end)
end

-- If something can be removed twice, it was still there after the first time. That happens to things that were knocked
-- over, because they are not where the game keeps them. So the second time takes a wider area.
local function getRemovalRadius(building)
	for _, entry in pairs(EditorMap.getAll()) do
		if entry.kind == "removal" and entry.model == building.model
			and getDistanceBetweenPoints3D(entry.x, entry.y, entry.z, building.x, building.y, building.z) < REMOVAL_RADIUS then
			return WIDE_REMOVAL_RADIUS
		end
	end
	return REMOVAL_RADIUS
end

-- Deletes objects, removes a building of the game, or brings a removed one back.
function EditorTools.deleteSelection()
	local target = Editor.target
	if target then
		if target.element then
			return
		end
		local building = target.entry
		local radius = isElement(Editor.ghost) and getElementRadius(Editor.ghost) or 0
		local key = EditorMap.getNewKey()
		EditorMap.change({ { key, {
			kind = "removal", model = building.model, x = building.x, y = building.y, z = building.z,
			rx = building.rx, ry = building.ry, rz = building.rz,
			radius = getRemovalRadius(building),
			lodModel = target.lodModel, lodRadius = target.lodModel > 0 and math.max(MIN_LOD_RADIUS, radius) or 0,
			interior = -1,
		} } })
		EditorTools.select({})
		return
	end

	local changes = {}
	for _, key in ipairs(Editor.selection) do
		table.insert(changes, { key, false })
	end
	EditorMap.change(changes)
	EditorTools.select({})
end

function EditorTools.undo()
	local keys = EditorMap.undo()
	if keys then
		EditorTools.select(keys)
	end
end

function EditorTools.redo()
	local keys = EditorMap.redo()
	if keys then
		EditorTools.select(keys)
	end
end

-- PLACING: a group of new objects hangs on the cursor until a click puts it down.

function EditorTools.stopPlacing()
	if Editor.carry then
		for _, piece in ipairs(Editor.carry.pieces) do
			if isElement(piece.element) then
				destroyElement(piece.element)
			end
		end
		Editor.carry = nil
		EditorPanel.refresh()
	end
end

-- Returns whether all the models exist.
function EditorTools.startPlacing(entries)
	EditorTools.stopPlacing()
	local carry = { pieces = {} }
	Editor.carry = carry
	for index, entry in ipairs(entries) do
		local element = EditorMap.createElement(entry)
		if not element then
			EditorTools.stopPlacing()
			return false
		end
		setElementCollisionsEnabled(element, false)
		carry.pieces[index] = { entry = entry, element = element }
	end
	EditorTools.select({})
	return true
end

function EditorTools.copy()
	local copied = {}
	if Editor.target then
		table.insert(copied, Editor.target.entry)
	elseif EditorTools.getSelectionKind() == "object" then
		for _, key in ipairs(Editor.selection) do
			table.insert(copied, EditorMap.get(key))
		end
	end
	if #copied > 0 then
		Editor.clipboard = copied
	end
	return #copied > 0
end

function EditorTools.paste()
	if Editor.clipboard then
		local entries = {}
		for index, entry in ipairs(Editor.clipboard) do
			entries[index] = EditorMath.change(entry, { interior = Editor.interior, dimension = Editor.dimension })
		end
		EditorTools.startPlacing(entries)
	end
end

-- What a moving group can line up with.
local function getNeighbours(group, x, y, z, isMoving)
	local neighbours = {}
	local last = group[#group].entry
	local movingAxes, movingCorners = EditorMath.getAxes(last.rx, last.ry, last.rz), getCornerLists(group)
	for key, entry in pairs(EditorMap.getAll()) do
		local element = EditorMap.getElement(key)
		if element and not isMoving[key] and getDistanceBetweenPoints3D(x, y, z, entry.x, entry.y, entry.z) <= NEIGHBOUR_DISTANCE then
			local box, isKnown = EditorMap.getBox(element, entry.model)
			local neighbour = isKnown and EditorMath.getNeighbour(EditorMath.getAxes(entry.rx, entry.ry, entry.rz),
				EditorMath.getCorners(entry, box), movingAxes, movingCorners)
			if neighbour then
				table.insert(neighbours, neighbour)
				if #neighbours == MAX_NEIGHBOURS then
					break
				end
			end
		end
	end
	return neighbours
end

local function getPointUnderCursor(cursorX, cursorY)
	local x, y, z, aimX, aimY, aimZ = EditorCamera.getRay(cursorX, cursorY)
	local isHit, hitX, hitY, hitZ = processLineOfSight(x, y, z,
		x + aimX * VIEW_DISTANCE, y + aimY * VIEW_DISTANCE, z + aimZ * VIEW_DISTANCE, true, false, false, true, true)
	if isHit then
		return hitX, hitY, hitZ
	end
	return x + aimX * PLACE_DISTANCE, y + aimY * PLACE_DISTANCE, z + aimZ * PLACE_DISTANCE
end

-- How far a group has to move to stand on the spot under the cursor. The spot is remembered in "near", together with
-- the neighbours around it.
local function getMoveToCursor(group, near, isMoving, cursorX, cursorY)
	local x, y, z = getPointUnderCursor(cursorX, cursorY)
	local middle, bottom = getMiddle(group)
	local moved, isInLine = { x - middle[1], y - middle[2], z - bottom }, false
	if EditorCamera.isAltHeld() then
		return moved
	end
	if Editor.linesUp then
		if not near.spot or getDistanceBetweenPoints3D(x, y, z, unpack(near.spot)) > NEIGHBOUR_DISTANCE / 4 then
			near.spot = { x, y, z }
			near.neighbours = getNeighbours(group, x, y, z, isMoving)
		end
		moved, isInLine = EditorMath.fitFreely(near.neighbours, moved, FIT_REACH)
	end
	if not isInLine and Editor.moveStep > 0 then
		moved[1] = EditorMath.round(x, Editor.moveStep) - middle[1]
		moved[2] = EditorMath.round(y, Editor.moveStep) - middle[2]
	end
	return moved
end

local function shift(entry, moved)
	return EditorMath.change(entry, { x = entry.x + moved[1], y = entry.y + moved[2], z = entry.z + moved[3] })
end

local function updateCarry(cursorX, cursorY)
	local carry = Editor.carry
	local isKnown = true
	for _, piece in ipairs(carry.pieces) do
		local box, isBoxKnown = EditorMap.getBox(piece.element, piece.entry.model)
		piece.corners = EditorMath.getCorners(piece.entry, box)
		isKnown = isKnown and isBoxKnown
	end
	if not isKnown then
		carry.spot = nil
	end
	local moved = getMoveToCursor(carry.pieces, carry, {}, cursorX, cursorY)
	for _, piece in ipairs(carry.pieces) do
		piece.placed = shift(piece.entry, moved)
		EditorMap.place(piece.element, piece.placed)
	end
end

function EditorTools.turnCarry(notches)
	local carry = Editor.carry
	local middle = getMiddle(carry.pieces)
	local angle = notches * (Editor.turnStep > 0 and Editor.turnStep or CARRY_TURN)
	for _, piece in ipairs(carry.pieces) do
		piece.entry = EditorMath.turnEntry(piece.entry, middle, WORLD_AXES[3], angle)
	end
	carry.spot = nil
end

local function putDown()
	local carry = Editor.carry
	if EditorMap.getCount() + #carry.pieces > MapEditor.MAX_ENTRIES then
		outputChatBox("A map can have " .. MapEditor.MAX_ENTRIES .. " objects at most. Put the rest in a second map.", 255, 0, 0)
		return
	end
	local changes, keys = {}, {}
	for index, piece in ipairs(carry.pieces) do
		keys[index] = EditorMap.getNewKey()
		changes[index] = { keys[index], piece.placed }
	end
	EditorMap.change(changes)
	if EditorCamera.isShiftHeld() then
		carry.spot = nil -- the one just placed is a neighbour now
		EditorPanel.refresh()
	else
		EditorTools.stopPlacing()
		EditorTools.select(keys, true)
	end
end

-- THE CURSOR

local function getScreenPoint(x, y, z)
	return getScreenFromWorldPosition(x, y, z, 1000, false)
end

local function getDotUnderCursor(kind, cursorX, cursorY)
	local best, bestDistance = nil, PICK_DISTANCE
	for _, key in ipairs(dots) do
		local entry = EditorMap.get(key)
		if entry and entry.kind == kind then
			local x, y = getScreenPoint(entry.x, entry.y, entry.z)
			local distance = x and getDistanceBetweenPoints2D(x, y, cursorX, cursorY)
			if distance and distance <= bestDistance then
				best, bestDistance = key, distance
			end
		end
	end
	return best
end

-- What is under the cursor: the key of an entry, or a target, or nothing.
local function pick(cursorX, cursorY)
	local removal = getDotUnderCursor("removal", cursorX, cursorY)
	if removal then
		return removal
	end

	local startX, startY, startZ, aimX, aimY, aimZ = EditorCamera.getRay(cursorX, cursorY)
	local isHit, _, _, _, element, _, _, _, _, _, _, model, x, y, z, rx, ry, rz, lodModel = processLineOfSight(startX, startY, startZ,
		startX + aimX * VIEW_DISTANCE, startY + aimY * VIEW_DISTANCE, startZ + aimZ * VIEW_DISTANCE,
		true, false, false, true, true, false, false, false, nil, true)
	local key = element and EditorMap.getKey(element) or getDotUnderCursor("object", cursorX, cursorY)
	if key then
		return key
	end

	local entry = { kind = "object", scale = 1, alpha = 255, solid = true, breakable = false, doublesided = false }
	if isElement(element) then
		if getElementType(element) ~= "object" then
			return nil
		end
		entry.model = getElementModel(element)
		entry.x, entry.y, entry.z = getElementPosition(element)
		entry.rx, entry.ry, entry.rz = getElementRotation(element)
		entry.scale = getObjectScale(element) or 1
		return nil, { element = element, entry = entry }
	elseif isHit and model and model > 0 then
		entry.model, entry.x, entry.y, entry.z = model, x, y, z
		entry.rx, entry.ry, entry.rz = EditorMath.getShortAngle(rx), EditorMath.getShortAngle(ry), EditorMath.getShortAngle(rz)
		return nil, { lodModel = lodModel or 0, entry = entry }
	end
end

-- ARROWS AND RINGS

-- Longer when further away, so that they keep the same size on screen.
local function getHandleLength(point)
	local x, y, z = getCameraMatrix()
	return getDistanceBetweenPoints3D(x, y, z, point[1], point[2], point[3]) * 0.15
end

local function getArrow(axisIndex, pivot)
	local direction, length = getDirections()[axisIndex], getHandleLength(pivot)
	local function getEnd(part)
		return getScreenPoint(pivot[1] + direction[1] * length * part, pivot[2] + direction[2] * length * part, pivot[3] + direction[3] * length * part)
	end
	local startX, startY = getEnd(0.2)
	local endX, endY = getEnd(1)
	if startX and endX then
		return startX, startY, endX, endY
	end
end

-- The line a ring turns around, and two directions in the plane of the ring.
local function getRing(axisIndex)
	local directions = getDirections()
	return { directions[axisIndex], directions[axisIndex % 3 + 1], directions[(axisIndex + 1) % 3 + 1] }
end

local function getRingPoints(axisIndex, pivot)
	local ring, radius, points = getRing(axisIndex), getHandleLength(pivot), {}
	for step = 0, 36 do
		local cos, sin = math.cos(math.rad(step * 10)) * radius, math.sin(math.rad(step * 10)) * radius
		local x, y = getScreenPoint(
			pivot[1] + ring[2][1] * cos + ring[3][1] * sin,
			pivot[2] + ring[2][2] * cos + ring[3][2] * sin,
			pivot[3] + ring[2][3] * cos + ring[3][3] * sin)
		points[step] = x and { x, y }
	end
	return points
end

local function getDistanceToSegment(x, y, startX, startY, endX, endY)
	local dx, dy = endX - startX, endY - startY
	local lengthSquared = dx * dx + dy * dy
	local part = lengthSquared > 0 and ((x - startX) * dx + (y - startY) * dy) / lengthSquared or 0
	part = math.max(0, math.min(1, part))
	return getDistanceBetweenPoints2D(x, y, startX + dx * part, startY + dy * part)
end

local function getAxisUnderCursor(cursorX, cursorY)
	if EditorTools.getSelectionKind() ~= "object" or #getPieces() == 0 then
		return nil
	end
	local pivot = getPivot(Editor.tool)
	local best, bestDistance = nil, PICK_DISTANCE
	for index = 1, 3 do
		local distance = math.huge
		if Editor.tool == "move" then
			local startX, startY, endX, endY = getArrow(index, pivot)
			distance = startX and getDistanceToSegment(cursorX, cursorY, startX, startY, endX, endY) or math.huge
		else
			local points = getRingPoints(index, pivot)
			for step = 1, 36 do
				local from, to = points[step - 1], points[step]
				if from and to then
					distance = math.min(distance, getDistanceToSegment(cursorX, cursorY, from[1], from[2], to[1], to[2]))
				end
			end
		end
		if distance <= bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

-- How far along a line the cursor points: the spot on the line closest to the line from the camera through the
-- cursor. Nil when looking straight along it.
local function getPositionOnLine(origin, direction, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, aimX, aimY, aimZ = EditorCamera.getRay(cursorX, cursorY)
	local aim, offset = { aimX, aimY, aimZ }, { origin[1] - cameraX, origin[2] - cameraY, origin[3] - cameraZ }
	local alignment = EditorMath.dot(direction, aim)
	local divisor = 1 - alignment * alignment
	if divisor < 0.001 then
		return nil
	end
	return (alignment * EditorMath.dot(aim, offset) - EditorMath.dot(direction, offset)) / divisor
end

-- The angle on a ring that the cursor points at, in degrees. Nil when looking at the ring from the side.
local function getAngleOnRing(origin, ring, cursorX, cursorY)
	local cameraX, cameraY, cameraZ, aimX, aimY, aimZ = EditorCamera.getRay(cursorX, cursorY)
	local aim, offset = { aimX, aimY, aimZ }, { cameraX - origin[1], cameraY - origin[2], cameraZ - origin[3] }
	local slope = EditorMath.dot(ring[1], aim)
	if math.abs(slope) < 0.05 then
		return nil
	end
	local distance = -EditorMath.dot(ring[1], offset) / slope
	local point = { offset[1] + aim[1] * distance, offset[2] + aim[2] * distance, offset[3] + aim[3] * distance }
	return math.deg(math.atan2(EditorMath.dot(ring[3], point), EditorMath.dot(ring[2], point)))
end

-- DRAGGING: the objects move along, and become one step to undo when the mouse button is released.

local function startDrag(axisIndex, update)
	local drag = { axis = axisIndex, update = update }
	function drag.set(getNew)
		drag.now = {}
		for _, key in ipairs(Editor.selection) do
			drag.now[key] = getNew(EditorMap.get(key))
			local element = EditorMap.getElement(key)
			if element then
				EditorMap.place(element, drag.now[key])
			end
		end
		EditorTools.refresh()
		EditorPanel.refreshValues()
	end
	Editor.drag = drag
end

local function startMoving(axisIndex, cursorX, cursorY)
	local origin, direction = getPivot("move"), getDirections()[axisIndex]
	local grabbedAt = getPositionOnLine(origin, direction, cursorX, cursorY)
	if not grabbedAt then
		return
	end
	local neighbours = getNeighbours(getPieces(), origin[1], origin[2], origin[3], Editor.selected)
	startDrag(axisIndex, function(x, y)
		local at = getPositionOnLine(origin, direction, x, y)
		if not at then
			return
		end
		local distance = at - grabbedAt
		if not EditorCamera.isAltHeld() then
			local fit = Editor.linesUp and EditorMath.fitAlongLine(neighbours, direction, distance, FIT_REACH)
			if fit then
				distance = distance + fit
			elseif Editor.moveStep > 0 then
				distance = EditorMath.round(distance, Editor.moveStep)
			end
		end
		Editor.drag.set(function(entry)
			return shift(entry, { direction[1] * distance, direction[2] * distance, direction[3] * distance })
		end)
	end)
end

local function startTurning(axisIndex, cursorX, cursorY)
	local origin, ring = getPivot("turn"), getRing(axisIndex)
	local last = getAngleOnRing(origin, ring, cursorX, cursorY)
	if not last then
		return
	end

	-- An object that stands upright snaps to 0, 15, 30 degrees and so on, and not to steps from where it was.
	local start = 0
	local group = getPieces()
	local first = group[1].entry
	if #group == 1 and math.abs(ring[1][3]) > 0.999 and math.abs(first.rx) < 0.01 and math.abs(first.ry) < 0.01 then
		start = first.rz * (ring[1][3] > 0 and 1 or -1)
	end

	local turned = 0
	startDrag(axisIndex, function(x, y)
		local angle = getAngleOnRing(origin, ring, x, y)
		if not angle then
			return
		end
		turned = turned + EditorMath.getShortAngle(angle - last)
		last = angle
		local result = turned
		if Editor.turnStep > 0 and not EditorCamera.isAltHeld() then
			result = EditorMath.round(start + turned, Editor.turnStep) - start
		end
		Editor.drag.set(function(entry)
			return EditorMath.turnEntry(entry, origin, ring[1], result)
		end)
	end)
end

local function setSelectionSolid(isSolid)
	for _, key in ipairs(Editor.selection) do
		local element = EditorMap.getElement(key)
		if element then
			setElementCollisionsEnabled(element, isSolid)
		end
	end
end

-- Dragging the objects themselves instead of an arrow moves them over the ground.
local function startSliding()
	local group, near = getPieces(), {}
	setSelectionSolid(false)
	startDrag(nil, function(x, y)
		local moved = getMoveToCursor(group, near, Editor.selected, x, y)
		Editor.drag.set(function(entry)
			return shift(entry, moved)
		end)
	end)
	Editor.drag.isSliding = true
end

local function finishDrag()
	local drag = Editor.drag
	if drag.isSliding then
		setSelectionSolid(true)
	end
	Editor.drag = nil
	EditorTools.changeSelection(function(entry, key)
		return drag.now and drag.now[key] or entry
	end)
end

-- SELECTING

local function click(cursorX, cursorY)
	local key, target = pick(cursorX, cursorY)
	local isAdding = EditorCamera.isCtrlHeld()
	if key and isAdding and EditorTools.getSelectionKind() == EditorMap.get(key).kind then
		local keys = {}
		for _, other in ipairs(Editor.selection) do
			if other ~= key then
				table.insert(keys, other)
			end
		end
		if not Editor.selected[key] then
			table.insert(keys, key)
		end
		EditorTools.select(keys)
	elseif key then
		EditorTools.select({ key })
	elseif not isAdding then
		selectTarget(target)
	end
end

local function selectInBox(startX, startY, endX, endY)
	local keys = {}
	if EditorCamera.isCtrlHeld() and EditorTools.getSelectionKind() == "object" then
		for _, key in ipairs(Editor.selection) do
			table.insert(keys, key)
		end
	end
	local left, right = math.min(startX, endX), math.max(startX, endX)
	local top, bottom = math.min(startY, endY), math.max(startY, endY)
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	for key, entry in pairs(EditorMap.getAll()) do
		if entry.kind == "object" and getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, entry.x, entry.y, entry.z) <= VIEW_DISTANCE then
			local x, y = getScreenPoint(entry.x, entry.y, entry.z)
			if x and x >= left and x <= right and y >= top and y <= bottom then
				table.insert(keys, key)
			end
		end
	end
	EditorTools.select(keys)
end

function EditorTools.onMouseDown(cursorX, cursorY)
	if Editor.carry then
		updateCarry(cursorX, cursorY)
		putDown()
		return
	end
	local axis = getAxisUnderCursor(cursorX, cursorY)
	if axis and Editor.tool == "move" then
		startMoving(axis, cursorX, cursorY)
	elseif axis then
		startTurning(axis, cursorX, cursorY)
	end
	if Editor.drag then
		Editor.drag.cursorX, Editor.drag.cursorY = cursorX, cursorY -- a click alone changes nothing
	else
		Editor.press = { x = cursorX, y = cursorY }
	end
end

local function updateMouse(cursorX, cursorY)
	local isDown = getKeyState("mouse1")
	local press, drag = Editor.press, Editor.drag
	if drag then
		if not isDown then
			finishDrag()
		elseif cursorX ~= drag.cursorX or cursorY ~= drag.cursorY then
			drag.cursorX, drag.cursorY = cursorX, cursorY
			drag.update(cursorX, cursorY)
		end
	elseif press then
		if not press.isBox and getDistanceBetweenPoints2D(press.x, press.y, cursorX, cursorY) > DRAG_START then
			local key = pick(press.x, press.y)
			if key and Editor.selected[key] and EditorTools.getSelectionKind() == "object" then
				Editor.press = nil
				startSliding()
				return
			end
			press.isBox = true
		end
		if not isDown then
			Editor.press = nil
			if press.isBox then
				selectInBox(press.x, press.y, cursorX, cursorY)
			else
				click(press.x, press.y)
			end
		end
	end
end

-- Lets go of everything the mouse is doing.
function EditorTools.release()
	if Editor.drag then
		finishDrag()
	end
	Editor.press = nil
end

-- DRAWING

local function drawText(text, x, y, color, alignX)
	dxDrawText(text, x + 1, y + 1, x + 1, y + 1, tocolor(0, 0, 0), 1, "default-bold", alignX)
	dxDrawText(text, x, y, x, y, color, 1, "default-bold", alignX)
end

-- A line between two points in the world, drawn on the screen so that nothing in the world can hide it.
local function drawVisibleLine(view, from, to, color, width)
	-- What is behind the camera has no place on the screen, so the line is cut off just in front of it.
	local nearest = 0.3
	local function getDepth(point)
		return (point[1] - view.x) * view.lookX + (point[2] - view.y) * view.lookY + (point[3] - view.z) * view.lookZ
	end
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

local function drawOutline(view, corners, color, width)
	for _, edge in ipairs(BOX_EDGES) do
		drawVisibleLine(view, corners[edge[1]], corners[edge[2]], color, width)
	end
end

local function getView()
	local x, y, z, lookX, lookY, lookZ = getCameraMatrix()
	lookX, lookY, lookZ = lookX - x, lookY - y, lookZ - z
	local length = math.sqrt(lookX * lookX + lookY * lookY + lookZ * lookZ)
	return { x = x, y = y, z = z, lookX = lookX / length, lookY = lookY / length, lookZ = lookZ / length }
end

local function updateDots()
	if getTickCount() - dotsUpdatedAt < 500 then
		return
	end
	dotsUpdatedAt = getTickCount()
	EditorTools.refresh() -- the size of a model may be known by now
	local x, y, z = getCameraMatrix()
	local near = {}
	for key, entry in pairs(EditorMap.getAll()) do
		local distance = getDistanceBetweenPoints3D(x, y, z, entry.x, entry.y, entry.z)
		if distance <= DOT_DISTANCE then
			table.insert(near, { key = key, distance = distance })
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	dots = {}
	for index = 1, math.min(#near, MAX_DOTS) do
		dots[index] = near[index].key
	end
end

-- White for the objects of this map, and a red cross for what was removed.
local function drawDots()
	for _, key in ipairs(dots) do
		local entry = EditorMap.get(key)
		local x, y
		if entry then
			x, y = getScreenPoint(entry.x, entry.y, entry.z)
		end
		if x and entry.kind == "removal" then
			local color = Editor.selected[key] and tocolor(255, 255, 120) or tocolor(255, 70, 70)
			dxDrawLine(x - 6, y - 6, x + 6, y + 6, color, 3)
			dxDrawLine(x - 6, y + 6, x + 6, y - 6, color, 3)
		elseif x and not Editor.selected[key] then
			dxDrawRectangle(x - 3, y - 3, 6, 6, tocolor(0, 0, 0, 160))
			dxDrawRectangle(x - 2, y - 2, 4, 4, tocolor(255, 255, 255, 200))
		end
	end
end

local function drawAxes(cursorX, cursorY)
	local pivot = getPivot(Editor.tool)
	local active = Editor.drag and Editor.drag.axis
	if not Editor.drag and not Editor.press and cursorX then
		active = getAxisUnderCursor(cursorX, cursorY)
	end
	for index = 1, 3 do
		local color = index == active and tocolor(255, 255, 120) or tocolor(unpack(AXIS_COLORS[index]))
		local width = index == active and 5 or 3
		if Editor.tool == "move" then
			local startX, startY, endX, endY = getArrow(index, pivot)
			if startX then
				dxDrawLine(startX, startY, endX, endY, color, width)
				dxDrawRectangle(endX - 5, endY - 5, 10, 10, color)
				drawText(({ "X", "Y", "Z" })[index], endX + 9, endY - 7, color, "left")
			end
		else
			local points = getRingPoints(index, pivot)
			for step = 1, 36 do
				local from, to = points[step - 1], points[step]
				if from and to then
					dxDrawLine(from[1], from[2], to[1], to[2], color, width)
				end
			end
		end
	end
end

local function drawSelection(cursorX, cursorY)
	local view = getView()
	local group = getPieces()
	for index = 1, math.min(#group, MAX_OUTLINES) do
		drawOutline(view, group[index].corners, tocolor(255, 255, 120, 220), 2)
	end
	if #group > 0 then
		drawAxes(cursorX, cursorY)
	end

	local entry, element, color
	if Editor.target then
		entry, element = Editor.target.entry, Editor.target.element or Editor.ghost
		color = Editor.target.element and tocolor(170, 170, 170, 220) or tocolor(255, 160, 60, 230)
	elseif EditorTools.getSelectionKind() == "removal" then
		entry, element = EditorMap.get(Editor.selection[1]), Editor.ghost
		color = tocolor(255, 70, 70, 230)
	end
	if entry and isElement(element) then
		drawOutline(view, EditorMath.getCorners(entry, EditorMap.getBox(element, entry.model)), color, 2)
	end
end

-- Every frame. Without a cursor position, the cursor is over a window.
function EditorTools.update(cursorX, cursorY, worldX, worldY)
	if Editor.carry then
		local width, height = guiGetScreenSize()
		updateCarry(worldX or width / 2, worldY or height / 2)
	elseif cursorX then
		updateMouse(cursorX, cursorY)
	end
	updateDots()
	drawDots()
	drawSelection(worldX, worldY)

	local press = Editor.press
	if press and press.isBox and cursorX then
		dxDrawRectangle(press.x, press.y, cursorX - press.x, cursorY - press.y, tocolor(255, 255, 120, 40))
		for _, line in ipairs({ { press.x, press.y, cursorX, press.y }, { cursorX, press.y, cursorX, cursorY },
			{ cursorX, cursorY, press.x, cursorY }, { press.x, cursorY, press.x, press.y } }) do
			dxDrawLine(line[1], line[2], line[3], line[4], tocolor(255, 255, 120, 220), 1)
		end
	end
end

EditorTools.drawText = drawText
EditorTools.getShown = getShown
