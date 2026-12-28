--[[
	The alarm of the fire station: a siren, red lights, a voice that says what happened, and the garage doors open. LSFD
	starts it with soundStationAlarm. Also the pole, the dispatch computer and the practice fires.
]]

local ALARM_SECONDS = 50
local DOOR_INTERVAL = 20 -- the doors close by themselves a little later than that
local DOORS = "Fire Station: Garage door"
local KINDS = { vehicle = true, house = true, explosion = true, general = true }
local BUTTON_PAUSE = 60

local alarmTimer
local lastButton = 0

local function setDoorsOpen(isOpen)
	local gates = getResourceFromName("gate-manager")
	if gates and getResourceState(gates) == "running" then
		exports["gate-manager"]:setGatesOpen(DOORS, isOpen)
	end
end

local function openDoors(times)
	setDoorsOpen(true)
	if times > 1 then
		setTimer(openDoors, DOOR_INTERVAL * 1000, 1, times - 1)
	end
end

--Exported
-- kind is what the voice says. Returns false when the new station isn't built, then LSFD plays its old siren.
function soundStationAlarm(kind, place)
	if not LSES.isBuilt() then
		return false
	end
	if isTimer(alarmTimer) then
		return true -- it sounds already
	end
	setElementData(resourceRoot, "station:alarm", { kind = KINDS[kind] and kind or "general", place = type(place) == "string" and place or false })
	alarmTimer = setTimer(function()
		setElementData(resourceRoot, "station:alarm", false)
	end, ALARM_SECONDS * 1000, 1)
	openDoors(math.ceil(ALARM_SECONDS / DOOR_INTERVAL))
	return true
end

local function isAt(player, place, distance)
	return LSES.isBuilt() and getElementData(player, "loggedin") == 1 and not isPedDead(player) and LSES.isFirefighter(player)
		and LSES.isWithin(player, place.x, place.y, place.z, distance or 3)
end

local function isStationRunning()
	local station = getResourceFromName("LSFD")
	return station and getResourceState(station) == "running"
end

addEvent("station:alarmButton", true)
addEventHandler("station:alarmButton", resourceRoot, function()
	if not isAt(client, Station.ALARM_BUTTON, 5) or not isStationRunning() then
		return
	end
	if getTickCount() - lastButton < BUTTON_PAUSE * 1000 then
		outputChatBox("The alarm was just used. Wait a minute.", client, 255, 0, 0)
		return
	end
	lastButton = getTickCount()
	triggerEvent("sendAme", client, "hits the alarm button.")
	exports.LSFD:soundAlarm(exports.global:getPlayerName(client):gsub("_", " ") .. " has triggered the LSFD alarm.", "general")
end)

-- THE COMPUTER OF THE DISPATCHER

local function getIncidents()
	local incidents = {}
	for _, fire in ipairs(getFires()) do
		table.insert(incidents, { what = fire.isTraining and "Practice fire" or "Building on fire", place = fire.place, state = fire.burning .. " spots burn" })
	end
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		if getElementData(vehicle, "vehicle:burning") then
			table.insert(incidents, { what = "Vehicle fire", place = exports.global:getElementZoneName(vehicle), state = exports.global:getVehicleName(vehicle) })
		end
	end
	return incidents
end

local function getCrew()
	local crew = {}
	for _, player in ipairs(exports.factions:getPlayersInFaction(LSES.FIRE_FACTION)) do
		if exports.factions:getCurrentFactionDuty(player) == LSES.FIRE_FACTION then
			local vehicle = getPedOccupiedVehicle(player)
			table.insert(crew, {
				name = exports.global:getPlayerName(player):gsub("_", " "),
				place = exports.global:getElementZoneName(player),
				vehicle = vehicle and exports.global:getVehicleName(vehicle) or "on foot",
			})
		end
	end
	return crew
end

addEvent("station:dispatch", true)
addEventHandler("station:dispatch", resourceRoot, function()
	if isAt(client, Station.DISPATCH) then
		triggerClientEvent(client, "station:dispatch:open", resourceRoot, getIncidents(), getCrew())
	end
end)

addEvent("station:doors", true)
addEventHandler("station:doors", resourceRoot, function(isOpen)
	if isAt(client, Station.DISPATCH, 6) then
		setDoorsOpen(isOpen == true)
	end
end)

addEvent("station:radio", true)
addEventHandler("station:radio", resourceRoot, function(text)
	if type(text) ~= "string" or not isAt(client, Station.DISPATCH, 6) or not isStationRunning() then
		return
	end
	text = text:gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if text ~= "" and utf8.len(text) then
		exports.LSFD:tellFirefighters({ "[RADIO] Dispatch, " .. exports.global:getPlayerName(client):gsub("_", " ") .. ": " .. utf8.sub(text, 1, 120) }, true)
	end
end)

-- POLE

addEvent("station:pole", true)
addEventHandler("station:pole", resourceRoot, function(isSliding)
	if isPedDead(client) or getPedOccupiedVehicle(client) then
		return
	end
	if isSliding == true and LSES.isWithin(client, Station.POLE.x, Station.POLE.y, Station.POLE.top, 3) then
		setPedAnimation(client, "ped", "abseil", -1, true, false, false, true)
	else
		setPedAnimation(client)
	end
end)

-- PRACTICE FIRES

addEvent("station:training", true)
addEventHandler("station:training", resourceRoot, function(number)
	if isAt(client, Station.TRAINING, 4) then
		if number then
			startTraining(client, number)
		else
			endTraining()
		end
	end
end)

-- THE FIREFIGHTER AT THE RECEPTION

local lastVisitor = 0

addEvent("station:talk", true)
addEventHandler("station:talk", resourceRoot, function()
	local ped = getElementData(resourceRoot, "hospital:firefighter")
	if not isElement(ped) or getElementData(client, "loggedin") ~= 1 or isPedDead(client)
		or not LSES.isWithin(client, Station.RECEPTION.x, Station.RECEPTION.y, Station.RECEPTION.z, 4) then
		return
	end
	if LSES.isFirefighter(client) then
		exports["chat-system"]:localIC(ped, "Welcome back! The gear is in the locker room, the dispatcher sits next door.", 1)
	elseif getTickCount() - lastVisitor < 30000 then
		exports["chat-system"]:localIC(ped, "I already called my colleagues. Please wait here.", 1)
	else
		lastVisitor = getTickCount()
		exports["chat-system"]:localIC(ped, "Welcome to the fire station! I'll tell the crew that you are here. In an emergency, please call 911.", 1)
		if isStationRunning() then
			exports.LSFD:tellFirefighters({ "[RADIO] Jacob here. " .. exports.global:getPlayerName(client):gsub("_", " ") .. " is waiting at the reception of the fire station." })
		end
	end
end)
