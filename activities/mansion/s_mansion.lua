--[[
	The smart home of the mansion: what the tablet has changed, the doors and the gate, the bell, the alarm and the bookshelf.

	Element data of the resource for everybody: "mansion:state" (see Mansion.DEFAULTS), "mansion:open" { [door] = true, gate =, shelf = },
	"mansion:alarm" (what has happened, or false).
]]

local FILE = "mansion/state.json"
local STEP = 200
local ACCESS_TIME = 1500 -- how long the answer about somebody's keys is good
local DOOR_REACH, DOOR_SIDE = 2.6, 1.3
local OPEN_TIME, GATE_OPEN_TIME = 6000, 12000 -- how long /gate opens a door and the gate, at least
local OPENING, GATE_OPENING = 1, 5 -- who is closer than that stands in the way
local CLOSE_TIME = 2500 -- they close that long after the last one has gone through
local COMMAND_INTERVAL = 500
local HINT_INTERVAL = 10 * 60000
local GUEST_TIME = 20000 -- the gate or the front door after "Let them in"
local BELL_INTERVAL = 8000
local FORCE_TIME, FORCED_TIME = 20000, 3 * 60000
local ALARM_DELAY, ALARM_TIME = 6000, 3 * 60000
local POLICE_DELAY, POLICE_INTERVAL = 15000, 2 * 60000
local POLICE_FACTION = 1
local USED_INTERVAL = 60 * 60000 -- the property counts as used when its people come home

local state = {}
local open = {} -- [door] = until which tick
local blocked = {} -- [door] = tick when somebody stood in the way
local lastCommand, hinted = {}, {} -- [player] = tick
local shown = {}
local shelfIsOpen = false
local access = {} -- [player] = { untilTick =, hasIt =, isAdmin = }
local lastRing = {} -- [player] = tick
local forcing -- { player =, door =, timer =, x =, y = }
local alarm -- { place =, tick =, isPolice = }
local intruderSince
local policeTick
local usedTick

function Mansion.tell(player, text, isError)
	outputChatBox("[Smart Home] #ffffff" .. text, player, isError and 255 or 95, isError and 110 or 215, isError and 100 or 255, true)
end

---- State

local function save()
	if fileExists(FILE) then
		fileDelete(FILE)
	end
	local file = fileCreate(FILE)
	if file then
		fileWrite(file, toJSON(state, true))
		fileClose(file)
	end
end

function Mansion.getState()
	return state
end

function Mansion.change(changes)
	for key, value in pairs(changes) do
		state[key] = value
	end
	setElementData(resourceRoot, "mansion:state", state)
	save()
end

addEventHandler("onResourceStart", resourceRoot, function()
	local file = fileExists(FILE) and fileOpen(FILE, true)
	local saved = file and fromJSON(fileRead(file, fileGetSize(file)))
	if file then
		fileClose(file)
	end
	for key, value in pairs(Mansion.DEFAULTS) do
		state[key] = value
		if type(saved) == "table" and type(saved[key]) == type(value) then
			state[key] = saved[key]
		end
	end
	state.party, state.film, state.gateOpen, state.doorsOpen = false, 0, false, false
	setElementData(resourceRoot, "mansion:state", state)
	setElementData(resourceRoot, "mansion:open", {})
	setElementData(resourceRoot, "mansion:alarm", false)
end)

---- Who may do what

local function getAccess(player)
	local known = access[player]
	local now = getTickCount()
	if not known or now > known.untilTick then
		local hasIt, isAdmin = Mansion.hasAccess(player)
		known = { untilTick = now + ACCESS_TIME, hasIt = hasIt, isAdmin = isAdmin }
		access[player] = known
	end
	return known.hasIt, known.isAdmin
end

-- Everybody who lives here and is online. Admins only when they are on the plot
function Mansion.getResidents(isOnPlotOnly)
	local list = {}
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 then
			local hasIt, isAdmin = getAccess(player)
			local isThere = Mansion.isThere(player)
			if hasIt and (isThere or not isOnPlotOnly and not isAdmin) then
				table.insert(list, player)
			end
		end
	end
	return list
end

