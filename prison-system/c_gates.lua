-- The window for the gates and the alarm, and what the alarm sounds and looks like.

local SIRENS = {
	-- x, y, z, int, dim, how far it can be heard, volume
	{ 2550, -1293.9, 1036, 2, 18, 60, 0.45 }, -- the cell block
	{ 2572, -1293.9, 1045, 2, 18, 45, 0.35 }, -- the mess hall
	{ 2550, -1293.9, 1056, 2, 18, 60, 0.3 }, -- the staff floor
	{ 1022.6, -287.6, 90, 0, 0, 350, 0.8 }, -- the water tower
	{ 1104, -323, 84, 0, 0, 200, 0.6 }, -- the yard
}
local LIGHTS = {
	-- x, y, z, int, dim, size
	{ 2543.5, -1302.4, 1035.6, 2, 18, 1.2 }, { 2556.5, -1302.4, 1035.6, 2, 18, 1.2 }, { 2543.5, -1285.2, 1035.6, 2, 18, 1.2 }, { 2556.5, -1285.2, 1035.6, 2, 18, 1.2 },
	{ 2534.5, -1293.9, 1032.9, 2, 18, 0.8 }, { 1027.4, -356.5, 79, 0, 0, 2 }, { 1051.4, -331, 80, 0, 0, 2 }, { 1089.4, -309, 78, 0, 0, 1.5 },
}
local FLASH_TIME = 600 -- milliseconds
local LAST_SEEN_TIME = 120000 -- how long officers see where a prisoner got away

local window, grid, alarmButton
local sirens, lights, flashTimer = {}, {}, nil
local isAlarmOn = false

function isGateWindowOpen()
	return isElement(window)
end

local function closeWindow()
	if isElement(window) then
		destroyElement(window)
	end
	window = nil
	updatePrisonCursor()
end

local function getSelectedGate()
	local row = guiGridListGetSelectedItem(grid)
	return row and row >= 0 and guiGridListGetItemData(grid, row, 1) or nil
end

local function setGates(what, isOpen)
	if what then
		triggerServerEvent("prison:setGates", resourceRoot, what, isOpen)
	else
		showError("Make a selection first.")
	end
end

local function openWindow()
	window = createCenteredWindow(420, 440, "Gates of the Federal Prison")
	grid = guiCreateGridList(10, 25, 250, 405, false, window)
	guiGridListSetSortingEnabled(grid, false)
	guiGridListAddColumn(grid, "Gate", 0.62)
	guiGridListAddColumn(grid, "State", 0.26)
	addEventHandler("onClientGUIDoubleClick", grid, function()
		local row = guiGridListGetSelectedItem(grid)
		if row and row >= 0 then
			setGates(getSelectedGate(), guiGridListGetItemText(grid, row, 2) ~= "Open")
		end
	end, false)

	local function addButton(y, height, text, onClick)
		local button = guiCreateButton(270, y, 140, height, text, false, window)
		guiSetProperty(button, "NormalTextColour", "FFAAAAAA")
		addEventHandler("onClientGUIClick", button, function(key)
			if key == "left" then
				onClick()
			end
		end, false)
		return button
	end
	addButton(25, 34, "Open this gate", function() setGates(getSelectedGate(), true) end)
	addButton(63, 34, "Close this gate", function() setGates(getSelectedGate(), false) end)
	addButton(117, 34, "Open all cells", function() setGates("cells", true) end)
	addButton(155, 34, "Close all cells", function() setGates("cells", false) end)
	addButton(193, 34, "Close all gates", function() setGates("all", false) end)
	alarmButton = addButton(247, 60, "", function() triggerServerEvent("prison:setAlarm", resourceRoot, not isAlarmOn) end)
	addButton(396, 34, "Close", closeWindow)
end

-- In the order 1A, 2A, ... 12B, and the other gates by their names after them.
local function getSortKey(name)
	local number, block = name:match("^Cell (%d+)(%a)$")
	return number and ("0%s%03d"):format(block, number) or "1" .. name
end

