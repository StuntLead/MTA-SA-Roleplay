-- The 911 calls, and the live map with units, calls, cameras and toll gates.

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local WORLD, TILE, TILES, TILE_PIXELS = 3000, 500, 12, 256 -- the world goes from -3000 to 3000, and the map has 12 x 12 pictures
local PICTURE = ":shader_radar/radar/%02d.jpg"
local TINT, SEA = { 158, 172, 196 }, { 38, 52, 63 }
local MAX_ZOOM = 1.8 -- units of the screen for each metre
local SIDE, GAP = 300, 16
local REFRESH = 3000 -- milliseconds
local LSPD = { 1540, -1675 }

---- 911 calls

local calls

local function loadCalls()
	Mdc.ask("calls", nil, function(result)
		calls = result or {}
	end)
end

local function takeCall(call)
	Mdc.send("takeCall", { id = call.id }, not call.x and "You take this call." or nil)
	if call.x then
		Mdc.setGPS(call.x, call.y, "911 call")
	end
end

local function closeCall(call)
	Mdc.send("closeCall", { id = call.id }, "The call is closed.")
end

Mdc.addPage("calls", {
	name = "911 calls", icon = ICONS.phone,
	isAllowed = function(access) return access.group.canSeeCalls == true end,
	open = loadCalls,
	changed = function(topic)
		if topic == "calls" then
			loadCalls()
		end
	end,
	draw = function(area)
		local top = Mdc.drawTitle("911 calls", area)
		if not calls then
			return Mdc.drawEmpty("Loading...", area)
		elseif #calls == 0 then
			return Mdc.drawEmpty("There are no calls.", area)
		end
		UI.list("calls", area.x, area.y + top, area.width, area.height - top, 72, #calls, function(index, x, y, width)
			local call = calls[index]
			local isHovered = UI.area(x, y, width, 64, function()
				Mdc.form({ title = "Call from #" .. tostring(call.number), button = "OK", fields = {
					{ kind = "note", label = tostring(call.text) }, { kind = "note", label = Mdc.getDate(call.time) .. (call.name and ", " .. call.name or "") },
				}, run = Mdc.closeDialog })
			end)
			UI.box(x, y, width, 64, isHovered and COLORS.row or COLORS.panel)
			Mdc.drawCall(call, x + 10, y + 4, width - (call.isOpen and 410 or 20))
			if call.isOpen then
				local right = x + width - 12
				UI.button("Close", right - 90, y + 12, 90, 40, function() closeCall(call) end)
				UI.button("Take", right - 190, y + 12, 90, 40, function() takeCall(call) end, "accent")
				if call.x then
					UI.button("Map", right - 290, y + 12, 90, 40, function() Mdc.show("map", { call = call.id, x = call.x, y = call.y }) end)
				end
			end
		end)
	end,
})

---- The map

local data = { units = {} } -- what the server sent
local cctvs = {}
local view -- { x, y, zoom }: the middle in the world
local layers = { units = true, calls = true, cameras = true, gates = true }
local selected -- { kind = "units", "calls", "cctvs", "gates" or "point", key }
local lastLoad = 0
local room -- where the map is

-- Where a place of the world is in a map. room: { x, y, width, height }, view: { x, y, zoom }
function Mdc.toMap(room, view, x, y)
	return room.x + room.width / 2 + (x - view.x) * view.zoom, room.y + room.height / 2 - (y - view.y) * view.zoom
end

function Mdc.drawMap(room, view)
	UI.rectangle(room.x, room.y, room.width, room.height, SEA)
	local size = TILE * view.zoom
	for row = 0, TILES - 1 do
		for column = 0, TILES - 1 do
			local x, y = Mdc.toMap(room, view, column * TILE - WORLD, WORLD - row * TILE)
			local left, top = math.max(x, room.x), math.max(y, room.y)
			local right, bottom = math.min(x + size, room.x + room.width), math.min(y + size, room.y + room.height)
			if right > left and bottom > top then
				local pixels = TILE_PIXELS / size
				UI.section(PICTURE:format(row * TILES + column), left, top, right - left, bottom - top,
					(left - x) * pixels, (top - y) * pixels, (right - left) * pixels, (bottom - top) * pixels, TINT)
			end
		end
	end
end

local KEYS = { units = "name", calls = "id", cctvs = "id", gates = "id" }

