--[[
	The map of the command truck: the table in the room, its window, and the marks on the radar of all officers.
]]

TruckMap = { units = {}, marks = {}, track = nil }

local WORLD, TILE, TILES, TILE_PIXELS = 3000, 500, 12, 256 -- the world goes from -3000 to 3000, and the map has 12 x 12 pictures
local PICTURE = ":shader_radar/radar/%02d.jpg"
local TINT, SEA = { 120, 145, 185 }, { 22, 34, 50 }
local MIN_ZOOM, MAX_ZOOM = 0.18, 2.2 -- units of the screen for each metre
local UNIT_COLORS = { [1] = { 95, 165, 255 }, [2] = { 255, 120, 120 } }
local OTHER_UNIT = { 255, 205, 95 }

local blips = {}
local view = { x = 1500, y = -1750, zoom = 0.42 }
local kind = 1

local function toMap(room, place, x, y)
	return room.x + room.width / 2 + (x - place.x) * place.zoom, room.y + room.height / 2 - (y - place.y) * place.zoom
end

local function toWorld(room, place, x, y)
	return place.x + (x - room.x - room.width / 2) / place.zoom, place.y - (y - room.y - room.height / 2) / place.zoom
end

local function isIn(room, x, y, border)
	return x > room.x + border and x < room.x + room.width - border and y > room.y + border and y < room.y + room.height - border
end

local function drawTiles(room, place)
	TruckUI.box(room.x, room.y, room.width, room.height, SEA)
	local size = TILE * place.zoom
	for row = 0, TILES - 1 do
		for column = 0, TILES - 1 do
			local x, y = toMap(room, place, column * TILE - WORLD, WORLD - row * TILE)
			local left, top = math.max(x, room.x), math.max(y, room.y)
			local right, bottom = math.min(x + size, room.x + room.width), math.min(y + size, room.y + room.height)
			if right > left and bottom > top then
				local pixels = TILE_PIXELS / size
				TruckUI.section(PICTURE:format(row * TILES + column), left, top, right - left, bottom - top,
					(left - x) * pixels, (top - y) * pixels, (right - left) * pixels, (bottom - top) * pixels, TruckUI.color(TINT))
			end
		end
	end
end

function TruckMap.getKind(id)
	for _, entry in ipairs(Truck.MARKS) do
		if entry.id == id then
			return entry
		end
	end
	return Truck.MARKS[1]
end

-- room: where on the screen or the picture. hasNames: also the names of the units and marks
function TruckMap.draw(room, place, hasNames)
	drawTiles(room, place)
	local track = TruckMap.track
	if track then
		local x, y = toMap(room, place, track.x, track.y)
		local radius = track.radius * place.zoom
		if isIn(room, x, y, radius) then
			TruckUI.circle(x, y, radius, TruckUI.BAD, 70)
			TruckUI.circle(x, y, 4, TruckUI.BAD)
			if hasNames then
				TruckUI.text("Phone " .. track.number, x - 120, y - radius - 30, 240, 26, TruckUI.BAD, 15, "center")
			end
		end
	end
	for _, mark in ipairs(TruckMap.marks) do
		local x, y = toMap(room, place, mark.x, mark.y)
		if isIn(room, x, y, 10) then
			local entry = TruckMap.getKind(mark.kind)
			TruckUI.circle(x, y, 10, { 10, 14, 22 }, 220)
			TruckUI.circle(x, y, 7, entry.color)
			if hasNames then
				TruckUI.text(entry.name, x - 100, y + 10, 200, 24, entry.color, 14, "center")
			end
		end
	end
	local isBright = getTickCount() % 1000 < 550
	for _, unit in ipairs(TruckMap.units) do
		local x, y = toMap(room, place, unit.x, unit.y)
		if isIn(room, x, y, 6) then
			local color = unit.hasBackup and isBright and TruckUI.BAD or UNIT_COLORS[unit.faction] or OTHER_UNIT
			TruckUI.circle(x, y, 11, color, 60)
			TruckUI.circle(x, y, 5, color)
			if hasNames then
				TruckUI.text(unit.callsign or unit.name, x + 10, y - 12, 200, 24, TruckUI.WHITE, 13)
			end
		end
	end