local function updateAlarmButton()
	if isElement(window) then
		guiSetText(alarmButton, isAlarmOn and "Turn the alarm off" or "ALARM\nand lockdown")
		guiSetProperty(alarmButton, "NormalTextColour", isAlarmOn and "FF00FF00" or "FFFF3C3C")
	end
end

addEvent("prison:gates", true)
addEventHandler("prison:gates", resourceRoot, function(gates, _, isOpening)
	if not isElement(window) then
		if not isOpening then
			return
		end
		openWindow()
	end
	local selected = getSelectedGate()
	table.sort(gates, function(a, b)
		return getSortKey(a[1]) < getSortKey(b[1])
	end)
	guiGridListClear(grid)
	for _, gate in ipairs(gates) do
		local row = guiGridListAddRow(grid)
		guiGridListSetItemText(grid, row, 1, gate[1], false, false)
		guiGridListSetItemText(grid, row, 2, gate[2] and "Open" or "Closed", false, false)
		guiGridListSetItemData(grid, row, 1, gate[1])
		guiGridListSetItemColor(grid, row, 2, gate[2] and 0 or 255, gate[2] and 255 or 60, gate[2] and 0 or 60)
		if gate[1] == selected then
			guiGridListSetSelectedItem(grid, row, 1)
		end
	end
	if #gates == 0 then
		guiGridListSetItemText(grid, guiGridListAddRow(grid), 1, "No gates yet: /setupprison", false, false)
	end
	updateAlarmButton()
	updatePrisonCursor()
end)

addEvent("prison:gatesSound", true)
addEventHandler("prison:gatesSound", resourceRoot, function(areMany)
	if not areMany then
		playSound("singlegate.mp3")
		return
	end
	playSound("buzz.wav")
	setTimer(function()
		playSound("allgates.mp3")
	end, 900, 1)
end)

-- THE ALARM

local function stopAlarm()
	for _, elements in ipairs({ sirens, lights }) do
		for index, element in ipairs(elements) do
			if isElement(element) then
				destroyElement(element)
			end
			elements[index] = nil
		end
	end
	if isTimer(flashTimer) then
		killTimer(flashTimer)
	end
end

local function startAlarm()
	stopAlarm()
	for _, place in ipairs(SIRENS) do
		local sound = playSound3D("siren.wav", place[1], place[2], place[3], true)
		if sound then
			setElementInterior(sound, place[4])
			setElementDimension(sound, place[5])
			setSoundMinDistance(sound, place[6] / 8)
			setSoundMaxDistance(sound, place[6])
			setSoundVolume(sound, place[7])
			table.insert(sirens, sound)
		end
	end
	for _, place in ipairs(LIGHTS) do
		local light = createMarker(place[1], place[2], place[3], "corona", place[6], 255, 0, 0, 200)
		setElementInterior(light, place[4])
		setElementDimension(light, place[5])
		table.insert(lights, light)
	end
	local isBright = true
	flashTimer = setTimer(function()
		isBright = not isBright
		for _, light in ipairs(lights) do
			setMarkerColor(light, 255, 0, 0, isBright and 200 or 0)
		end
	end, FLASH_TIME, 0)
end

local function updateAlarm()
	local isOn = getElementData(resourceRoot, "prison:alarm") == true
	if isOn ~= isAlarmOn then
		isAlarmOn = isOn
		if isOn then
			startAlarm()
		else
			stopAlarm()
		end
		updateAlarmButton()
	end
end
addEventHandler("onClientResourceStart", resourceRoot, updateAlarm)
addEventHandler("onClientElementDataChange", resourceRoot, function(name)
	if source == resourceRoot and name == "prison:alarm" then
		updateAlarm()
	end
end)

-- For officers on duty: a prisoner got away.
addEvent("prison:escape", true)
addEventHandler("prison:escape", resourceRoot, function(position, isOutside)
	playSound("buzz.wav")
	if isOutside then
		local blip = createBlip(position[1], position[2], position[3], 0, 3, 255, 0, 0, 255, 100)
		setTimer(function()
			if isElement(blip) then
				destroyElement(blip)
			end
		end, LAST_SEEN_TIME, 1)
	end
end)
