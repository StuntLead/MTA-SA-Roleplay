--[[
	The fire station: the alarm that everybody close by sees and hears, the pole, the computer of the dispatcher, the
	practice fires and the firefighter at the reception.
]]

local HEAR_DISTANCE = 220
local LIGHT_DISTANCE = 120
local FLASH = 400 -- milliseconds
local SLIDE_TIME = 1300

local ZONES = { -- the places the voice can say, the longest names first
	"Los Santos International", "Mulholland Intersection", "Montgomery Intersection", "Easter Bay Chemicals", "Downtown Los Santos", "Conference Center",
	"Santa Maria Beach", "San Andreas Sound", "Flint Intersection", "Hankypanky Point", "Playa del Seville", "Blueberry Acres", "East Los Santos",
	"Fisher's Lagoon", "Pershing Square", "Palomino Creek", "Market Station", "Verdant Bluffs", "The Panopticon", "Hampton Barns", "Little Mexico",
	"Mount Chiliad", "Tierra Robada", "Unity Station", "Shady Creeks", "Back o Beyond", "Hilltop Farm", "Leafy Hollow", "Flint County", "Shady Cabin",
	"Verona Beach", "Willowfield", "Las Colinas", "Ocean Docks", "Beacon Hill", "Bone County", "Flint Range", "Angel Pine", "East Beach", "Fern Ridge",
	"Las Venturas", "Los Flores", "Montgomery", "Mulholland", "North Rock", "Red County", "San Fierro", "Whetstone", "Blueberry", "Dillimore", "El Corona",
	"Glen Park", "Jefferson", "Commerce", "Idlewood", "Richman", "The Farm", "Vinewood", "Ganton", "Marina", "Market", "Temple", "Rodeo", "Los Santos",
}

local alarm -- { lights = , sounds = , timers = }
local screenWidth, screenHeight = guiGetScreenSize()

-- THE ALARM

function findZone(place)
	place = tostring(place or "")
	for _, zone in ipairs(ZONES) do
		if place:find(zone, 1, true) then
			return "zone_" .. zone:lower():gsub("'", ""):gsub(" ", "_")
		end
	end
end

local function getDistanceToStation()
	if getElementInterior(localPlayer) ~= 0 or getElementDimension(localPlayer) ~= 0 then
		return math.huge
	end
	return getDistanceBetweenPoints3D(Station.SPEAKER.x, Station.SPEAKER.y, Station.SPEAKER.z, getElementPosition(localPlayer))
end

local function play(file, place, minDistance, maxDistance, volume, isLooped)
	local sound = playSound3D(file, place.x, place.y, place.z, isLooped == true)
	if sound and alarm then
		setSoundMinDistance(sound, minDistance)
		setSoundMaxDistance(sound, maxDistance)
		setSoundVolume(sound, volume)
		table.insert(alarm.sounds, sound)
	end
	return sound
end

-- One after another: tones, what happened, where, and who has to go.
local function speak(kind, place)
	local lines = { "station_tones", "voice/" .. kind }
	local zone = kind ~= "general" and findZone(place)
	if zone then
		table.insert(lines, "voice/" .. zone)
	end
	table.insert(lines, "voice/respond")

	local delay = 50
	for _, line in ipairs(lines) do
		table.insert(alarm.timers, setTimer(function()
			play("sounds/" .. line .. ".wav", Station.SPEAKER, 22, 60, 1)
		end, delay, 1))
		delay = delay + (LINE_LENGTHS[line] or 1500) + 150
	end
	return delay
end

local function stopAlarm()
	if not alarm then
		return
	end
	for _, list in ipairs({ alarm.lights, alarm.sounds }) do
		for _, element in ipairs(list) do
			if isElement(element) then
				destroyElement(element)
			end
		end
	end
	for _, timer in ipairs(alarm.timers) do
		if isTimer(timer) then
			killTimer(timer)
		end
	end
	alarm = nil
end

local function startAlarm(data)
	stopAlarm()
	alarm = { lights = {}, sounds = {}, timers = {} }
	play(":LSFD/beeperFD/alarm.mp3", Station.SIREN, 25, 170, 0.45, true)
	local length = speak(data.kind, data.place)
	table.insert(alarm.timers, setTimer(function()
		speak(data.kind, data.place)
	end, length + 2500, 2))

	for _, place in ipairs(Station.LIGHTS) do
		local light = createMarker(place[1], place[2], place[3], "corona", 1.6, 255, 20, 10, 0)
		if light then
			table.insert(alarm.lights, light)
		end
	end
	local isOn = false
	table.insert(alarm.timers, setTimer(function()
		isOn = not isOn
		for index, light in ipairs(alarm.lights) do
			if isElement(light) then
				setMarkerColor(light, 255, 20, 10, (index % 2 == 0) == isOn and 210 or 25)
			end
		end
	end, FLASH, 0))
end

-- Who comes closer during an alarm hears it too.
setTimer(function()
	local data = getElementData(resourceRoot, "station:alarm")
	local isNear = type(data) == "table" and getDistanceToStation() <= HEAR_DISTANCE
	if isNear and not alarm then
		startAlarm(data)
	elseif not isNear and alarm then
		stopAlarm()
	end
end, 500, 0)

-- POLE

local slide -- when it started

local function slideDown()
	if slide or isElementFrozen(localPlayer) then
		return
	end
	slide = getTickCount()
	setElementCollisionsEnabled(localPlayer, false)
	setElementFrozen(localPlayer, true)
	setPedRotation(localPlayer, 0)
	triggerServerEvent("station:pole", resourceRoot, true)
end

local function stopSliding()
	slide = nil
	setElementCollisionsEnabled(localPlayer, true)
	setElementFrozen(localPlayer, false)
