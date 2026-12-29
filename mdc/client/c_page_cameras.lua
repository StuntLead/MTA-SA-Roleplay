--[[
	The live cameras of the LSPD: CCTVs, body cams, dash cams, helicopters and drones. pd-system moves the camera of the game
	(cams/s_screen.lua and cams/c_screen.lua there). This page draws what the game shows as a picture in the laptop, and
	behind the laptop the player still sees the last picture from before.
]]

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local LIST, GAP = 300, 18
local RATIO = 16 / 9
local PIXELS = 1280 -- the width of the picture
local REFRESH = 5000 -- milliseconds
local STATE_REFRESH = 200

local FILTERS = {
	{ id = "all", name = "All" }, { id = "CCTV", name = "CCTV" }, { id = "Body cam", name = "Body" }, { id = "Dash cam", name = "Dash" }, { id = "air", name = "Air" },
}
local KIND_ICONS = { ["CCTV"] = ICONS.camera, ["Body cam"] = ICONS.person, ["Dash cam"] = ICONS.car }

local cameras = nil -- { kind, name, area, status, isOn, id or camera }
local shown = nil -- what pd-system shows: { title, name, area, id or camera, canTurn }
local isWaiting = false
local filter, isBig = "all", false
local lastLoad = 0
local live -- the picture
local state = { tick = 0, isConnected = false, zoom = 1 }
local screenWidth, screenHeight = guiGetScreenSize()
local picture -- where the picture is drawn

function Mdc.isWatching()
	return shown ~= nil
end

local function load()
	lastLoad = getTickCount()
	Mdc.ask("cameras", nil, function(result, problem)
		if not result then
			cameras = {}
			return Mdc.notify(problem, true)
		end
		cameras = {}
		for _, entry in ipairs(result.others) do
			table.insert(cameras, { kind = entry.kind, name = entry.name, area = entry.area, status = entry.status, isOn = entry.isInUse, camera = entry.camera })
		end
		for _, entry in ipairs(result.cctvs) do
			table.insert(cameras, {
				kind = "CCTV", name = entry.name ~= "" and entry.name or "CCTV #" .. entry.id, area = entry.area,
				status = not entry.online and "Offline" or entry.isInside and "In a building" or "Online", isOn = entry.online, id = entry.id,
			})
		end
	end)
end

local function watch(entry)
	isWaiting = true
	local function ask()
		Mdc.ask("watch", { id = entry.id, camera = entry.camera }, function(result, problem)
			isWaiting = false
			if not result then
				isBig = false
				Mdc.notify(problem or "This camera is not available.", true)
			end
		end)
	end
	if shown then
		ask()
	else
		Mdc.takeSnapshot(ask)
	end
end

local function stop()
	isBig = false
	if shown then
		Mdc.ask("watch", {})
	end
end

-- From pd-system: what is shown now, or false
addEvent("mdc:camera", false)
addEventHandler("mdc:camera", localPlayer, function(info)
	shown = info or nil
	state = { tick = 0, isConnected = false, zoom = 1 }
	if not shown and live then
		destroyElement(live)
		live = nil
	end
end)

addEventHandler("onClientHUDRender", root, function()
	if shown and Mdc.isShown("cameras") then
		live = live or dxCreateScreenSource(PIXELS, math.floor(PIXELS * screenHeight / screenWidth))
		if live then
			dxUpdateScreenSource(live, true)
		end
	end
end)

local function matches(entry)
	return filter == "all" or entry.kind == filter or filter == "air" and (entry.kind == "Helicopter" or entry.kind == "Drone")
end

local function isShown(entry)
	return shown ~= nil and (entry.id ~= nil and entry.id == shown.id or entry.camera ~= nil and entry.camera == shown.camera)
end

