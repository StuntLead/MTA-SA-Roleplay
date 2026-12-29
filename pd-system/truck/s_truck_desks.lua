--[[
	The work places in the command truck: the map table, the 911 desk, the red phone, the rack with the phone tracker and the
	jammer, and the recorder in the interview room. Everything works through the police computer (mdc) and the phones (phone).
]]

local MAP_INTERVAL, CALLS_INTERVAL = 2000, 6000
local TRACK_INTERVAL = 10000
local JAM_INTERVAL = 2000
local LOG_LENGTH = 15
local NOTE_LENGTH = 900 -- letters of an interview on a note
local EMERGENCY_TYPES = { [2] = true, [3] = true, [4] = true } -- types of factions that a jammer spares, as with /backup

local marks = {} -- { id, kind, x, y, name = of the officer }, the same ones in all trucks
local markID, marksVersion = 0, 0
local seenMarks = {} -- [player] = version
local jammed = {} -- [player] = true
local trackLog = {} -- the last searches: { officer, number, time }
local callsOf = {} -- [player] = true, who has the window of the 911 desk open

local function getDesk(name)
	local resource = getResourceFromName(name)
	return resource and getResourceState(resource) == "running" and exports[name] or nil
end

local function send(player, name, ...)
	triggerClientEvent(player, "truck:window", resourceRoot, name, ...)
end

local function getName(player)
	return exports.global:getPlayerName(player)
end

---- The map table

local function getOutside(element)
	local mdc = getDesk("mdc")
	if mdc then
		return mdc:getOutsidePosition(element)
	end
end

local function getUnits()
	local mdc = getDesk("mdc")
	return mdc and mdc:getPoliceUnits() or {}
end

local function getMapOf(truck)
	local track = truck.track
	return {
		marks = marks,
		track = track and { x = track.x, y = track.y, radius = track.radius, number = track.number } or nil,
	}
end

local function sendMarks(player)
	seenMarks[player] = marksVersion
	triggerClientEvent(player, "truck:marks", resourceRoot, marks)
end

-- All officers have the marks on their radar.
local function updateMarks()
	for _, player in ipairs(getElementsByType("player")) do
		if Truck.isOfficer(player) then
			if seenMarks[player] ~= marksVersion then
				sendMarks(player)
			end
		elseif seenMarks[player] then
			seenMarks[player] = nil
			triggerClientEvent(player, "truck:marks", resourceRoot, {})
		end
	end
end

local function sendMaps()
	local units
	for _, truck in pairs(Truck.trucks) do
		local audience = Truck.getAudience(truck)
		if #audience > 0 then
			units = units or getUnits()
			triggerClientEvent(audience, "truck:map", resourceRoot, units, getMapOf(truck))
		end
	end
	updateMarks()
end

local function findKind(id)
	for _, kind in ipairs(Truck.MARKS) do
		if kind.id == id then
			return kind
		end
	end
end

Truck.on("mark", function(player, truck, id, x, y)
	local kind = findKind(id)
	if not Truck.isOfficer(player) or not kind or type(x) ~= "number" or type(y) ~= "number" or not (math.abs(x) <= 3000 and math.abs(y) <= 3000) then
		return
	elseif #marks >= Truck.MAX_MARKS then
		return Truck.tell(player, "There are already " .. Truck.MAX_MARKS .. " marks on the map. Take one away first.", true)
	end
	markID, marksVersion = markID + 1, marksVersion + 1
	table.insert(marks, { id = markID, kind = id, x = x, y = y, name = getName(player) })
	for _, officer in ipairs(getElementsByType("player")) do
		if Truck.isOfficer(officer) then
			Truck.tell(officer, "[Command truck] " .. kind.name .. " in " .. getZoneName(x, y, 10) .. ", marked by " .. getName(player) .. ". It is on your map.")
		end
	end
	sendMaps()
end)

Truck.on("removeMark", function(player, _, id)
	for index, mark in ipairs(marks) do
		if mark.id == id and Truck.isOfficer(player) then
			table.remove(marks, index)
			marksVersion = marksVersion + 1
			return sendMaps()
		end
	end
end)

---- The 911 desk

local function askCalls()
	local mdc = getDesk("mdc")
	if mdc and next(callsOf) then
		mdc:sendOpenCalls()
	end
