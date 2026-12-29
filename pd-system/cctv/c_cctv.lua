-- LSPD CCTV network: the camera window, the scripter's management list and the view of a CCTV.

local WINDOW_WIDTH, WINDOW_HEIGHT = 560, 400
local WATCH_WIDTH, WATCH_HEIGHT = 700, 460 -- for officers, with the tabs of cams/c_cams_window.lua

local FIELD_OF_VIEW = Cctv.FIELD_OF_VIEW
local MIN_FIELD_OF_VIEW = 10
local ZOOM_STEP = 0.85 -- each wheel click narrows the view to 85%
local MOUSE_SENSITIVITY = 0.1
local MAX_TURN = 100 -- degrees to either side of where the camera points

local CONTROLS = {
	"fire", "aim_weapon", "next_weapon", "previous_weapon", "forwards", "backwards", "left", "right",
	"zoom_in", "zoom_out", "change_camera", "jump", "sprint", "look_behind", "crouch", "action", "walk",
	"enter_exit", "enter_passenger",
}

local screenWidth, screenHeight = guiGetScreenSize()

local gui = nil -- the open window: { mode, window, grid, columns, buttons }
local view = nil -- the camera being watched
local confirmDeleteID = nil

local function getCameraName(camera)
	if camera.name == "" then
		return "CCTV #" .. camera.id
	end
	return camera.name
end

-- LISTS

local function getSelectedCamera()
	local row = guiGridListGetSelectedItem(gui.grid)
	if not row or row == -1 then
		return nil
	end
	local id = guiGridListGetItemData(gui.grid, row, gui.columns.id)
	for _, camera in ipairs(gui.list) do
		if camera.id == id then
			return camera
		end
	end
end

local function updateButtons()
	local camera = getSelectedCamera()

	if gui.mode == "watch" then
		guiSetEnabled(gui.buttons.view, camera ~= nil and camera.online)
		return
	end

	if not camera or camera.id ~= confirmDeleteID then
		confirmDeleteID = nil
	end
	guiSetEnabled(gui.buttons.edit, camera ~= nil)
	guiSetEnabled(gui.buttons.toggle, camera ~= nil)
	guiSetText(gui.buttons.toggle, camera and camera.online and "Set offline" or "Set online")
	guiSetEnabled(gui.buttons.delete, camera ~= nil)
	guiSetText(gui.buttons.delete, confirmDeleteID and "Click again to delete" or "Delete")
end

local function fillList(list)
	local selected = gui.list and getSelectedCamera()
	gui.list = list

	guiGridListClear(gui.grid)
	for _, camera in ipairs(list) do
		local row = guiGridListAddRow(gui.grid)
		guiGridListSetItemText(gui.grid, row, gui.columns.id, tostring(camera.id), false, true)
		guiGridListSetItemData(gui.grid, row, gui.columns.id, camera.id)
		guiGridListSetItemText(gui.grid, row, gui.columns.name, getCameraName(camera), false, false)
		guiGridListSetItemText(gui.grid, row, gui.columns.area, camera.area, false, false)
		guiGridListSetItemText(gui.grid, row, gui.columns.status, camera.online and "Online" or "Offline", false, false)
		if camera.online then
			guiGridListSetItemColor(gui.grid, row, gui.columns.status, 0, 255, 0)
		else
			guiGridListSetItemColor(gui.grid, row, gui.columns.status, 255, 70, 70)
		end

		if selected and selected.id == camera.id then
			guiGridListSetSelectedItem(gui.grid, row, gui.columns.id)
		end
	end
	updateButtons()
end