local function isActive(player)
	return isElement(player) and getElementData(player, "loggedin") == 1 and not isPedDead(player) and getElementData(player, "restrain") ~= 1
end

function Mansion.isNear(player, x, y, z, distance)
	local playerX, playerY, playerZ = getElementPosition(player)
	return Mansion.isInWorld(player) and getDistanceBetweenPoints3D(playerX, playerY, playerZ, x, y, z) <= distance
end

function Mansion.canControl(player)
	return isActive(player) and Mansion.isThere(player) and getAccess(player)
end

local function getName(player)
	return exports.global:getPlayerName(player) or "Somebody"
end

-- A sound for everybody at the mansion
function Mansion.play(name, x, y, z, distance)
	for _, player in ipairs(getElementsByType("player")) do
		if Mansion.isThere(player) then
			triggerClientEvent(player, "mansion:sound", resourceRoot, name, x, y, z, distance)
		end
	end
end

---- Doors, gate and bookshelf

local function show()
	local new, isChanged = {}, false
	local now = getTickCount()
	for name, untilTick in pairs(open) do
		if now < untilTick then
			new[name] = true
		else
			open[name] = nil
		end
	end
	new.shelf = shelfIsOpen or nil
	for name in pairs(new) do
		isChanged = isChanged or not shown[name]
	end
	for name in pairs(shown) do
		isChanged = isChanged or not new[name]
	end
	if isChanged then
		shown = new
		setElementData(resourceRoot, "mansion:open", new)
	end
end

local function keepOpen(name, time)
	open[name] = math.max(open[name] or 0, getTickCount() + time)
end

local function markUsed()
	local now = getTickCount()
	local house = Mansion.getHouse()
	if house and (not usedTick or now - usedTick > USED_INTERVAL) then
		usedTick = now
		exports.interior_system:markPropertyUsed(getElementData(house, "dbid"))
	end
end

-- An open door doesn't close on somebody. Guests who stand at a closed one from the inside learn how to open it.
local function checkDoor(player, name, inside, beside, now)
	if open[name] then
		if beside == 0 and math.abs(inside) < (name == "gate" and GATE_OPENING or OPENING) then
			blocked[name] = now
			keepOpen(name, CLOSE_TIME)
		end
	elseif inside > 0 and not Mansion.isOwner(player) and (not hinted[player] or now - hinted[player] > HINT_INTERVAL) then
		hinted[player] = now
		Mansion.tell(player, "Type /gate at a door or at the gate to open it from the inside.")
	end
end

-- The tablet can keep the gate open, and the doors downstairs
local function isKeptOpen(name)
	if name == "gate" then
		return state.gateOpen
	end
	return state.doorsOpen and not Mansion.DOORS[name].isUpstairs
end

-- /gate: only the owner gets in, but everybody gets out
addEvent("mansion:gate", true)
addEventHandler("mansion:gate", resourceRoot, function()
	local now = getTickCount()
	if not isActive(client) or not Mansion.isInWorld(client) or lastCommand[client] and now - lastCommand[client] < COMMAND_INTERVAL then
		return
	end
	lastCommand[client] = now
	local x, y, z = getElementPosition(client)
	local name, inside = Mansion.getOpening(x, y, z, getPedOccupiedVehicle(client))
	if not name then
		return
	end
	if inside <= 0 and not Mansion.isOwner(client) then
		Mansion.tell(client, "Only the owner of the mansion can open this from the outside." .. ((name == "gate" or name == "front") and " You can ring the bell." or ""), true)
	elseif not open[name] then
		keepOpen(name, name == "gate" and GATE_OPEN_TIME or OPEN_TIME)
	elseif isKeptOpen(name) then
		Mansion.tell(client, "The tablet keeps this open. Change it there.")
	elseif blocked[name] and now - blocked[name] < 2 * STEP then
		Mansion.tell(client, "Somebody stands in the way.")
	else
		open[name] = nil
	end
	show()
end)

---- Alarm

local function notifyResidents(text, isError)
	for _, player in ipairs(Mansion.getResidents()) do
		Mansion.tell(player, text, isError)
	end
end