end

-- The answer of the police computer
addEvent("mdc:openCalls", false)
addEventHandler("mdc:openCalls", root, function(calls)
	local list = {}
	for player in pairs(callsOf) do
		if isElement(player) and Truck.isOfficer(player) and Truck.getOf(player) then
			table.insert(list, player)
		else
			callsOf[player] = nil
		end
	end
	if #list > 0 then
		send(list, "calls", calls, getUnits())
	end
end)

Truck.on("calls", function(player, _, isOpen)
	if isOpen and Truck.isOfficer(player) then
		callsOf[player] = true
		askCalls()
	else
		callsOf[player] = nil
	end
end)

-- Sends a unit to a call. unit: the element of the officer
Truck.on("sendUnit", function(player, _, callID, unit, x, y, text)
	local mdc = getDesk("mdc")
	if not mdc or not Truck.isOfficer(player) or not isElement(unit) or getElementType(unit) ~= "player" or not tonumber(callID) then
		return
	end
	text = utf8.sub(tostring(text or ""), 1, 120)
	mdc:assignCall(tonumber(callID), unit)
	outputChatBox("[Dispatch] " .. getName(player) .. " sends you to 911 call #" .. callID .. ": " .. text, unit, 95, 170, 255)
	if type(x) == "number" and type(y) == "number" and math.abs(x) < 6000 and math.abs(y) < 6000 then
		triggerClientEvent(unit, "truck:destination", resourceRoot, x, y)
		outputChatBox("[Dispatch] The place is on your GPS.", unit, 95, 170, 255)
	end
	Truck.tell(player, getName(unit) .. " is on the way to call #" .. callID .. ".")
	setTimer(askCalls, 600, 1)
end)

Truck.on("closeCall", function(player, _, callID)
	local mdc = getDesk("mdc")
	if mdc and Truck.isOfficer(player) and tonumber(callID) then
		mdc:closeCall(tonumber(callID), player)
		setTimer(askCalls, 600, 1)
	end
end)

---- The rack: tracker and jammer

local function sendRack(truck, players)
	local now = getTickCount()
	players = players or Truck.getAudience(truck)
	if #players > 0 then
		send(players, "rack", {
			track = truck.track and { number = truck.track.number, isSmall = truck.track.radius == Truck.TRACK_SMALL } or nil,
			log = trackLog, trackMessage = truck.trackMessage,
			jammerLeft = truck.jammerEnd and math.max(0, truck.jammerEnd - now) or nil,
			cooling = truck.coolingEnd and truck.coolingEnd > now and truck.coolingEnd - now or nil,
			battery = truck.battery, isMoving = truck.movingUntil and now < truck.movingUntil or false,
		})
	end
end

Truck.on("rack", function(player, truck)
	sendRack(truck, { player })
end)

function Truck.stopTracker(truck, message)
	if truck.track then
		truck.track = nil
		truck.trackMessage = message
		sendRack(truck)
	end
end

local function placeCircle(track, x, y)
	local angle, away = math.random() * math.pi * 2, math.random() * track.radius * 0.7
	track.x, track.y = x + math.cos(angle) * away, y + math.sin(angle) * away
end

-- Where the phone is, or nothing and why not
local function locate(number)
	local phone = getDesk("phone")
	if not phone then
		return nil, "The phone network doesn't answer."
	end
	local status, owner = phone:findPhone(number)
	if status == "unknown" then
		return nil, "There is no phone with this number."
	elseif status ~= "on" then
		return nil, "The phone is turned off."
	end
	local x, y = getOutside(owner)
	if not x then
		return nil, "The signal is too weak."
	end
	return x, y
end

local function stepTracker(truck)
	local track = truck.track
	if not track then
		return
	end
	local x, y = locate(track.number)
	if not x then
		for _, player in ipairs(Truck.getAudience(truck)) do
			Truck.tell(player, "The tracker lost the phone " .. track.number .. ". " .. y, true)
		end
		return Truck.stopTracker(truck, y)
	end
	if track.radius ~= Truck.TRACK_SMALL and getTickCount() - track.since >= Truck.TRACK_TIME * 1000 then
		track.radius = Truck.TRACK_SMALL
		for _, player in ipairs(Truck.getAudience(truck)) do
			Truck.tell(player, "The tracker knows better where the phone " .. track.number .. " is. Look at the map table.")
		end
	end
	placeCircle(track, x, y)
	sendRack(truck)
	sendMaps()
