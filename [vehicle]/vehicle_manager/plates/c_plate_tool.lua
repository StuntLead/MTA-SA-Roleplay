--[[
	Placing number plates in the vehicle library, on the 3D vehicle: with the mouse, the arrow keys or the buttons. Saving
	puts them on every vehicle of this model.
]]

local UI, COLORS = LibraryUI, LibraryUI.COLORS
local LIMITS = VehiclePlates.LIMITS
local SAMPLE_START = { width = 0.42, lean = 0, turn = 0, shape = "normal", part = "body" }
local START_HEIGHT = 0.4 -- of the height of the vehicle
local ROW = 46
local HOLD_DELAY, HOLD_GROWTH, HOLD_MOST = 300, 2.5, 10 -- ms, and how much faster a held button gets
local KEY_SPEED, FAST, SLOW = 0.06, 5, 0.2 -- metres per second, Shift and Ctrl
local MAGNET = 0.015 -- metres, so that it's easy to find the middle
local GRAB_SPACE = 0.04 -- metres around the plate where the mouse still takes it
local FLAT_VIEW = 0.35 -- below this the camera looks along the plate and not at it

-- step: one click. speed: per second while the button is held. drag: per unit that the mouse moves on the value.
local ROWS = {
	{ key = "x", name = "Left and right", step = 0.002, speed = 0.03, drag = 0.001 },
	{ key = "z", name = "Height", step = 0.002, speed = 0.03, drag = 0.001 },
	{ key = "y", name = "In and out", step = 0.002, speed = 0.03, drag = 0.001 },
	{ key = "lean", name = "Lean back", step = 0.5, speed = 6, drag = 0.2 },
	{ key = "turn", name = "Turn", step = 0.5, speed = 6, drag = 0.2 },
	{ key = "width", name = "Size", step = 0.005, speed = 0.05, drag = 0.001 },
}
local KEYS = { { "arrow_r", "x", 1 }, { "arrow_l", "x", -1 }, { "arrow_u", "z", 1 }, { "arrow_d", "z", -1 }, { "pgup", "y", 1 }, { "pgdn", "y", -1 } }
local SIDE_NAMES = { rear = "Rear plate", front = "Front plate" }
local SHAPES = { { "normal", "Normal" }, { "long", "Long and flat" } }
local PARTS = { { "body", "Body" }, { "boot", "Boot lid" }, { "bumper", "Bumper" } }

local tool -- while the page is open: { entry, side, places, removed, view, isNew, isChanged, isLeaving, isSaving, message, tick }

local function close()
	VehiclePlates.setPreview()
	LibraryStudio.look()
	tool = nil
end

local function leave()
	if tool.isChanged and not tool.isLeaving then
		tool.isLeaving = true
		return UI.playSound(false)
	end
	VehicleLibrary.setPage()
end

local function getPlace()
	return tool.places[tool.side]
end

local function setChanged()
	tool.isChanged, tool.isLeaving, tool.message = true, false, nil
end

-- After something else than the position has changed
local function updatePreview()
	VehiclePlates.setPreview(LibraryStudio.getVehicle(), tool.places)
end

---- Where it is

local function clamp(key, value)
	return math.max(LIMITS[key][1], math.min(LIMITS[key][2], value))
end

-- "Right" and "out" are for somebody who stands in front of the plate.
local function getSign(key)
	return (key == "x" and tool.side == "front" or key == "y" and tool.side == "rear") and -1 or 1
end

local function move(key, amount)
	local place = getPlace()
	if place then
		place[key] = clamp(key, place[key] + amount * getSign(key))
		setChanged()
	end
end

local function getStart(side)
	local x1, y1, z1, _, y2, z2 = getElementBoundingBox(LibraryStudio.getVehicle())
	local place = { x = 0, y = clamp("y", side == "rear" and y1 or y2), z = clamp("z", z1 + (z2 - z1) * START_HEIGHT) }
	for key, value in pairs(SAMPLE_START) do
		place[key] = value
	end
	return place
end

