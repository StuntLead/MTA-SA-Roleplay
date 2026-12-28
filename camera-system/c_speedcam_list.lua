-- /showspeedcams: the list of all speedcams, for the staff.

local WINDOW_WIDTH, WINDOW_HEIGHT = 680, 420

local gui = nil -- the open window: { window, grid, columns, buttons, list }
local confirmDeleteID = nil

local function getSelected()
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
	local camera = getSelected()
	if not camera or camera.id ~= confirmDeleteID then
		confirmDeleteID = nil
	end
	for _, name in ipairs({ "edit", "goTo", "toggle", "delete" }) do
		guiSetEnabled(gui.buttons[name], camera ~= nil)
	end
	guiSetText(gui.buttons.toggle, camera and not camera.enabled and "Turn on" or "Turn off")
	guiSetText(gui.buttons.delete, confirmDeleteID and "Click again" or "Delete")
end

local function fillList(list)
	local selected = gui.list and getSelected()
	gui.list = list

	guiGridListClear(gui.grid)
	for _, camera in ipairs(list) do
		local row = guiGridListAddRow(gui.grid)
		guiGridListSetItemText(gui.grid, row, gui.columns.id, tostring(camera.id), false, true)
		guiGridListSetItemData(gui.grid, row, gui.columns.id, camera.id)
		guiGridListSetItemText(gui.grid, row, gui.columns.name, camera.name ~= "" and camera.name or "Speedcam #" .. camera.id, false, false)
		guiGridListSetItemText(gui.grid, row, gui.columns.zone, camera.zone, false, false)
		guiGridListSetItemText(gui.grid, row, gui.columns.limit, camera.limit .. " km/h", false, false)
		guiGridListSetItemText(gui.grid, row, gui.columns.status, (camera.enabled and "On" or "Off") .. (camera.hasPole and "" or ", no pole yet"), false, false)
		if camera.enabled then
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
	destroyElement(gui.window)
	gui = nil
	confirmDeleteID = nil
	showCursor(false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

local function onClick(button)
	if button ~= "left" or not gui then
		return
	end

	local buttons = gui.buttons
	if source == buttons.close then
		destroyWindow()
		triggerServerEvent("speedcam:windowClosed", resourceRoot)
		return
	elseif source == buttons.new then
		triggerServerEvent("speedcam:new", resourceRoot)
		return
	end

	local camera = getSelected()
	if camera and source == buttons.edit then
		triggerServerEvent("speedcam:edit", resourceRoot, camera.id)
	elseif camera and source == buttons.goTo then
		triggerServerEvent("speedcam:goTo", resourceRoot, camera.id)
	elseif camera and source == buttons.toggle then
		triggerServerEvent("speedcam:setEnabled", resourceRoot, camera.id, not camera.enabled)
	elseif camera and source == buttons.delete then
		if confirmDeleteID == camera.id then
			confirmDeleteID = nil
			triggerServerEvent("speedcam:delete", resourceRoot, camera.id)
		else
			confirmDeleteID = camera.id
		end
	end
	updateButtons()
end

addEvent("speedcam:openWindow", true)
addEventHandler("speedcam:openWindow", resourceRoot, function(list)
	destroyWindow()
	if getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 0, 0)
		triggerServerEvent("speedcam:windowClosed", resourceRoot)
		return
	end

	local screenWidth, screenHeight = guiGetScreenSize()
	local window = guiCreateWindow((screenWidth - WINDOW_WIDTH) / 2, (screenHeight - WINDOW_HEIGHT) / 2, WINDOW_WIDTH, WINDOW_HEIGHT, "Speedcams", false)
	guiWindowSetSizable(window, false)
	local grid = guiCreateGridList(10, 28, WINDOW_WIDTH - 20, WINDOW_HEIGHT - 82, false, window)
	guiGridListSetSortingEnabled(grid, false)

	gui = {
		window = window,
		grid = grid,
		columns = {
			id = guiGridListAddColumn(grid, "ID", 0.07),
			name = guiGridListAddColumn(grid, "Name", 0.31),
			zone = guiGridListAddColumn(grid, "Location", 0.24),
			limit = guiGridListAddColumn(grid, "Speed limit", 0.14),
			status = guiGridListAddColumn(grid, "Status", 0.18),
		},
		buttons = {},
	}
	for index, button in ipairs({ { "new", "New speedcam" }, { "edit", "Edit in 3D" }, { "goTo", "Go to" }, { "toggle", "Turn off" }, { "delete", "Delete" }, { "close", "Close" } }) do
		gui.buttons[button[1]] = guiCreateButton(10 + (index - 1) * 111, WINDOW_HEIGHT - 44, 105, 32, button[2], false, window)
	end
	addEventHandler("onClientGUIClick", window, onClick)

	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
	fillList(list)
end)

addEvent("speedcam:refresh", true)
addEventHandler("speedcam:refresh", resourceRoot, function(list)
	if gui then
		fillList(list)
	end
end)

addEvent("speedcam:closeWindow", true)
addEventHandler("speedcam:closeWindow", resourceRoot, destroyWindow)

addEventHandler("onClientResourceStop", resourceRoot, destroyWindow)