end

Truck.on("track", function(player, truck, number)
	number = tonumber(number)
	if not Truck.isOfficer(player) then
		return
	elseif not number then
		return Truck.stopTracker(truck)
	elseif not Truck.isReady(truck) then
		return Truck.tell(player, "The tracker only works when the truck is set up.", true)
	elseif truck.state.broken.dish then
		return Truck.tell(player, "The satellite dish is broken. Somebody has to repair it first.", true)
	end
	table.insert(trackLog, 1, { officer = getName(player), number = number, time = getRealTime().timestamp })
	trackLog[LOG_LENGTH + 1] = nil
	Truck.log(player, "SEARCHED FOR THE PHONE " .. number)
	truck.trackMessage = nil
	local x, y = locate(number)
	if not x then
		truck.track, truck.trackMessage = nil, y
		return sendRack(truck)
	end
	truck.track = { number = number, radius = Truck.TRACK_BIG, since = getTickCount() }
	placeCircle(truck.track, x, y)
	sendRack(truck)
	sendMaps()
end)

local function setJammed(player, isJammed)
	if jammed[player] ~= (isJammed or nil) then
		jammed[player] = isJammed or nil
		if isElement(player) then
			setElementData(player, "jammed", isJammed and true or nil, false) -- phone and chat-system look at it
		end
	end
end

local function isSpared(player)
	local faction = tonumber(exports.factions:getCurrentFactionDuty(player) or nil)
	local team = faction and exports.factions:getFactionFromID(faction)
	return team and EMERGENCY_TYPES[tonumber(getElementData(team, "type"))] == true
end

local function updateJammed()
	local active = {}
	for _, truck in pairs(Truck.trucks) do
		if truck.jammerEnd then
			table.insert(active, truck)
		end
	end
	if #active == 0 and not next(jammed) then
		return
	end
	for _, player in ipairs(getElementsByType("player")) do
		local isJammed = false
		if #active > 0 and getElementData(player, "loggedin") == 1 and not isSpared(player) then
			local x, y = getOutside(player)
			for _, truck in ipairs(active) do
				if x and getDistanceBetweenPoints2D(x, y, truck.x, truck.y) < Truck.JAMMER_RANGE then
					isJammed = true
				end
			end
		end
		setJammed(player, isJammed)
	end
end

function Truck.stopJammer(truck, message)
	if not truck.jammerEnd then
		return
	end
	truck.jammerEnd = nil
	truck.coolingEnd = getTickCount() + Truck.JAMMER_COOLING * 1000
	Truck.change(truck, "jammer", false)
	updateJammed()
	sendRack(truck)
	for _, player in ipairs(Truck.getAudience(truck)) do
		Truck.tell(player, message or "The jammer is off.")
	end
end

Truck.on("jammer", function(player, truck)
	if not Truck.isOfficer(player) then
		return
	elseif truck.jammerEnd then
		Truck.log(player, "TURNED OFF THE JAMMER")
		return Truck.stopJammer(truck)
	elseif not Truck.isReady(truck) then
		return Truck.tell(player, "The jammer only works when the truck is set up.", true)
	elseif truck.state.broken.mast then
		return Truck.tell(player, "The mast is broken. Somebody has to repair it first.", true)
	elseif truck.coolingEnd and getTickCount() < truck.coolingEnd then
		return Truck.tell(player, "The jammer is too hot. It works again in " .. math.ceil((truck.coolingEnd - getTickCount()) / 60000) .. " minutes.", true)
	end
	truck.jammerEnd = getTickCount() + Truck.JAMMER_TIME * 1000
	Truck.change(truck, "jammer", true)
	Truck.log(player, "TURNED ON THE JAMMER")
	updateJammed()
	sendRack(truck)
	for _, person in ipairs(Truck.getAudience(truck)) do
		Truck.tell(person, "The jammer is on for " .. Truck.JAMMER_TIME / 60 .. " minutes. Phones and radios within " .. Truck.JAMMER_RANGE .. " metres are dead, except those of police, medics and firefighters.")
	end
end)