function Mansion.callPolice(text)
	local now = getTickCount()
	if policeTick and now - policeTick < POLICE_INTERVAL then
		return false
	end
	policeTick = now
	local place = "Mansion above the Vinewood Sign"
	dbQuery(function(query)
		local _, _, id = dbPoll(query, 0)
		if id then
			triggerEvent("mdc:called", root, id) -- the police computers show it
		end
	end, exports.mysql:getConn("mta"), "INSERT INTO `mdc_calls` (`caller`, `number`, `description`) VALUES (?, ?, ?)", "Smart Home", "Alarm", place .. " - " .. text)
	for _, officer in ipairs(exports.factions:getPlayersInFaction(POLICE_FACTION)) do
		if isElement(officer) and exports.global:hasItem(officer, 6) then
			triggerClientEvent(officer, "phones:radioDispatchBeep", officer)
			outputChatBox("[RADIO] This is dispatch, we have an alarm from a private smart home, over.", officer, 0, 183, 239)
			outputChatBox("[RADIO] Situation: '" .. text .. "', over.", officer, 0, 183, 239)
			outputChatBox("[RADIO] Location: '" .. place .. "', out.", officer, 0, 183, 239)
		end
	end
	return true
end

function Mansion.startAlarm(text)
	if alarm then
		return
	end
	alarm = { text = text, tick = getTickCount() }
	setElementData(resourceRoot, "mansion:alarm", text)
	notifyResidents("ALARM at your mansion: " .. text .. ".", true)
	exports.logs:dbLog("SYSTEM", 4, {}, "Alarm in the mansion: " .. text)
end

function Mansion.stopAlarm()
	alarm, intruderSince = nil, nil
	setElementData(resourceRoot, "mansion:alarm", false)
end

local function checkAlarm(intruder, now)
	if alarm then
		if state.callsPolice and not alarm.isPolice and now - alarm.tick > POLICE_DELAY then
			alarm.isPolice = true
			if Mansion.callPolice(alarm.text) then
				notifyResidents("The LSPD has been called.")
			end
		elseif now - alarm.tick > ALARM_TIME and not intruder then
			Mansion.stopAlarm()
		end
	elseif state.isArmed and intruder then
		if not intruderSince then
			intruderSince = now
			local x, y, z = getElementPosition(intruder)
			Mansion.play("beep", x, y, z, 40)
		elseif now - intruderSince > ALARM_DELAY then
			Mansion.startAlarm("Somebody without a key is in the house")
		end
	else
		intruderSince = nil
	end
end

setTimer(function()
	local now, intruder = getTickCount(), nil
	for _, player in ipairs(getElementsByType("player")) do
		local x, y, z = getElementPosition(player)
		if Mansion.isOnPlot(x, y, z) and Mansion.isInWorld(player) and getElementData(player, "loggedin") == 1 and not isPedDead(player) then
			local name, inside, beside = Mansion.getOpening(x, y, z, getPedOccupiedVehicle(player))
			if name then
				checkDoor(player, name, inside, beside, now)
			end
			if Mansion.isInHouse(x, y, z) then
				if getAccess(player) then
					markUsed()
				elseif state.isArmed then
					intruder = player
				end
			end
		end
	end
	if state.gateOpen then
		keepOpen("gate", CLOSE_TIME)
	end
	if state.doorsOpen then
		for _, door in ipairs(Mansion.DOORS) do
			if isKeptOpen(door.name) then
				keepOpen(door.name, CLOSE_TIME)
			end
		end
	end
	checkAlarm(intruder, now)
	show()
end, STEP, 0)

---- Forcing a door: loud, slow, and the alarm notices it

local function stopForcing(isDone)
	local try = forcing
	if not try then
		return
	end
	forcing = nil
	killTimer(try.timer)
	if isElement(try.player) then
		setPedAnimation(try.player)
		triggerClientEvent(try.player, "mansion:forcing", resourceRoot, false)
	end
	if isDone then
		keepOpen(try.door.name, FORCED_TIME)
		if isElement(try.player) then
			exports.global:sendLocalMeAction(try.player, "breaks the lock of the door.")
		end
	end
end

