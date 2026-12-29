--[[
	The cameras of the mansion, and the panel when somebody rings the bell.
]]

MansionView = {}

local CONTROLS = {
	"fire", "aim_weapon", "next_weapon", "previous_weapon", "forwards", "backwards", "left", "right", "zoom_in", "zoom_out", "change_camera", "jump",
	"sprint", "look_behind", "crouch", "action", "walk", "enter_exit", "enter_passenger",
}
local SWING, SWING_TIME = 9, 9000 -- a camera turns slowly by itself
local ZOOMS = { 1, 0.7, 0.45, 0.28 }
local RING_TIME = 20000
local OPEN_KEY, LOOK_KEY = "h", "k"

local view -- { index =, zoom =, controls = , startTick = }
local ring -- { place =, name =, tick = }

local function letIn()
	if ring then
		Mansion.send("letIn", ring.place)
		ring = nil
	end
end

local function updateCamera()
	if not Mansion.isThere(localPlayer) or isPedDead(localPlayer) then
		MansionView.stop()
		return
	end
	local _, x, y, z, lookX, lookY, lookZ, width = unpack(Mansion.CAMERAS[view.index])
	local zoom = ZOOMS[view.zoom]
	local angle = math.rad(math.sin((getTickCount() - view.startTick) / SWING_TIME * math.pi * 2) * SWING * zoom)
	local wayX, wayY = lookX - x, lookY - y
	setCameraMatrix(x, y, z, x + wayX * math.cos(angle) - wayY * math.sin(angle), y + wayX * math.sin(angle) + wayY * math.cos(angle), lookZ, 0, width * zoom)
end

local function drawView()
	local width = SportUI.start()
	local camera = Mansion.CAMERAS[view.index]
	SportUI.box(0, 0, width, 66, SportUI.DARK, 190)
	SportUI.box(0, 1014, width, 66, SportUI.DARK, 190)
	SportUI.text(camera[1], 40, 0, 600, 66, SportUI.WHITE, 24)
	SportUI.text(("Camera %d of %d"):format(view.index, #Mansion.CAMERAS), 40, 0, width - 80, 66, SportUI.GRAY, 17, "right")
	if getTickCount() % 1400 < 900 then
		SportUI.circle(width / 2 - 34, 33, 7, SportUI.BAD)
	end
	SportUI.text("LIVE", width / 2 - 18, 0, 100, 66, SportUI.WHITE, 17)
	SportUI.text("Arrow keys: next camera     Mouse wheel: zoom     Backspace: back", 0, 1014, width, 66, SportUI.GRAY, 17, "center")
end

local function change(step)
	return function()
		view.index = (view.index - 1 + step) % #Mansion.CAMERAS + 1
		view.zoom, view.startTick = 1, getTickCount()
		playSoundFrontEnd(41)
	end
end

local function zoom(step)
	return function()
		view.zoom = math.max(1, math.min(view.zoom + step, #ZOOMS))
	end
end

local KEYS = {
	arrow_l = change(-1), arrow_r = change(1), arrow_u = change(-1), arrow_d = change(1), mouse_wheel_up = zoom(1), mouse_wheel_down = zoom(-1),
	backspace = function()
		MansionView.stop()
	end,
}

local function onKey(key)
	if view and not isChatBoxInputActive() and not isConsoleActive() then
		KEYS[key]()
	end
end

function MansionView.isOpen()
	return view ~= nil
end

function MansionView.stop()
	if not view then
		return
	end
	removeEventHandler("onClientPreRender", root, updateCamera)
	removeEventHandler("onClientRender", root, drawView)
	for key in pairs(KEYS) do
		unbindKey(key, "down", onKey)
	end
	for _, control in ipairs(view.controls) do
		toggleControl(control, true)
	end
	view = nil
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

function MansionView.start(index)
	if view then
		view.index, view.zoom, view.startTick = index, 1, getTickCount()
		return
	end
	if getElementData(localPlayer, "exclusiveGUI") or getPedOccupiedVehicle(localPlayer) then
		return
	end
	view = { index = index, zoom = 1, startTick = getTickCount(), controls = {} }
	setElementData(localPlayer, "exclusiveGUI", true, false)
	-- only what the player had before is given back, so a cuffed player stays cuffed
	for _, control in ipairs(CONTROLS) do
		if isControlEnabled(control) then
			toggleControl(control, false)
			table.insert(view.controls, control)
		end
	end
	for key in pairs(KEYS) do
		bindKey(key, "down", onKey)
	end
	addEventHandler("onClientPreRender", root, updateCamera)
	addEventHandler("onClientRender", root, drawView)
end

addEventHandler("onClientResourceStop", resourceRoot, MansionView.stop)

---- Somebody rings

addEvent("mansion:rings", true)
addEventHandler("mansion:rings", resourceRoot, function(place, name)
	ring = { place = place, name = name, tick = getTickCount() }
end)

addEventHandler("onClientRender", root, function()
	if not ring then
		return
	elseif getTickCount() - ring.tick > RING_TIME then
		ring = nil
		return
	end
	local width = SportUI.start()
	local x, y = width - 430, 400
	SportUI.panel(x, y, 400, 138)
	SportUI.text(ring.place == "front" and "At the front door" or "At the gate", x + 22, y + 14, 356, 26, SportUI.BLUE, 16)
	SportUI.text(ring.name, x + 22, y + 40, 356, 34, SportUI.WHITE, 22)
	SportUI.text(OPEN_KEY:upper() .. "  Let them in      " .. LOOK_KEY:upper() .. "  Look at the camera", x + 22, y + 90, 356, 28, SportUI.GRAY, 16)
	SportUI.box(x, y + 135, 400 * (1 - (getTickCount() - ring.tick) / RING_TIME), 3, SportUI.PINK)
end)

local function canUseKey()
	return ring and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive() and not guiGetInputEnabled()
end

bindKey(OPEN_KEY, "down", function()
	if canUseKey() then
		letIn()
	end
end)

bindKey(LOOK_KEY, "down", function()
	if canUseKey() then
		MansionView.start(ring.place == "front" and 3 or 1)
	end
end)