---- The red phone

Truck.on("redPhone", function(player, truck, number)
	local phone = getDesk("phone")
	number = tonumber(number)
	if not phone or not Truck.isOfficer(player) then
		return
	elseif not number then
		return phone:endRedCall(player)
	end
	for _, person in ipairs(Truck.getPeople(truck)) do
		if person ~= player and phone:isOnRedPhone(person) then
			return send(player, "phone", "Somebody else uses the red phone.")
		end
	end
	local problem = phone:startRedCall(player, number)
	if problem then
		return send(player, "phone", problem)
	end
	exports.global:sendLocalMeAction(player, "picks up the red phone.")
	Truck.log(player, "RED PHONE CALLS " .. number)
	send(player, "phone", nil, true)
end)

-- The red phone has a cable: who walks away hangs up.
local function checkRedPhone()
	local phone = getDesk("phone")
	for _, truck in pairs(Truck.trucks) do
		for _, player in ipairs(phone and Truck.getPeople(truck) or {}) do
			local x, y, z = Truck.toRoom(1.2, -1.9, 1)
			if phone:isOnRedPhone(player) and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) > 4 then
				phone:endRedCall(player)
				Truck.tell(player, "You hung up the red phone, because you walked away from it.")
			end
		end
	end
end

---- The interview room

local function isInInterview(player, truck)
	local _, y = getElementPosition(player)
	return getElementDimension(player) == truck.dimension and getElementInterior(player) == Truck.INTERIOR and y < Truck.ROOM[2] + Truck.INTERVIEW_Y
end

Truck.on("record", function(player, truck)
	if not Truck.isOfficer(player) or not isInInterview(player, truck) then
		return
	elseif not truck.record then
		truck.record = { lines = {}, officer = getName(player), time = getRealTime() }
		exports.global:sendLocalMeAction(player, "starts the recorder on the table.")
		return Truck.tell(player, "The recorder is on. Press the key again to stop it, then you get the interview on a note.")
	end
	local record = truck.record
	truck.record = nil
	exports.global:sendLocalMeAction(player, "stops the recorder on the table.")
	if #record.lines == 0 then
		return Truck.tell(player, "The recorder is off. Nobody said anything.")
	end
	local text = ("LSPD interview, %02d/%02d/%04d %02d:%02d, by %s: "):format(record.time.monthday, record.time.month + 1, record.time.year + 1900,
		record.time.hour, record.time.minute, record.officer) .. table.concat(record.lines, " / ")
	if utf8.len(text) > NOTE_LENGTH then
		text = utf8.sub(text, 1, NOTE_LENGTH - 3) .. "..."
	end
	if exports.global:giveItem(player, 72, text) then
		Truck.tell(player, "The recorder is off. The interview is on a note in your inventory.")
	else
		Truck.tell(player, "The recorder is off, but your inventory is full, so there is no note.", true)
	end
	Truck.log(player, "INTERVIEW: " .. text)
end)

addEventHandler("chat:said", root, function(name, message)
	local truck = Truck.getOf(source)
	if truck and truck.record and isInInterview(source, truck) then
		table.insert(truck.record.lines, tostring(name):gsub("_", " ") .. ": " .. tostring(message))
	end
end)

---- Every moment

addEventHandler("onPlayerQuit", root, function()
	seenMarks[source], jammed[source], callsOf[source] = nil, nil, nil
end)

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(sendMaps, MAP_INTERVAL, 0)
	setTimer(askCalls, CALLS_INTERVAL, 0)
	setTimer(function()
		for _, truck in pairs(Truck.trucks) do
			stepTracker(truck)
		end
	end, TRACK_INTERVAL, 0)
	setTimer(function()
		for _, truck in pairs(Truck.trucks) do
			if truck.jammerEnd and getTickCount() >= truck.jammerEnd then
				Truck.stopJammer(truck, "The jammer is too hot and turned off. It has to cool down for " .. Truck.JAMMER_COOLING / 60 .. " minutes.")
			end
		end
		updateJammed()
		checkRedPhone()
	end, JAM_INTERVAL, 0)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(jammed) do
		if isElement(player) then
			removeElementData(player, "jammed")
		end
	end
end)