-- The next camera that works, in the order of the list
local function switch(direction)
	local list, position = {}, 0
	for _, entry in ipairs(cameras or {}) do
		if matches(entry) and (entry.isOn or isShown(entry)) then
			table.insert(list, entry)
			position = isShown(entry) and #list or position
		end
	end
	if #list > 1 and not isWaiting then
		watch(list[(position - 1 + direction) % #list + 1])
	end
end

local function drawList(area)
	local x = area.x
	for _, entry in ipairs(FILTERS) do
		x = x + 6 + UI.chip(entry.name, x, area.y, 30, filter == entry.id, function()
			filter = entry.id
			UI.scrollTo("cameras", 0)
		end)
	end
	local list = {}
	for _, entry in ipairs(cameras or {}) do
		if matches(entry) then
			table.insert(list, entry)
		end
	end
	local y, height = area.y + 44, area.height - 44
	if #list == 0 then
		return Mdc.drawEmpty(cameras and "No cameras." or "Loading...", { x = area.x, y = y, width = LIST, height = height })
	end
	UI.list("cameras", area.x, y, LIST, height, 60, #list, function(index, left, top, width)
		local entry = list[index]
		local isMarked = isShown(entry)
		local isHovered = entry.isOn and UI.area(left, top, width, 54, function()
			if not isWaiting and not isMarked then
				watch(entry)
			end
		end)
		UI.box(left, top, width, 54, isMarked and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
		if isMarked then
			UI.box(left, top + 10, 4, 34, COLORS.accent, 255, 2)
		end
		UI.icon(KIND_ICONS[entry.kind] or ICONS.camera, left + 14, top + 16, 22, not entry.isOn and COLORS.line or isMarked and COLORS.accent or COLORS.soft)
		UI.text(entry.name, left + 48, top + 4, width - 56, 26, entry.isOn and COLORS.text or COLORS.soft, 11)
		UI.text(entry.status .. "  |  " .. tostring(entry.area), left + 48, top + 27, width - 56, 20, COLORS.soft, 9)
	end)
end

-- What the camera sees, cut to the shape of the picture
local function drawLive(x, y, width, height)
	picture = { x = x, y = y, width = width, height = height }
	UI.rectangle(x, y, width, height, { 6, 8, 12 })
	if not shown or not live then
		UI.icon(ICONS.camera, x + width / 2 - 34, y + height / 2 - 62, 68, COLORS.line)
		UI.text(isWaiting and "Connecting..." or "Choose a camera from the list", x, y + height / 2 + 14, width, 34, COLORS.soft, 13, "center")
		return
	end

	local now = getTickCount()
	if now - state.tick > STATE_REFRESH then
		local isConnected, zoom = exports["pd-system"]:getPoliceCameraState()
		state = { tick = now, isConnected = isConnected, zoom = zoom or 1 }
	end
	local liveWidth, liveHeight = dxGetMaterialSize(live)
	local cutWidth, cutHeight = liveWidth, liveWidth * height / width
	if cutHeight > liveHeight then
		cutWidth, cutHeight = liveHeight * width / height, liveHeight
	end
	UI.section(live, x, y, width, height, (liveWidth - cutWidth) / 2, (liveHeight - cutHeight) / 2, cutWidth, cutHeight)

	if shown.canTurn then
		UI.area(x, y, width, height, function(startX, startY)
			local lastX, lastY = startX, startY
			UI.drag(function(cursorX, cursorY)
				if cursorX ~= lastX or cursorY ~= lastY then
					exports["pd-system"]:turnPoliceCamera((cursorX - lastX) / width, (cursorY - lastY) / width)
					lastX, lastY = cursorX, cursorY
				end
			end)
		end)
	end

	local shadow = { 8, 10, 15 }
	UI.rectangle(x, y, width, 40, shadow, 130)
	if now % 1200 < 800 then
		UI.circle(x + 22, y + 20, 6, { 232, 52, 48 })
	end
	UI.text("LIVE   " .. shown.title, x + 38, y, width - 250, 40, { 240, 243, 248 }, 11)
	local time = getRealTime()
	UI.text(("%02d/%02d/%04d  %02d:%02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute, time.second),
		x + width - 246, y, 230, 40, { 240, 243, 248 }, 11, "right")
	if state.zoom > 1.04 then
		UI.text(("Zoom %.1fx"):format(state.zoom), x + width - 146, y + height - 38, 130, 30, { 240, 243, 248 }, 11, "right")
	end
	if not state.isConnected then
		UI.rectangle(x, y + height / 2 - 28, width, 56, shadow, 170)
		UI.text("Connecting...", x, y + height / 2 - 28, width, 56, { 240, 243, 248 }, 15, "center")
	end
end

local function drawControls(x, y, width)
	UI.text(shown and shown.name or "No camera", x, y, width - 400, 30, COLORS.text, 14)
	UI.text(shown and shown.area or "The picture is live.", x, y + 30, width - 400, 24, COLORS.soft, 11)
	if not shown then
		return
	end
	UI.iconButton(ICONS.back, x + width - 376, y + 4, 44, function() switch(-1) end)
	UI.iconButton(ICONS.next, x + width - 328, y + 4, 44, function() switch(1) end)
	UI.button("Bigger", x + width - 270, y + 5, 130, 42, function() isBig = true end, "accent")
	UI.button("Stop", x + width - 130, y + 5, 130, 42, stop)
	UI.text((shown.canTurn and "Drag: turn the camera  |  " or "") .. "Wheel: zoom  |  Left / Right arrow: other camera", x, y + 64, width, 24, COLORS.soft, 10)
end

Mdc.addPage("cameras", {
	name = "Cameras", icon = ICONS.camera,
	isAllowed = function(access) return access.hasCameras end,
	open = function(target)
		cameras, isBig, isWaiting = nil, false, false
		load()
		if target then
			watch(target)
		end
	end,
	close = stop,
	key = function(key)
		if key == "escape" and isBig then
			isBig = false
			return true
		elseif not shown or UI.isTyping() then
			return
		elseif key == "arrow_l" or key == "arrow_r" then
			switch(key == "arrow_l" and -1 or 1)
		elseif key == "mouse_wheel_up" or key == "mouse_wheel_down" then
			local x, y = UI.getCursor()
			if picture and x >= picture.x and x < picture.x + picture.width and y >= picture.y and y < picture.y + picture.height then
				exports["pd-system"]:zoomPoliceCamera(key == "mouse_wheel_up" and 1 or -1)
			end
		end
	end,
	draw = function(area)
		if getTickCount() - lastLoad > REFRESH then
			load()
		end
		if isBig and shown then
			local screen = Mdc.screen
			UI.area(screen.x, screen.y, screen.width, screen.height, function() end) -- what is behind can't be clicked
			drawLive(screen.x, screen.y, screen.width, screen.height)
			UI.button("Smaller", screen.x + 16, screen.y + screen.height - 58, 120, 42, function() isBig = false end)
			return
		end
		local top = Mdc.drawTitle("Cameras", area)
		drawList({ x = area.x, y = area.y + top, height = area.height - top })
		local x, width = area.x + LIST + GAP, area.width - LIST - GAP
		drawLive(x, area.y + top, width, width / RATIO)
		drawControls(x, area.y + top + width / RATIO + 16, width)
	end,
})