end

addEventHandler("onClientPreRender", root, function()
	if slide then
		local share = math.min(1, (getTickCount() - slide) / SLIDE_TIME)
		setElementPosition(localPlayer, Station.POLE.x, Station.POLE.y - 0.32, Station.POLE.top + (Station.POLE.bottom - Station.POLE.top) * share * share, false)
		if share >= 1 or isPedDead(localPlayer) then
			stopSliding()
			triggerServerEvent("station:pole", resourceRoot, false)
		end
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if slide then
		stopSliding()
	end
end)

-- WINDOWS

local window

local function closeWindow()
	if window then
		destroyElement(window)
		window = nil
		guiSetInputMode("allow_binds")
		showCursor(false)
	end
end

local function createWindow(width, height, title)
	closeWindow()
	window = guiCreateWindow((screenWidth - width) / 2, (screenHeight - height) / 2, width, height, title, false)
	guiWindowSetSizable(window, false)
	showCursor(true)
	return window
end

local function addButton(x, y, width, height, text, action)
	local button = guiCreateButton(x, y, width, height, text, false, window)
	addEventHandler("onClientGUIClick", button, action, false)
	return button
end

local function openTraining()
	createWindow(300, 116 + #TRAININGS * 34, "Practice fires")
	for index, training in ipairs(TRAININGS) do
		addButton(14, 28 + (index - 1) * 34, 272, 28, training.name, function()
			closeWindow()
			triggerServerEvent("station:training", resourceRoot, index)
		end)
	end
	local y = 32 + #TRAININGS * 34
	addButton(14, y, 272, 28, "End the practice fire", function()
		closeWindow()
		triggerServerEvent("station:training", resourceRoot, false)
	end)
	addButton(14, y + 38, 272, 28, "Close", closeWindow)
end

addEvent("station:dispatch:open", true)
addEventHandler("station:dispatch:open", resourceRoot, function(incidents, crew)
	local width, height = 640, 420
	createWindow(width, height, "LSFD Dispatch")
	guiSetInputMode("no_binds_when_editing")

	local function addList(y, listHeight, columns, rows, emptyText)
		local list = guiCreateGridList(14, y, width - 28, listHeight, false, window)
		for _, column in ipairs(columns) do
			guiGridListAddColumn(list, column[1], column[2])
		end
		for _, row in ipairs(rows) do
			guiGridListAddRow(list, unpack(row))
		end
		if #rows == 0 then
			guiGridListAddRow(list, emptyText)
		end
	end
	local rows = {}
	for _, incident in ipairs(incidents) do
		table.insert(rows, { incident.what, incident.place, incident.state })
	end
	addList(28, 130, { { "Emergency", 0.25 }, { "Location", 0.45 }, { "State", 0.25 } }, rows, "Nothing burns")
	rows = {}
	for _, member in ipairs(crew) do
		table.insert(rows, { member.name, member.place, member.vehicle })
	end
	addList(166, 130, { { "On duty", 0.3 }, { "Where", 0.4 }, { "Vehicle", 0.25 } }, rows, "Nobody is on duty")

	local message = guiCreateEdit(14, 306, width - 142, 28, "", false, window)
	guiEditSetMaxLength(message, 120)
	local function send()
		local text = guiGetText(message)
		if text ~= "" then
			guiSetText(message, "")
			triggerServerEvent("station:radio", resourceRoot, text)
		end
	end
	addButton(width - 120, 306, 106, 28, "Send by radio", send)
	addEventHandler("onClientGUIAccepted", message, send, false)

	local part = (width - 28 - 24) / 4
	addButton(14, 344, part, 28, "Refresh", function()
		triggerServerEvent("station:dispatch", resourceRoot)
	end)
	addButton(14 + part + 8, 344, part, 28, "Open the garage", function()
		triggerServerEvent("station:doors", resourceRoot, true)
	end)
	addButton(14 + (part + 8) * 2, 344, part, 28, "Close the garage", function()
		triggerServerEvent("station:doors", resourceRoot, false)
	end)
	addButton(14 + (part + 8) * 3, 344, part, 28, "Sound the alarm", function()
		closeWindow()
		triggerServerEvent("station:alarmButton", resourceRoot)
	end)
	addButton(14, 380, width - 28, 28, "Close", closeWindow)
end)

addEventHandler("onClientPlayerWasted", localPlayer, closeWindow)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if window then
		guiSetInputMode("allow_binds")
		showCursor(false)
	end
end)

-- WHAT CAN BE DONE HERE

addEventHandler("lses:built", resourceRoot, function()
	local function addPlace(place, radius, text, action, isForEverybody)
		Prompt.add({ place.x, place.y, place.z, radius = radius, action = action, text = function()
			return (isForEverybody or LSES.isFirefighter(localPlayer)) and text or nil
		end })
	end
	createBlip(1247, -1250, 13.6, 20, 2, 255, 0, 0, 255, 0, 300)
	addPlace(Station.RECEPTION, 2, "Talk to Jacob", function()
		triggerServerEvent("station:talk", resourceRoot)
	end, true)
	addPlace(Station.ALARM_BUTTON, 1.4, "Sound the alarm", function()
		triggerServerEvent("station:alarmButton", resourceRoot)
	end)
	addPlace(Station.DISPATCH, 1.8, "Dispatch computer", function()
		triggerServerEvent("station:dispatch", resourceRoot)
	end)
	addPlace({ x = Station.POLE.x, y = Station.POLE.y, z = Station.POLE.top }, 1.9, "Slide down the pole", slideDown, true)
	addPlace(Station.TRAINING, 2, "Practice fires", openTraining)
end)
