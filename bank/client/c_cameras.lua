-- The desk in the security room: the live cameras of the bank

local CAMERAS = { -- name, x, y, z, and what it looks at
	{ "Main hall", 0.7, -3.9, 5.8, 13, 1.2, 0.5 },
	{ "Entrance", 15.4, 0, 5.4, 0, 0, 1 },
	{ "Cashiers", 20.6, 4.6, 3.6, 15, -2, 0.8 },
	{ "Self service", 21.5, -5.4, 3.6, 18.2, -8.8, 0.8 },
	{ "Before the vault", 22.9, 12.4, 3.4, 28, 6.4, 0.8 },
	{ "Deposit boxes", 30.9, 13.5, 3.5, 35.5, 6, 0.6 },
	{ "The gold", 37.1, 13.7, 3.4, 39.2, 6, 0.6 },
	{ "Loans", 1.5, -9.9, 2.9, 5.6, -14, 0.8 },
	{ "Private lounge", 15.4, 18.4, 3.4, 5, 11.5, 0.6 },
}
local CONTROLS = {
	"fire", "aim_weapon", "next_weapon", "previous_weapon", "forwards", "backwards", "left", "right", "zoom_in", "zoom_out", "change_camera", "jump",
	"sprint", "look_behind", "crouch", "action", "walk", "enter_exit", "enter_passenger",
}
local FOV, SWING, SWING_TIME = 74, 7, 9000 -- a camera turns slowly by itself
local ZOOMS = { 1, 0.7, 0.45 }
local MAX_DISTANCE = 3

local view -- { index, zoom, controls, startTick }

local function stop()
	if not view then
		return
	end
	local controls = view.controls
	view = nil
	for _, control in ipairs(controls) do
		toggleControl(control, true)
	end
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

addEventHandler("onClientPreRender", root, function()
	if not view then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local deskX, deskY, deskZ = Bank.toWorld(unpack(Bank.DESK))
	if not Bank.isInside(localPlayer) or isPedDead(localPlayer) or getDistanceBetweenPoints3D(x, y, z, deskX, deskY, deskZ) > MAX_DISTANCE then
		return stop()
	end
	local _, cameraX, cameraY, cameraZ, lookX, lookY, lookZ = unpack(CAMERAS[view.index])
	local zoom = ZOOMS[view.zoom]
	local angle = math.rad(math.sin((getTickCount() - view.startTick) / SWING_TIME * math.pi * 2) * SWING * zoom)
	local wayX, wayY = lookX - cameraX, lookY - cameraY
	lookX, lookY = cameraX + wayX * math.cos(angle) - wayY * math.sin(angle), cameraY + wayX * math.sin(angle) + wayY * math.cos(angle)
	cameraX, cameraY, cameraZ = Bank.toWorld(cameraX, cameraY, cameraZ)
	lookX, lookY, lookZ = Bank.toWorld(lookX, lookY, lookZ)
	setCameraMatrix(cameraX, cameraY, cameraZ, lookX, lookY, lookZ, 0, FOV * zoom)
end)

addEventHandler("onClientRender", root, function()
	if not view then
		return
	end
	local width, height = guiGetScreenSize()
	local scale = math.max(1, height / 900)
	local bar = 46 * scale
	local time = getRealTime()
	dxDrawRectangle(0, 0, width, bar, tocolor(12, 15, 20, 200))
	dxDrawRectangle(0, height - bar, width, bar, tocolor(12, 15, 20, 200))
	dxDrawText(CAMERAS[view.index][1], 28 * scale, 0, width, bar, tocolor(232, 233, 236), 1.6 * scale, "default-bold", "left", "center")
	dxDrawText((getTickCount() % 1400 < 900 and "* " or "  ") .. "LIVE  " .. ("%02d:%02d:%02d"):format(time.hour, time.minute, time.second), 0, 0, width, bar, tocolor(226, 108, 98), 1.3 * scale, "default-bold", "center", "center")
	dxDrawText(("Camera %d of %d"):format(view.index, #CAMERAS), 0, 0, width - 28 * scale, bar, tocolor(150, 158, 172), 1.2 * scale, "default-bold", "right", "center")
	dxDrawText("Arrow keys: next camera      Mouse wheel: zoom      Backspace: back", 0, height - bar, width, height, tocolor(150, 158, 172), 1.2 * scale, "default-bold", "center", "center")
end)

local function change(step)
	view.index, view.zoom, view.startTick = (view.index - 1 + step) % #CAMERAS + 1, 1, getTickCount()
	playSoundFrontEnd(41)
end

local KEYS = {
	arrow_l = function() change(-1) end, arrow_u = function() change(-1) end, arrow_r = function() change(1) end, arrow_d = function() change(1) end,
	mouse_wheel_up = function() view.zoom = math.min(#ZOOMS, view.zoom + 1) end, mouse_wheel_down = function() view.zoom = math.max(1, view.zoom - 1) end,
	backspace = stop,
}
for key, action in pairs(KEYS) do
	bindKey(key, "down", function()
		if view and not isChatBoxInputActive() and not isConsoleActive() then
			action()
		end
	end)
end

function Bank.openCameras()
	if view or getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	view = { index = 1, zoom = 1, startTick = getTickCount(), controls = {} }
	setElementData(localPlayer, "exclusiveGUI", true, false)
	-- only what the player had before is given back, so a cuffed player stays cuffed
	for _, control in ipairs(CONTROLS) do
		if isControlEnabled(control) then
			toggleControl(control, false)
			table.insert(view.controls, control)
		end
	end
end

addEventHandler("onClientResourceStop", resourceRoot, stop)
addEventHandler("account:changingchar", root, stop)
addEventHandler("onClientPlayerWasted", localPlayer, stop)