end

---- From the server

addEvent("truck:map", true)
addEventHandler("truck:map", resourceRoot, function(units, map)
	TruckMap.units, TruckMap.marks, TruckMap.track = units, map.marks, map.track
end)

addEvent("truck:marks", true)
addEventHandler("truck:marks", resourceRoot, function(marks)
	TruckMap.marks = marks
	for _, blip in ipairs(blips) do
		destroyElement(blip)
	end
	blips = {}
	for index, mark in ipairs(marks) do
		local entry = TruckMap.getKind(mark.kind)
		blips[index] = createBlip(mark.x, mark.y, 10, entry.blip, 2, entry.color[1], entry.color[2], entry.color[3], 255, 5)
	end
end)

---- The window

local function getMarkAt(room, x, y)
	for _, mark in ipairs(TruckMap.marks) do
		local markX, markY = toMap(room, view, mark.x, mark.y)
		if math.abs(markX - x) < 13 and math.abs(markY - y) < 13 then
			return mark
		end
	end
end

local function drawWindow(screenWidth)
	local width, height = math.min(1500, screenWidth - 120), 900
	local left, top = (screenWidth - width) / 2, 90
	TruckUI.panel(left, top, width, height)
	TruckUI.text("Map of all units", left + 28, top + 14, 500, 44, nil, 25)
	TruckUI.button("Close", left + width - 138, top + 18, 110, 40, TruckUI.close)

	local x = left + 330
	for index, entry in ipairs(Truck.MARKS) do
		local buttonWidth = TruckUI.getTextWidth(entry.name, 16) + 54
		TruckUI.button("    " .. entry.name, x, top + 18, buttonWidth, 40, function()
			kind = index
		end, nil, 16)
		TruckUI.circle(x + 18, top + 38, 7, entry.color)
		if kind == index then
			TruckUI.box(x, top + 55, buttonWidth, 3, entry.color)
		end
		x = x + buttonWidth + 10
	end

	local room = { x = left + 28, y = top + 76, width = width - 56, height = height - 136 }
	TruckUI.area(room.x, room.y, room.width, room.height, function(button, cursorX, cursorY)
		local mark = getMarkAt(room, cursorX, cursorY)
		if button == "right" then
			if mark then
				triggerServerEvent("truck:ask", resourceRoot, "removeMark", mark.id)
			end
			return
		end
		local placeX, placeY = toWorld(room, view, cursorX, cursorY)
		triggerServerEvent("truck:ask", resourceRoot, "mark", Truck.MARKS[kind].id, placeX, placeY)
	end)
	TruckMap.draw(room, view, true)
	TruckUI.text("Left click: put the mark on the map  |  Right click: take a mark away  |  Wheel: zoom  |  W A S D: move  |  Backspace: close",
		left + 28, top + height - 52, width - 56, 40, TruckUI.GRAY, 15, "center")

	local step = 14 / view.zoom
	local moveX = (getKeyState("d") and 1 or 0) - (getKeyState("a") and 1 or 0)
	local moveY = (getKeyState("w") and 1 or 0) - (getKeyState("s") and 1 or 0)
	view.x, view.y = math.max(-WORLD, math.min(WORLD, view.x + moveX * step)), math.max(-WORLD, math.min(WORLD, view.y + moveY * step))
end

function TruckMap.open()
	TruckUI.open({
		draw = drawWindow,
		key = function(key)
			if key == "mouse_wheel_up" or key == "mouse_wheel_down" then
				view.zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, view.zoom * (key == "mouse_wheel_up" and 1.2 or 1 / 1.2)))
				return true
			end
			return key == "w" or key == "a" or key == "s" or key == "d"
		end,
	})
end