addEvent("mansion:force", true)
addEventHandler("mansion:force", resourceRoot, function(name)
	local door = type(name) == "string" and Mansion.DOORS[name]
	if not door or door.isUpstairs or door.name == "front" or forcing or not isActive(client) or getPedOccupiedVehicle(client) or not Mansion.isThere(client) then
		return
	end
	local x, y = getElementPosition(client)
	local behind, beside = Mansion.getAtDoor(door, x, y)
	if behind > 0 or behind < -DOOR_REACH or beside > DOOR_SIDE then
		return
	end
	local try = { player = client, door = door, x = x, y = y, startTick = getTickCount() }
	forcing = try
	setPedAnimation(client, "BOMBER", "BOM_Plant_Loop", -1, true, false, false, false)
	exports.global:sendLocalMeAction(client, "starts to force the lock of the door.")
	triggerClientEvent(client, "mansion:forcing", resourceRoot, FORCE_TIME)
	Mansion.play("force", x, y, 93, 45)
	if state.isArmed then
		Mansion.startAlarm("Somebody is breaking a door open")
	end
	try.timer = setTimer(function()
		local playerX, playerY = getElementPosition(try.player)
		if not isActive(try.player) or getDistanceBetweenPoints2D(playerX, playerY, try.x, try.y) > 0.8 then
			stopForcing(false)
		elseif getTickCount() - try.startTick >= FORCE_TIME then
			stopForcing(true)
		else
			Mansion.play("force", try.x, try.y, 93, 45)
		end
	end, 2000, 0)
end)

---- The bell, and letting guests in

addEvent("mansion:ring", true)
addEventHandler("mansion:ring", resourceRoot, function(place)
	local bell = place == "gate" and Mansion.GATE_BELL or place == "front" and Mansion.FRONT_BELL
	local now = getTickCount()
	if not bell or not isActive(client) or not Mansion.isNear(client, bell[1], bell[2], bell[3], 4) or lastRing[client] and now - lastRing[client] < BELL_INTERVAL then
		return
	end
	lastRing[client] = now
	local name = getName(client)
	local where = place == "gate" and "at the gate" or "at the front door"
	exports.global:sendLocalMeAction(client, "rings the bell.")
	Mansion.play("bell", bell[1], bell[2], bell[3], 25)
	Mansion.play("bell", 1370, -741, 95, 60)
	local isSomebodyThere = false
	for _, resident in ipairs(Mansion.getResidents()) do
		if resident ~= client then
			local isThere = Mansion.isThere(resident)
			isSomebodyThere = isSomebodyThere or isThere
			if isThere then
				triggerClientEvent(resident, "mansion:rings", resourceRoot, place, name)
			else
				Mansion.tell(resident, name .. " rings " .. where .. " of your mansion." .. (Mansion.isOwner(resident) and " You can open with /mansion open." or ""))
			end
		end
	end
	Mansion.tell(client, isSomebodyThere and "The bell rings in the house. Please wait." or "The bell rings, but nobody seems to be at home.")
	Mansion.announce(name, where, isSomebodyThere)
end)

local function letIn(player, place)
	keepOpen(place == "front" and "front" or "gate", GUEST_TIME)
	if place == "front" then
		local bell = Mansion.FRONT_BELL
		Mansion.play("button", bell[1], bell[2], bell[3], 15)
	else
		Mansion.play("button", Mansion.GATE_BELL[1], Mansion.GATE_BELL[2], Mansion.GATE_BELL[3], 15)
	end
	exports.logs:dbLog(player, 4, player, "Opened the " .. (place == "front" and "front door" or "gate") .. " of the mansion")
end

-- Only the owner and admins may open from everywhere
local function mayOpen(player)
	local hasIt, isAdmin = getAccess(player)
	return hasIt and (isAdmin or Mansion.isOwner(player))
end

addEvent("mansion:letIn", true)
addEventHandler("mansion:letIn", resourceRoot, function(place)
	if not Mansion.canControl(client) then
		return
	end
	if mayOpen(client) or Mansion.isInHouse(getElementPosition(client)) then
		letIn(client, place)
	else
		Mansion.tell(client, "Go into the house to let somebody in.", true)
	end
end)