local function loadMap()
	lastLoad = getTickCount()
	Mdc.ask("map", nil, function(result)
		data = result or data
	end)
end

local function getSelected()
	if not selected then
		return
	elseif selected.kind == "point" then
		return selected
	end
	for _, entry in ipairs(selected.kind == "cctvs" and cctvs or data[selected.kind] or {}) do
		if entry[KEYS[selected.kind]] == selected.key then
			return entry
		end
	end
end

local function limitView()
	view.zoom = math.max(math.max(room.width, room.height) / (2 * WORLD), math.min(MAX_ZOOM, view.zoom))
	local x, y = WORLD - room.width / 2 / view.zoom, WORLD - room.height / 2 / view.zoom
	view.x, view.y = math.max(-x, math.min(x, view.x)), math.max(-y, math.min(y, view.y))
end

local function toScreen(x, y)
	return Mdc.toMap(room, view, x, y)
end

local function isOnMap(x, y, border)
	return x > room.x + border and x < room.x + room.width - border and y > room.y + border and y < room.y + room.height - border
end

local function zoom(direction)
	local cursorX, cursorY = UI.getCursor()
	if not isOnMap(cursorX, cursorY, 0) then
		return
	end
	local x, y = (cursorX - room.x - room.width / 2) / view.zoom, (cursorY - room.y - room.height / 2) / view.zoom
	local before = view.zoom
	view.zoom = view.zoom * (direction > 0 and 1.25 or 0.8)
	limitView()
	-- The place below the cursor stays where it is.
	view.x, view.y = view.x + x * (1 - before / view.zoom), view.y - y * (1 - before / view.zoom)
	limitView()
end

local function drawLabel(text, x, y, color)
	local width = UI.getTextWidth(text, 9) + 14
	if isOnMap(x + 12 + width, y, 4) then
		UI.rectangle(x + 13, y - 10, width, 20, { 10, 13, 19 }, 190)
		UI.text(text, x + 20, y - 10, width, 20, color or COLORS.text, 9)
	end
end

-- Something that can be clicked. draw(x, y, isHovered) draws it.
local function drawMarker(kind, entry, size, draw)
	local x, y = toScreen(entry.x, entry.y)
	if not isOnMap(x, y, size) then
		return
	end
	local isHovered = kind and UI.area(x - size, y - size, size * 2, size * 2, function()
		selected = { kind = kind, key = entry[KEYS[kind]] }
	end)
	if selected and selected.kind == kind and selected.key == entry[KEYS[kind] or ""] then
		UI.circle(x, y, size + 5, COLORS.text, 90)
	end
	draw(x, y, isHovered)
end

local function getUnitColor(unit)
	return unit.faction == Mdc.getAccess().faction and COLORS.accent or COLORS.good
end

local function drawMarkers()
	local pulse = getTickCount() % 1200 / 1200
	if layers.gates then
		for _, gate in ipairs(data.gates or {}) do
			drawMarker("gates", gate, 13, function(x, y, isHovered)
				local color = gate.isLocked and COLORS.danger or COLORS.good
				UI.circle(x, y, 13, { 12, 15, 21 }, 225)
				UI.icon(gate.isLocked and ICONS.lock or ICONS.open, x - 8, y - 8, 16, color)
				if isHovered then
					drawLabel(gate.name, x, y)
				end
			end)
		end
	end
	if layers.cameras then
		for _, camera in ipairs(cctvs) do
			if not camera.isInside then
				drawMarker("cctvs", camera, 11, function(x, y, isHovered)
					UI.circle(x, y, 11, { 12, 15, 21 }, 225)
					UI.icon(ICONS.camera, x - 7, y - 7, 14, camera.online and COLORS.text or COLORS.line)
					if isHovered then
						drawLabel(camera.name ~= "" and camera.name or "CCTV #" .. camera.id, x, y)
					end
				end)
			end
		end
	end
	if layers.calls then
		for _, call in ipairs(data.calls or {}) do
			drawMarker("calls", call, 14, function(x, y)
				local color = call.officer and COLORS.warning or COLORS.danger
				if not call.officer then
					UI.circle(x, y, 14 + pulse * 22, color, 110 * (1 - pulse))
				end
				UI.circle(x, y, 14, color)
				UI.icon(ICONS.phone, x - 9, y - 9, 18, COLORS.onAccent)
			end)
		end
	end
	if layers.units then
		for _, unit in ipairs(data.units) do
			drawMarker("units", unit, 9, function(x, y, isHovered)
				local color = getUnitColor(unit)
				if unit.hasBackup then
					UI.circle(x, y, 9 + pulse * 30, COLORS.danger, 160 * (1 - pulse))
				elseif unit.hasSiren then
					UI.circle(x, y, 13, pulse < 0.5 and { 230, 60, 60 } or { 70, 120, 255 }, 170)
				end
				UI.circle(x, y, 9, { 10, 13, 19 })
				UI.circle(x, y, 7, color)
				if isHovered or view.zoom > 0.25 then
					drawLabel(unit.callsign and unit.callsign ~= "" and unit.callsign .. "  " .. unit.name or unit.name, x, y, unit.hasBackup and COLORS.danger)
				end
			end)
		end
	end
	if selected and selected.kind == "point" then
		drawMarker(nil, selected, 14, function(x, y)
			UI.circle(x, y, 14, COLORS.accent)
			UI.icon(ICONS.pin, x - 9, y - 9, 18, COLORS.onAccent)
			drawLabel(selected.name, x + 4, y)
		end)
	end