local function look(view)
	local place = getPlace() or getStart(tool.side)
	local turn = tool.side == "rear" and 0 or 180
	tool.view = view
	if view == "far" then
		LibraryStudio.look(turn + 30, 0.16)
	else
		LibraryStudio.look(view == "side" and turn + 90 or turn, view == "side" and 0.02 or 0.1, { place.x, place.y, place.z }, view == "side" and 2 or 3.2)
	end
end

local function setSide(side)
	tool.side = side
	look("near")
end

local function togglePlate()
	local side = tool.side
	if tool.places[side] then
		tool.removed[side], tool.places[side] = tool.places[side], nil
	else
		tool.places[side] = tool.removed[side] or getStart(side)
	end
	setChanged()
	updatePreview()
	look("near")
end

---- The mouse on the vehicle

local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function toVehicle(x, y, z)
	local matrix = getElementMatrix(LibraryStudio.getVehicle(), false)
	local offset = { x - matrix[4][1], y - matrix[4][2], z - matrix[4][3] }
	return { dot(offset, matrix[1]), dot(offset, matrix[2]), dot(offset, matrix[3]) }
end

-- Where the camera is and where the cursor points to, in the space of the vehicle
local function getRay()
	local cursorX, cursorY = getCursorPosition()
	if not cursorX then
		return
	end
	local width, height = guiGetScreenSize()
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local start = toVehicle(cameraX, cameraY, cameraZ)
	local target = toVehicle(getWorldFromScreenPosition(cursorX * width, cursorY * height, 10))
	local direction = { target[1] - start[1], target[2] - start[2], target[3] - start[3] }
	local length = math.sqrt(dot(direction, direction))
	return start, { direction[1] / length, direction[2] / length, direction[3] / length }
end

-- Where the cursor hits the plane through this point
local function getHit(point, normal)
	local start, direction = getRay()
	local facing = start and dot(direction, normal) or 0
	if math.abs(facing) < 0.05 then
		return
	end
	local distance = dot({ point[1] - start[1], point[2] - start[2], point[3] - start[3] }, normal) / facing
	return distance > 0 and { start[1] + direction[1] * distance, start[2] + direction[2] * distance, start[3] + direction[3] * distance } or nil
end

-- From behind, the plate moves along its own surface. From the side it moves in and out, and up and down.
local function press()
	local place = getPlace()
	if not place or tool.isSaving then
		return false
	end
	local frame = VehiclePlates.getFrame(place, tool.side)
	local _, direction = getRay()
	if not direction then
		return false
	end
	local normal, isFlat = frame.normal, math.abs(dot(direction, frame.normal)) < FLAT_VIEW
	if isFlat then
		normal = math.abs(direction[1]) > math.abs(direction[3]) and { 1, 0, 0 } or { 0, 0, 1 }
	end
	local hit = getHit(frame.middle, normal)
	if not hit then
		return false
	end
	local offset = { hit[1] - place.x, hit[2] - place.y, hit[3] - place.z }
	local right, up = math.abs(dot(offset, frame.right)), math.abs(dot(offset, frame.up))
	if isFlat and dot(offset, offset) > (frame.height / 2 + GRAB_SPACE * 2) ^ 2 or not isFlat and (right > frame.width / 2 + GRAB_SPACE or up > frame.height / 2 + GRAB_SPACE) then
		return false
	end
	local point = frame.middle
	UI.drag(function()
		local newHit = getHit(point, normal)
		if newHit and tool and getPlace() == place then
			local x = newHit[1] - offset[1]
			place.x, place.y, place.z = clamp("x", math.abs(x) < MAGNET and 0 or x), clamp("y", newHit[2] - offset[2]), clamp("z", newHit[3] - offset[3])
			setChanged()
		end
	end)
	return true
end