local function destroyWindow()
	if not gui then
		return
	end
	CamsWindow.close()
	destroyElement(gui.window)
	gui = nil
	confirmDeleteID = nil
	showCursor(false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

local function closeWindow()
	destroyWindow()
	triggerServerEvent("lspdcctv:windowClosed", resourceRoot)
end

local function viewSelected()
	local camera = getSelectedCamera()
	if camera and camera.online then
		triggerServerEvent("lspdcctv:view", resourceRoot, camera.id)
	end
end

local function onWindowClick(button)
	if button ~= "left" or not gui then
		return
	end

	if source == gui.buttons.close then
		closeWindow()
		return
	end

	local camera = getSelectedCamera()
	if camera and source == gui.buttons.view then
		viewSelected()
	elseif camera and source == gui.buttons.edit then
		triggerServerEvent("lspdcctv:edit", resourceRoot, camera.id)
	elseif camera and source == gui.buttons.toggle then
		confirmDeleteID = nil
		triggerServerEvent("lspdcctv:setOnline", resourceRoot, camera.id, not camera.online)
	elseif camera and source == gui.buttons.delete then
		if confirmDeleteID == camera.id then
			confirmDeleteID = nil
			triggerServerEvent("lspdcctv:delete", resourceRoot, camera.id)
		else
			confirmDeleteID = camera.id
		end
		updateButtons()
	else
		updateButtons()
	end
end

addEvent("lspdcctv:openWindow", true)
addEventHandler("lspdcctv:openWindow", resourceRoot, function(mode, list, tab)
	destroyWindow()

	if getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		triggerServerEvent("lspdcctv:windowClosed", resourceRoot)
		return
	end

	local isManaging = mode == "manage"
	local title = isManaging and "LSPD CCTV Management" or "LSPD Camera Network"
	local width, height = isManaging and WINDOW_WIDTH or WATCH_WIDTH, isManaging and WINDOW_HEIGHT or WATCH_HEIGHT
	local window = guiCreateWindow(0, 0, width, height, title, false)
	guiWindowSetSizable(window, false)
	exports.global:centerWindow(window)

	local grid, panel, cctvTab
	local panelWidth, panelHeight = width - 20, height - 78
	if isManaging then
		grid = guiCreateGridList(10, 28, width - 20, height - 82, false, window)
	else
		panel = guiCreateTabPanel(10, 26, panelWidth, panelHeight, false, window)
		cctvTab = guiCreateTab("CCTV", panel)
		grid = guiCreateGridList(8, 8, panelWidth - 16, panelHeight - 82, false, cctvTab)
	end
	guiGridListSetSortingEnabled(grid, false)

	gui = {
		mode = mode,
		window = window,
		grid = grid,
		columns = {
			id = guiGridListAddColumn(grid, "ID", 0.08),
			name = guiGridListAddColumn(grid, "Name", 0.35),
			area = guiGridListAddColumn(grid, "Location", 0.36),
			status = guiGridListAddColumn(grid, "Status", 0.14),
		},
		buttons = {},
	}

	local buttonY = height - 44
	if isManaging then
		gui.buttons.edit = guiCreateButton(10, buttonY, 129, 32, "Edit in 3D", false, window)
		gui.buttons.toggle = guiCreateButton(147, buttonY, 129, 32, "Set offline", false, window)
		gui.buttons.delete = guiCreateButton(284, buttonY, 129, 32, "Delete", false, window)
	else
		gui.buttons.view = guiCreateButton(8, panelHeight - 66, 150, 30, "View", false, cctvTab)
		addEventHandler("onClientGUIDoubleClick", grid, viewSelected, false)
	end
	gui.buttons.close = guiCreateButton(width - 139, buttonY, 129, 32, "Close", false, window)
	addEventHandler("onClientGUIClick", window, onWindowClick)

	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
	fillList(list)
	if panel then
		CamsWindow.open(panel, panelWidth, panelHeight, tab)
	end
end)

addEvent("lspdcctv:refresh", true)
addEventHandler("lspdcctv:refresh", resourceRoot, function(list)
	if gui then
		fillList(list)
	end
end)

addEvent("lspdcctv:closeWindow", true)
addEventHandler("lspdcctv:closeWindow", resourceRoot, destroyWindow)

-- CAMERA VIEW

local function updateCamera()
	local heading = math.rad(view.rotation + view.turn)
	local pitch = math.rad(view.pitch)
	local lookX = view.x - math.sin(heading) * math.cos(pitch)
	local lookY = view.y + math.cos(heading) * math.cos(pitch)
	local lookZ = view.z + math.sin(pitch)
	setCameraMatrix(view.x, view.y, view.z, lookX, lookY, lookZ, 0, view.fov)
end

-- Turns the camera by this many degrees
local function look(turn, pitch)
	view.turn = math.max(-MAX_TURN, math.min(MAX_TURN, view.turn + turn))
	view.pitch = math.max(Cctv.MIN_PITCH, math.min(Cctv.MAX_PITCH, view.pitch + pitch))
end

local function onMouseMove(_, _, x, y)
	-- Skip a few frames after a cursor was shown, or the view jumps.
	if isCursorShowing() or isMTAWindowActive() then
		view.skipFrames = 5
		return
	elseif view.skipFrames > 0 then
		view.skipFrames = view.skipFrames - 1
		return
	end

	local sensitivity = MOUSE_SENSITIVITY * view.fov / FIELD_OF_VIEW
	look(-(x - screenWidth / 2) * sensitivity, -(y - screenHeight / 2) * sensitivity)
end

local function drawText(text, y, scale, alignX)
	local left, right = 30, screenWidth - 30
	dxDrawText(text, left + 1, y + 1, right + 1, y + 1, tocolor(0, 0, 0, 220), scale, "default-bold", alignX)
	dxDrawText(text, left, y, right, y, tocolor(255, 255, 255, 230), scale, "default-bold", alignX)
end

function Cctv.getZoom()
	return math.tan(math.rad(FIELD_OF_VIEW / 2)) / math.tan(math.rad(view.fov / 2))
end

local function drawOverlay()
	local time = getRealTime()
	local clock = ("%02d/%02d/%04d %02d:%02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute, time.second)

	drawText("LSPD CCTV #" .. view.id .. "  " .. getCameraName(view), screenHeight * 0.72, 1.5, "left")
	drawText(view.area .. "  " .. clock, screenHeight * 0.72 + 28, 1.2, "left")
	drawText(("Zoom %.1fx"):format(Cctv.getZoom()), screenHeight * 0.72 + 52, 1.2, "left")
	drawText("Mouse: look around  |  Wheel: zoom  |  Left / Right arrow: switch CCTV  |  Backspace: exit", screenHeight - 50, 1.2, "center")
end

local function zoom(key)
	local factor = key == "mouse_wheel_up" and ZOOM_STEP or 1 / ZOOM_STEP
	view.fov = math.max(MIN_FIELD_OF_VIEW, math.min(FIELD_OF_VIEW, view.fov * factor))
end

-- For the police computer: the cursor turns the camera, seen from the width of its picture
function Cctv.turn(x, y)
	look(x * view.fov, y * view.fov)
end

function Cctv.zoom(direction)
	zoom(direction > 0 and "mouse_wheel_up" or "mouse_wheel_down")
end

function Cctv.isOnScreen()
	return view ~= nil and view.isScreen == true
end

local function switchCamera(key)
	triggerServerEvent("lspdcctv:switch", resourceRoot, key == "arrow_l" and -1 or 1)
end

local function requestStop()
	triggerServerEvent("lspdcctv:stop", resourceRoot)
end

local KEYS = {
	mouse_wheel_up = zoom,
	mouse_wheel_down = zoom,
	arrow_l = switchCamera,
	arrow_r = switchCamera,
	backspace = requestStop,
}

-- Turns off the cursor of the M key (/togglecursor), which stays on when a window closes. Also for the body and dash cams.
function Cctv.hideCursor()
	if isCursorShowing() then
		executeCommandHandler("togglecursor")
	end
end

local function onKey(key)
	-- They also work with the cursor on, or a player who has it on could not leave.
	if not isChatBoxInputActive() and not isConsoleActive() then
		KEYS[key](key)
	end
end

local function stopView()
	if not view then
		return
	end
	removeEventHandler("onClientPreRender", root, updateCamera)
	if view.isScreen then
		view = nil
		setCameraTarget(localPlayer)
		Screen.tell(false)
		return
	end
	removeEventHandler("onClientRender", root, drawOverlay)
	removeEventHandler("onClientCursorMove", root, onMouseMove)
	for key in pairs(KEYS) do
		unbindKey(key, "down", onKey)
	end

	-- Only give back what the player had before, so a cuffed player stays cuffed.
	for _, control in ipairs(view.disabledControls) do
		toggleControl(control, true)
	end
	view = nil

	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

addEvent("lspdcctv:startView", true)
addEventHandler("lspdcctv:startView", resourceRoot, function(camera)
	local previous = view
	view = camera
	view.turn = 0
	view.fov = FIELD_OF_VIEW
	view.skipFrames = 5

	if view.isScreen then
		if not previous then
			addEventHandler("onClientPreRender", root, updateCamera)
		end
		Screen.tell({ title = "CCTV #" .. view.id, name = getCameraName(view), area = view.area, id = view.id, canTurn = true })
		return
	end

	-- Switching from another camera: the keys and controls are already set up.
	if previous then
		view.disabledControls = previous.disabledControls
		return
	end

	destroyWindow()
	view.disabledControls = {}
	for _, control in ipairs(CONTROLS) do
		if isControlEnabled(control) then
			table.insert(view.disabledControls, control)
			toggleControl(control, false)
		end
	end

	setElementData(localPlayer, "exclusiveGUI", true, false)
	Cctv.hideCursor()
	for key in pairs(KEYS) do
		bindKey(key, "down", onKey)
	end
	addEventHandler("onClientPreRender", root, updateCamera)
	addEventHandler("onClientRender", root, drawOverlay)
	addEventHandler("onClientCursorMove", root, onMouseMove)
end)

addEvent("lspdcctv:stopView", true)
addEventHandler("lspdcctv:stopView", resourceRoot, stopView)

addEventHandler("onClientResourceStop", resourceRoot, function()
	destroyWindow()
	stopView()
end)