end

local function drawLayers(x, y, width)
	local LAYERS = {
		{ "units", "Units", data.units }, { "calls", "Calls", data.calls }, { "cameras", "Cameras", Mdc.getAccess().hasCameras and cctvs }, { "gates", "Toll gates", data.gates },
	}
	local left, isAny = x, false
	for _, layer in ipairs(LAYERS) do
		if layer[3] then
			local size = UI.getTextWidth(layer[2], 10) + 26
			if left + size > x + width then
				left, y = x, y + 38
			end
			UI.chip(layer[2], left, y, 30, layers[layer[1]], function()
				layers[layer[1]] = not layers[layer[1]]
			end)
			left, isAny = left + size + 8, true
		end
	end
	return isAny and y + 46 or y
end

-- What is known about the selected place. Returns where it ends.
local function drawDetails(entry, x, y, width)
	Mdc.drawPanel(x, y, width, 268)
	UI.iconButton(ICONS.close, x + width - 42, y + 8, 32, function() selected = nil end)
	local left, inner = x + 18, width - 36
	local kind = selected.kind
	local title, lines = entry.name, {}
	if kind == "units" then
		lines = {
			entry.factionName or "", (entry.callsign and entry.callsign ~= "" and "Callsign " .. entry.callsign .. ", " or "") .. (entry.isInside and "in a building" or entry.vehicle and "in a vehicle" or "on foot"),
			entry.vehicle or "", entry.hasBackup and "Needs backup!" or entry.hasSiren and "Siren is on" or "",
		}
	elseif kind == "calls" then
		title, lines = "911 call", { "#" .. tostring(entry.number) .. (entry.name and "  " .. entry.name or ""), entry.officer and entry.officer .. " took this call" or "Nobody took this call" }
	elseif kind == "cctvs" then
		title, lines = entry.name ~= "" and entry.name or "CCTV #" .. entry.id, { entry.area, entry.online and "Online" or "Offline" }
	elseif kind == "gates" then
		lines = { "Toll gate", entry.isLocked and "Locked: nobody can pass" or "Open for everybody who pays" }
	end
	UI.text(title, left, y + 10, inner - 36, 32, COLORS.text, 13)
	local top = y + 46
	if kind == "calls" then
		top = top + UI.lines(entry.text, left, top, inner, 4, COLORS.text, 11) + 4
	end
	for _, line in ipairs(lines) do
		if line ~= "" then
			UI.text(line, left, top, inner, 22, line == "Needs backup!" and COLORS.danger or COLORS.soft, 10)
			top = top + 23
		end
	end

	local bottom, half = y + 268 - 54, (inner - 10) / 2
	UI.button("GPS", left, bottom, half, 40, function() Mdc.setGPS(entry.x, entry.y, title) end)
	if kind == "calls" then
		UI.button("Take it", left + half + 10, bottom, half, 40, function() takeCall(entry) loadMap() end, "accent")
	elseif kind == "cctvs" then
		UI.button("Watch", left + half + 10, bottom, half, 40, function() Mdc.show("cameras", { id = entry.id }) end, "accent", not entry.online)
	elseif kind == "gates" then
		UI.button(entry.isLocked and "Open" or "Lock", left + half + 10, bottom, half, 40, function()
			Mdc.send("setGate", { id = entry.id, isLocked = not entry.isLocked }, nil, function(gates) data.gates = gates end)
		end, entry.isLocked and "accent" or "warn")
	end
	return y + 268 + GAP