-- The outline can be seen through the vehicle, so that a plate that is too deep isn't lost.
local function drawOutline()
	local place = getPlace()
	local frame = VehiclePlates.getFrame(place, tool.side)
	local matrix = getElementMatrix(LibraryStudio.getVehicle(), false)
	local corners = {}
	for index, corner in ipairs({ { -1, 1 }, { 1, 1 }, { 1, -1 }, { -1, -1 } }) do
		local point = {}
		for axis = 1, 3 do
			point[axis] = frame.middle[axis] + frame.right[axis] * corner[1] * frame.width / 2 + frame.up[axis] * corner[2] * frame.height / 2
		end
		local world = {}
		for axis = 1, 3 do
			world[axis] = matrix[4][axis] + point[1] * matrix[1][axis] + point[2] * matrix[2][axis] + point[3] * matrix[3][axis]
		end
		local x, y = getScreenFromWorldPosition(world[1], world[2], world[3], 0.5)
		if not x then
			return
		end
		corners[index] = { x, y }
	end
	local color = tocolor(COLORS.accent[1], COLORS.accent[2], COLORS.accent[3], 200)
	for index, corner in ipairs(corners) do
		local following = corners[index % 4 + 1]
		dxDrawLine(corner[1], corner[2], following[1], following[2], color, 1.5)
	end
end

---- Keys

local function moveWithKeys()
	local now = getTickCount()
	local seconds = math.min(100, now - tool.tick) / 1000
	tool.tick = now
	if tool.isSaving or not getPlace() then
		return
	end
	local speed = KEY_SPEED * ((getKeyState("lshift") or getKeyState("rshift")) and FAST or (getKeyState("lctrl") or getKeyState("rctrl")) and SLOW or 1)
	for _, key in ipairs(KEYS) do
		if getKeyState(key[1]) then
			move(key[2], key[3] * speed * seconds)
		end
	end
end

---- The page

-- A click moves it one step. The longer the button is held, the faster it goes.
local function hold(row, direction)
	return function()
		move(row.key, row.step * direction)
		local start, last = getTickCount(), getTickCount()
		UI.drag(function()
			local now = getTickCount()
			local held = now - start - HOLD_DELAY
			if tool and held > 0 then
				move(row.key, row.speed * direction * math.min(HOLD_MOST, 1 + held / 1000 * HOLD_GROWTH) * (now - last) / 1000)
			end
			last = now
		end)
	end
end

local function getValueText(row, place)
	local value = place[row.key] * getSign(row.key)
	if row.key == "x" then
		return math.abs(value) < 0.0005 and "in the middle" or ("%.1f cm %s"):format(math.abs(value) * 100, value > 0 and "right" or "left")
	elseif row.key == "z" then
		return ("%.1f cm above the ground"):format((value + LibraryStudio.getBottom()) * 100)
	elseif row.key == "lean" or row.key == "turn" then
		return ("%.1f degrees"):format(value)
	end
	return ("%.1f cm"):format(value * 100)
end

local function drawRow(row, place, x, y, width)
	UI.text(row.name, x, y, 130, 36, COLORS.soft, 11)
	local left = x + 134
	UI.button("-", left, y, 44, 36, hold(row, -1))
	UI.button("+", x + width - 44, y, 44, 36, hold(row, 1))
	local boxX, boxWidth = left + 52, width - 134 - 104
	local isHovered = UI.area(boxX, y, boxWidth, 36, function(cursorX)
		local last = cursorX
		UI.drag(function(newX)
			if tool and newX ~= last then
				move(row.key, (newX - last) * row.drag)
				last = newX
			end
		end)
	end)
	UI.box(boxX, y, boxWidth, 36, isHovered and COLORS.hover or COLORS.panel)
	UI.text(getValueText(row, place), boxX + 8, y, boxWidth - 16, 36, COLORS.text, 11, "center")
end

local function drawChips(name, items, current, x, y, action)
	UI.text(name, x, y, 130, 32, COLORS.soft, 11)
	local left = x + 134
	for _, item in ipairs(items) do
		left = left + UI.chip(item[2], left, y, 32, item[1] == current, function() action(item[1]) end) + 8
	end
end

local function save()
	if tool.isSaving then
		return
	end
	tool.isSaving, tool.message = true, nil
	triggerServerEvent("vehlib:plates:save", resourceRoot, tool.entry.model, { rear = tool.places.rear, front = tool.places.front })
end