addCommandHandler("mansion", function(player, commandName, action)
	if getElementData(player, "loggedin") ~= 1 or not getAccess(player) then
		return
	end
	if action == "open" then
		if not mayOpen(player) then
			Mansion.tell(player, "Only the owner of the mansion can do that.", true)
			return
		end
		letIn(player, "gate")
		letIn(player, "front")
		Mansion.tell(player, "The gate and the front door are open for " .. GUEST_TIME / 1000 .. " seconds.")
	elseif action == "alarm" then
		if alarm then
			Mansion.stopAlarm()
			Mansion.tell(player, "The alarm is off.")
		else
			Mansion.change({ isArmed = not state.isArmed })
			Mansion.tell(player, state.isArmed and "The alarm watches your house now." or "The alarm doesn't watch your house any more.")
		end
	else
		local house = Mansion.getHouse()
		Mansion.tell(player, house and getElementData(house, "name") .. ": the owner opens the gate and the doors with /gate." or "No property belongs to the mansion yet: /addint 1 4 [price] [name]")
		Mansion.tell(player, "/mansion open lets guests in for a moment (owner), /mansion alarm changes the alarm. Everything else is on the tablets in the house.")
	end
end, false, false)

---- The bookshelf in the office and the panic room

addEvent("mansion:shelf", true)
addEventHandler("mansion:shelf", resourceRoot, function()
	local shelf = Mansion.SHELF
	if not isActive(client) or not Mansion.isNear(client, shelf.x, shelf.y, shelf.z + 1, 4) then
		return
	end
	local x, y, z = getElementPosition(client)
	if not Mansion.isInPanicRoom(x, y, z) and not getAccess(client) then
		return
	end
	shelfIsOpen = not shelfIsOpen
	Mansion.play("shelf", shelf.x, shelf.y, shelf.z + 1, 20)
	show()
end)

addEvent("mansion:panic", true)
addEventHandler("mansion:panic", resourceRoot, function()
	local x, y, z = getElementPosition(client)
	if not isActive(client) or not (Mansion.isInWorld(client) and Mansion.isInPanicRoom(x, y, z) or Mansion.canControl(client)) then
		return
	end
	if Mansion.callPolice("Panic button pressed, people are in danger") then
		Mansion.tell(client, "The LSPD has been called. Stay where you are.")
	else
		Mansion.tell(client, "The LSPD knows about it already.")
	end
end)

---- What the tablet changes

local function isTextLink(value)
	return type(value) == "string" and #value <= Mansion.MAX_LINK and (value == "" or value:find("^https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+$") ~= nil)
end

local function isWhole(maximum, minimum)
	return function(value)
		return type(value) == "number" and value % 1 == 0 and value >= (minimum or 1) and value <= maximum
	end
end

local function isSwitch(value)
	return type(value) == "boolean"
end

local CHECKS = {
	lights = isSwitch, music = isSwitch, party = isSwitch, curtains = isSwitch, fountain = isSwitch, gateOpen = isSwitch, doorsOpen = isSwitch, isArmed = isSwitch, callsPolice = isSwitch,
	color = isWhole(#Mansion.COLORS), pool = isWhole(#Mansion.COLORS), film = isWhole(Mansion.LINK, 0), link = isTextLink,
}

addEvent("mansion:set", true)
addEventHandler("mansion:set", resourceRoot, function(key, value)
	local check = type(key) == "string" and CHECKS[key]
	if not check or not check(value) or not Mansion.canControl(client) or state[key] == value then
		return
	end
	local changes = { [key] = value }
	if key == "party" and value then
		changes.lights = true
	end
	Mansion.change(changes)
end)

addEvent("mansion:alarmOff", true)
addEventHandler("mansion:alarmOff", resourceRoot, function()
	if alarm and Mansion.canControl(client) then
		Mansion.stopAlarm()
	end
end)

addEventHandler("onPlayerQuit", root, function()
	access[source], lastRing[source], lastCommand[source], hinted[source] = nil, nil, nil, nil
	if forcing and forcing.player == source then
		stopForcing(false)
	end
end)