end

local function drawSide(x, y, width, height)
	local bottom = y + height
	y = drawLayers(x, y, width)
	local entry = getSelected()
	if entry then
		y = drawDetails(entry, x, y, width)
	end
	local hasGates = data.gates ~= nil and layers.gates
	local listHeight = bottom - y - (hasGates and 58 or 0)
	if data.calls and listHeight > 100 then
		Mdc.drawPanel(x, y, width, listHeight, "Units on duty  " .. #data.units)
		if #data.units == 0 then
			Mdc.drawEmpty("Nobody is on duty.", { x = x, y = y, width = width, height = listHeight })
		end
		UI.list("units", x + 10, y + 46, width - 20, listHeight - 56, 48, #data.units, function(index, rowX, rowY, rowWidth)
			local unit = data.units[index]
			local isHovered = UI.area(rowX, rowY, rowWidth, 44, function()
				selected, view.x, view.y, view.zoom = { kind = "units", key = unit.name }, unit.x, unit.y, math.max(view.zoom, 0.6)
				limitView()
			end)
			if isHovered then
				UI.box(rowX, rowY, rowWidth, 44, COLORS.row)
			end
			UI.circle(rowX + 14, rowY + 22, 5, unit.hasBackup and COLORS.danger or getUnitColor(unit))
			UI.text(unit.name, rowX + 30, rowY + 2, rowWidth - 34, 24, COLORS.text, 11)
			UI.text(unit.vehicle or unit.isInside and "In a building" or "On foot", rowX + 30, rowY + 22, rowWidth - 34, 20, COLORS.soft, 9)
		end)
	end
	if hasGates then
		local half = (width - 10) / 2
		local function setAll(isLocked)
			Mdc.confirm(isLocked and "Lock all toll gates" or "Open all toll gates", isLocked and "Nobody can drive over the bridges and through the tunnels anymore." or "Everybody who pays can pass again.",
				isLocked and "Lock all" or "Open all", function()
				Mdc.send("setGate", { isLocked = isLocked }, isLocked and "All toll gates are locked." or "All toll gates are open.", function(gates) data.gates = gates end)
			end)
		end
		UI.button("Lock gates", x, bottom - 42, half, 42, function() setAll(true) end, "danger")
		UI.button("Open gates", x + half + 10, bottom - 42, half, 42, function() setAll(false) end)
	end
end

Mdc.addPage("map", {
	name = "Map", icon = ICONS.map,
	open = function(target)
		selected = nil
		local x, y = getElementPosition(localPlayer)
		if getElementDimension(localPlayer) ~= 0 then
			x, y = unpack(LSPD)
		end
		view = view or { x = x, y = y, zoom = 0.4 }
		if target then
			view = { x = target.x, y = target.y, zoom = 0.9 }
			selected = target.call and { kind = "calls", key = target.call } or { kind = "point", name = target.name, x = target.x, y = target.y }
		end
		if Mdc.getAccess().hasCameras then
			Mdc.ask("cameras", nil, function(result)
				cctvs = result and result.cctvs or {}
			end)
		end
		loadMap()
	end,
	changed = function(topic)
		if topic == "calls" or topic == "gates" then
			loadMap()
		end
	end,
	key = function(key)
		if key == "mouse_wheel_up" or key == "mouse_wheel_down" then
			zoom(key == "mouse_wheel_up" and 1 or -1)
		end
	end,
	draw = function(area)
		room = { x = area.x, y = area.y, width = area.width - SIDE - GAP, height = area.height }
		limitView()
		if getTickCount() - lastLoad > REFRESH then
			loadMap()
		end
		UI.area(room.x, room.y, room.width, room.height, function(startX, startY)
			local x, y = view.x, view.y
			UI.drag(function(cursorX, cursorY)
				view.x, view.y = x - (cursorX - startX) / view.zoom, y + (cursorY - startY) / view.zoom
				limitView()
			end)
		end)
		Mdc.drawMap(room, view)
		drawMarkers()
		UI.text("Wheel: zoom  |  Drag: move", room.x + 14, room.y + room.height - 30, 300, 24, { 235, 240, 248 }, 9)
		drawSide(area.x + area.width - SIDE, area.y, SIDE, area.height)
	end,
})