local function set(key)
	return function(value)
		getPlace()[key] = value
		setChanged()
		updatePreview()
	end
end

local function drawPage(x, width)
	local entry = tool.entry
	UI.button("< Back", x, 26, 96, 36, leave)
	UI.text("Number plates", x + 112, 26, width - 112, 36, COLORS.text, 17)
	UI.paragraph(("For every %s (model %d) and every player. Each vehicle shows its own number, this one is only an example."):format(entry.gameName, entry.model),
		x, 76, width, 44, COLORS.soft, 11)
	if not LibraryStudio.isReady() then
		return UI.text("The vehicle is loading...", x, 140, width, 30, COLORS.soft, 11)
	elseif not tool.places then
		local saved = VehiclePlates.getPlaces(entry.model)
		tool.places = {}
		for _, side in ipairs(VehiclePlates.SIDES) do
			if saved and saved[side] then
				tool.places[side] = {}
				for key, value in pairs(saved[side]) do
					tool.places[side][key] = value
				end
			end
		end
		if not saved then
			tool.places.rear, tool.isNew = getStart("rear"), true
		end
		updatePreview()
		setSide((tool.places.rear or not tool.places.front) and "rear" or "front")
	end
	moveWithKeys()

	local y, left = 134, x
	for _, side in ipairs(VehiclePlates.SIDES) do
		left = left + UI.chip(SIDE_NAMES[side], left, y, 36, side == tool.side, function() setSide(side) end) + 8
	end
	y = y + 52
	local place = getPlace()
	UI.toggle("There is a plate here", x, y, width, place ~= nil, togglePlate)
	y = y + 46
	if place then
		for _, row in ipairs(ROWS) do
			drawRow(row, place, x, y, width)
			y = y + ROW
		end
		y = y + 8
		drawChips("Shape", SHAPES, place.shape, x, y, set("shape"))
		y = y + 42
		drawChips("Moves with", tool.side == "rear" and PARTS or { PARTS[1], PARTS[3] }, place.part, x, y, set("part"))
		y = y + 42
	end
	drawChips("Look", { { "near", tool.side == "rear" and "From behind" or "From the front" }, { "side", "From the side" }, { "far", "Everything" } }, tool.view, x, y, look)
	y = y + 48
	if place then
		UI.paragraph("Pull the plate with the mouse. Pull next to it to turn the vehicle, the wheel zooms.\nKeys: arrows, Page Up and Page Down for out and in. Shift is faster, Ctrl is slower.\n"
			.. "The line around the plate can be seen through the vehicle. If the plate is not there, it is too deep: look from the side and pull it out.",
			x, y, width, UI.height - 116 - y, COLORS.soft, 10)
		drawOutline()
	end

	local text = tool.message or tool.isLeaving and "Not saved yet. Click Back again to leave without saving."
	if text then
		UI.text(text, x, UI.height - 106, width, 30, COLORS.warning, 11)
	end
	local half = (width - 16) / 2
	UI.button("Cancel", x, UI.height - 66, half, 42, leave)
	UI.button(tool.isSaving and "Saving..." or "Save for all", x + half + 16, UI.height - 66, half, 42, save, "accent", tool.isSaving or not (tool.isChanged or tool.isNew))
end

function VehicleLibrary.openPlates(entry)
	if entry.isModded and not VehiclePlates.isModelReplaced(entry.model) then
		return VehicleLibrary.showMessage("You see the normal vehicle. Turn on its mod in the F4 window first.")
	end
	tool = { entry = entry, side = "rear", view = "near", removed = {}, tick = getTickCount() }
	VehicleLibrary.setPage({
		draw = drawPage, cancel = leave, close = close,
		press = function() return tool.places ~= nil and press() end,
	})
end

addEvent("vehlib:plates:saved", true)
addEventHandler("vehlib:plates:saved", resourceRoot, function(isSaved, text)
	if not tool or not tool.isSaving then
		return
	end
	UI.playSound(isSaved)
	if isSaved then
		VehicleLibrary.setPage()
		VehicleLibrary.showMessage(text)
	else
		tool.isSaving, tool.message = false, text
	end
end)
