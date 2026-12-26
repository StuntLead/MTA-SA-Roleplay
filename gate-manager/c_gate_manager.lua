-- The /gates window: every gate, nearest first. Creating and editing happens in the 3D editor.

local WINDOW_WIDTH, WINDOW_HEIGHT = 760, 480

local gui = nil

local function getSelectedGate()
	local row = guiGridListGetSelectedItem(gui.grid)
	return row >= 0 and gui.gates[row + 1] or nil
end

local function refreshButtons()
	local hasGate = getSelectedGate() ~= nil
	guiSetEnabled(gui.edit, hasGate)
	guiSetEnabled(gui.duplicate, hasGate)
	guiSetEnabled(gui.goTo, hasGate)
	guiSetEnabled(gui.delete, hasGate)
	guiSetText(gui.delete, gui.confirmDelete and "Click again" or "Delete")
end

local function formatDistance(gate)
	if not gate.distance then
		return ("Int %d, dim %d"):format(gate.interior, gate.dimension)
	end
	return ("%d m"):format(gate.distance)
end

local function refreshList()
	local search = guiGetText(gui.search):lower()
	guiGridListClear(gui.grid)
	gui.gates = {}
	gui.confirmDelete = false
	for _, gate in ipairs(gui.allGates) do
		local gateType = Gates.TYPES[gate.type]
		local opensFor = (gateType and gateType.label or "Unknown") .. (gate.code ~= "" and ": " .. gate.code or "")
		local texts = { tostring(gate.id), gate.note, gate.model .. " " .. getGateModelName(gate.model), opensFor, formatDistance(gate), gate.creator }
		if table.concat(texts, " "):lower():find(search, 1, true) then
			table.insert(gui.gates, gate)
			local row = guiGridListAddRow(gui.grid)
			for column, text in ipairs(texts) do
				guiGridListSetItemText(gui.grid, row, column, text, false, false)
			end
		end
	end
	refreshButtons()
end

-- Gates in another interior or dimension have no distance and go last.
local function sortGates(gates)
	local x, y, z = getElementPosition(localPlayer)
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	for _, gate in ipairs(gates) do
		if gate.interior == interior and gate.dimension == dimension then
			gate.distance = getDistanceBetweenPoints3D(x, y, z, gate.x, gate.y, gate.z)
		end
	end
	table.sort(gates, function(first, second)
		local firstDistance, secondDistance = first.distance or math.huge, second.distance or math.huge
		if firstDistance ~= secondDistance then
			return firstDistance < secondDistance
		end
		return first.id < second.id
	end)
end

function closeGateList()
	if gui then
		destroyElement(gui.window)
		gui = nil
		showCursor(false)
		guiSetInputMode("allow_binds")
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function editSelectedGate()
	local gate = getSelectedGate()
	if gate then
		triggerServerEvent("gates:edit", resourceRoot, gate.id)
	end
end

local function onListClick(button)
	if button ~= "left" then
		return
	end

	local gate = getSelectedGate()
	if source == gui.create then
		triggerServerEvent("gates:edit", resourceRoot, false)
	elseif source == gui.edit then
		editSelectedGate()
	elseif source == gui.duplicate and gate then
		triggerServerEvent("gates:duplicate", resourceRoot, gate.id)
	elseif source == gui.goTo and gate then
		triggerServerEvent("gotoGate", localPlayer, localPlayer, "gotogate", gate.id)
		closeGateList()
	elseif source == gui.delete and gate then
		if gui.confirmDelete then
			triggerServerEvent("delGate", localPlayer, localPlayer, "gates", gate.id)
		end
		gui.confirmDelete = not gui.confirmDelete
		refreshButtons()
	elseif source == gui.reload then
		triggerServerEvent("reloadGates", localPlayer, localPlayer)
	elseif source == gui.close then
		closeGateList()
	elseif source == gui.grid then
		gui.confirmDelete = false
		refreshButtons()
	end
end

local function createWindow()
	local screenWidth, screenHeight = guiGetScreenSize()
	local window = guiCreateWindow((screenWidth - WINDOW_WIDTH) / 2, (screenHeight - WINDOW_HEIGHT) / 2, WINDOW_WIDTH, WINDOW_HEIGHT, "Gates", false)
	guiWindowSetSizable(window, false)
	gui = { window = window }

	guiCreateLabel(10, 30, 50, 20, "Search:", false, window)
	gui.search = guiCreateEdit(60, 26, 690, 24, "", false, window)
	gui.grid = guiCreateGridList(10, 56, 740, 380, false, window)
	guiGridListSetSortingEnabled(gui.grid, false)
	for _, column in ipairs({ { "ID", 0.06 }, { "Description", 0.27 }, { "Model", 0.21 }, { "Opens for", 0.2 }, { "Distance", 0.11 }, { "Creator", 0.1 } }) do
		guiGridListAddColumn(gui.grid, column[1], column[2])
	end

	local function addButton(index, text)
		return guiCreateButton(10 + (index - 1) * 106, 444, 104, 28, text, false, window)
	end
	gui.create = addButton(1, "New gate")
	gui.edit = addButton(2, "Edit")
	gui.duplicate = addButton(3, "Duplicate")
	gui.goTo = addButton(4, "Go to")
	gui.delete = addButton(5, "Delete")
	gui.reload = addButton(6, "Reload all gates")
	gui.close = addButton(7, "Close")

	showCursor(true)
	guiSetInputMode("no_binds_when_editing")
	setElementData(localPlayer, "exclusiveGUI", true, false)
	addEventHandler("onClientGUIClick", window, onListClick)
	addEventHandler("onClientGUIDoubleClick", gui.grid, editSelectedGate)
	addEventHandler("onClientGUIChanged", gui.search, refreshList)
end

addEvent("gates:list", true)
addEventHandler("gates:list", resourceRoot, function(gates)
	if isGateEditorOpen() then
		return
	end
	if not gui then
		if getElementData(localPlayer, "exclusiveGUI") then
			outputChatBox("Close the other window first.", 255, 0, 0)
			return
		end
		createWindow()
	end
	sortGates(gates)
	gui.allGates = gates
	refreshList()
end)

addEventHandler("onClientResourceStop", resourceRoot, closeGateList)
