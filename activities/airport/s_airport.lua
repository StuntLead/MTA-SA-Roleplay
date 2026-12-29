--[[
	The VIP airport: its people, the memberships, who gets in, the doors, the hangars and the money.

	Saved in state.json: members = { [character ID] = { name, ends } }, hangars = { ["1"] = { owner, name, ends } }, isRunwayClosed.
	Element data for everybody: "airport:open" { [door, gate or hangar1 ...] = true }, "airport:hangars" { [number] = { owner, ends } }
	on the resource, and "airport:member" (until when, or false) on a player.
]]

local FILE = "airport/state.json"
local STEP = 200
local REFRESH = 5000
local FLUSH_INTERVAL = 10 * 60000 -- one line in the finances of the Government for everything in ten minutes
local INCOME, TRANSFER = 6, 2 -- kinds of bank transactions
local LEADER_RANK = 15 -- the same as for /settax and /setbudget
local TALK_DISTANCE = 6
local DOOR_REACH, DOOR_SIDE = 2.8, 1.3
local OPEN_TIME, GATE_TIME = 1800, 4000
local GATE_REACH, GATE_SIDE = 13, 6
local GUEST_DISTANCE = 10 -- how close a guest has to be to the member
local ACCESS_TIME = 1000
local WARN_INTERVAL, ALARM_INTERVAL = 15000, 1500
local VISIT_TIME = 3600 -- who has bought an aircraft can come in without a membership
local HANGAR_FRONT = 14 -- the door opens for the renter's vehicle that close in front of it
local HANGAR_LEAVE = 90
local EMERGENCY = { [2] = true, [3] = true, [4] = true } -- types of factions: police, Government, medics
local METHODS = { cash = true, bank = true }
local KEEP_TIME = 30 * 86400

local state = { members = {}, hangars = {}, isRunwayClosed = false }
local open, shown = {}, {} -- [door] = until which tick
local held = {} -- [hangar] = who has opened it by hand
local access = {} -- [player] = { untilTick, isAllowed, reason }
local warned = {} -- [player] = tick
local visitors = {} -- [character ID] = until
local pending, total = 0, 0
local lastAlarm = 0

VipAirport.people = {}

---- Small helpers

local function now()
	return getRealTime().timestamp
end
VipAirport.now = now

function VipAirport.tell(player, text, isError)
	outputChatBox("[VIP Airport] #ffffff" .. text, player, isError and 255 or 224, isError and 110 or 184, isError and 100 or 104, true)
end

function VipAirport.say(person, text)
	exports["chat-system"]:localIC(VipAirport.people[person], text, 1)
end

function VipAirport.log(player, text)
	exports.logs:dbLog(player, 25, player, "VIP AIRPORT " .. text)
end

function VipAirport.getCharacter(player)
	return getElementData(player, "loggedin") == 1 and tonumber(getElementData(player, "dbid")) or nil
end

function VipAirport.getName(player)
	return (exports.global:getPlayerName(player) or getPlayerName(player)):gsub("_", " ")
end

function VipAirport.isActive(player)
	return isElement(player) and VipAirport.getCharacter(player) and not isPedDead(player) and getElementData(player, "restrain") ~= 1 and VipAirport.isInWorld(player)
end

function VipAirport.isNear(player, place, distance)
	local u, v, z = VipAirport.getPlace(player)
	return VipAirport.isInWorld(player) and getDistanceBetweenPoints3D(u, v, z, place[1], place[2], place[3]) <= distance
end

function VipAirport.isNearPerson(player, person)
	return VipAirport.isNear(player, { VipAirport.getPerson(person) }, TALK_DISTANCE)
end

-- A client asks for something. It only counts for somebody who can act, and who isn't in a vehicle unless inVehicle is set
function VipAirport.on(name, handler, inVehicle)
	addEvent("airport:" .. name, true)
	addEventHandler("airport:" .. name, resourceRoot, function(...)
		if client and VipAirport.isActive(client) and (inVehicle or not getPedOccupiedVehicle(client)) then
			handler(client, ...)
		end
	end)
end

-- A sound for everybody at a place of the airport
function VipAirport.play(name, u, v, z, distance)
	local x, y = VipAirport.toWorld(u, v)
	for _, player in ipairs(getElementsWithinRange(x, y, z, distance, "player", 0, 0)) do
		triggerClientEvent(player, "airport:sound", resourceRoot, name, u, v, z, distance)
	end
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

local function publish()
	local hangars = {}
	for number in ipairs(VipAirport.HANGARS) do
		local rent = state.hangars[tostring(number)]
		hangars[number] = rent and { owner = rent.owner, ends = rent.ends } or false
	end
	setElementData(resourceRoot, "airport:hangars", hangars)
	setElementData(resourceRoot, "airport:closed", state.isRunwayClosed)
end

local function load()
	local file = fileExists(FILE) and fileOpen(FILE, true)
	local saved = file and fromJSON(fileRead(file, fileGetSize(file)))
	if file then
		fileClose(file)
	end
	if type(saved) == "table" then
		for _, list in ipairs({ "members", "hangars" }) do
			for key, entry in pairs(type(saved[list]) == "table" and saved[list] or {}) do
				state[list][tostring(key)] = entry
			end
		end
		state.isRunwayClosed = saved.isRunwayClosed == true
	end
end

function VipAirport.isRunwayClosed()
	return state.isRunwayClosed
end

function VipAirport.setRunwayClosed(isClosed)
	state.isRunwayClosed = isClosed
	save()
	publish()
end

---- Money. Everything goes to the Government

local function flush()
	local government = pending > 0 and exports.factions:getFactionFromID(Park.GOVERNMENT)
	if government then
		exports.bank:giveBankMoney(government, pending)
		exports.bank:addBankTransactionLog(nil, -Park.GOVERNMENT, pending, INCOME, VipAirport.NAME, "Income of the airport")
		pending = 0
	end
end
setTimer(flush, FLUSH_INTERVAL, 0)
addEventHandler("onResourceStop", resourceRoot, flush)

-- Returns true, or false and why not. Then nothing was taken.
function VipAirport.pay(player, price, method, title)
	if not METHODS[method] then
		return false, "Please choose cash or bank."
	elseif method == "bank" then
		if not exports.bank:hasBankMoney(player, price) or not exports.bank:takeBankMoney(player, price) then
			return false, "You don't have " .. VipAirport.formatMoney(price) .. " in the bank."
		end
		exports.bank:addBankTransactionLog(getElementData(player, "dbid"), nil, price, TRANSFER, VipAirport.NAME, title)
	elseif not exports.global:hasMoney(player, price) or not exports.global:takeMoney(player, price) then
		return false, "You don't have " .. VipAirport.formatMoney(price) .. " in cash."
	end
	pending, total = pending + price, total + price
	return true
end

function VipAirport.payBack(player, price, method)
	pending, total = pending - price, total - price
	if method == "bank" then
		exports.bank:giveBankMoney(player, price)
	else
		exports.global:giveMoney(player, price)
	end
end

-- Cash if there is enough of it, or else the bank
function VipAirport.payEither(player, price, title)
	return VipAirport.pay(player, price, exports.global:hasMoney(player, price) and "cash" or "bank", title)
end

---- Members

function VipAirport.isMember(player)
	local member = state.members[tostring(VipAirport.getCharacter(player))]
	return member ~= nil and member.ends > now()
end

local function updateMember(player)
	local ends = VipAirport.isMember(player) and state.members[tostring(VipAirport.getCharacter(player))].ends or false
	if (getElementData(player, "airport:member") or false) ~= ends then
		setElementData(player, "airport:member", ends)
		access[player] = nil
	end
end

-- Returns until when it is paid after one more week, or nothing if that is too far ahead
local function getNextEnd(ends)
	local from = math.max(now(), ends or 0)
	local new = from + VipAirport.WEEK
	return new <= now() + VipAirport.MAX_WEEKS * VipAirport.WEEK + 60 and new or nil
end

local function giveCard(player)
	local name = VipAirport.getName(player)
	if exports.global:hasItem(player, VipAirport.CARD_ITEM, name) then
		return "has"
	end
	return exports.global:hasSpaceForItem(player, VipAirport.CARD_ITEM, name) and exports.global:giveItem(player, VipAirport.CARD_ITEM, name) and "given" or "full"
end

local function addMember(player, ends)
	local character = VipAirport.getCharacter(player)
	state.members[tostring(character)] = { name = VipAirport.getName(player), ends = ends }
	save()
	updateMember(player)
end

VipAirport.on("join", function(player, method)
	if not VipAirport.isNearPerson(player, "clerk") then
		return
	end
	local wasMember = VipAirport.isMember(player)
	local old = state.members[tostring(VipAirport.getCharacter(player))]
	local ends = getNextEnd(old and old.ends)
	if not ends then
		return VipAirport.say("clerk", "Your membership is paid for " .. VipAirport.MAX_WEEKS .. " weeks already. Please come back later.")
	end
	local isPaid, reason = VipAirport.pay(player, VipAirport.MEMBER_PRICE, method, "Membership, 1 week")
	if not isPaid then
		return VipAirport.tell(player, reason, true)
	end
	addMember(player, ends)
	local card = giveCard(player)
	VipAirport.say("clerk", wasMember and "Thank you. Your membership is one week longer now." or "Welcome to the club! Security knows you now, please go through the door on the left.")
	VipAirport.tell(player, "You are a member for " .. VipAirport.formatRest(ends, now()) .. (card == "full" and ". Your pockets are full, ask Olivia for your card later." or "."))
	VipAirport.log(player, "MEMBERSHIP FOR $" .. VipAirport.MEMBER_PRICE .. " BY " .. method)
	triggerClientEvent(player, "airport:done", resourceRoot)
end)

VipAirport.on("card", function(player)
	if not VipAirport.isNearPerson(player, "clerk") or not VipAirport.isMember(player) then
		return
	end
	local card = giveCard(player)
	VipAirport.say("clerk", card == "given" and "Here is your new card." or card == "has" and "You have your card with you." or "Your pockets are full, I can't give you the card.")
end)

---- Who gets in

local function getDutyType(player)
	local faction = exports.factions:getCurrentFactionDuty(player)
	return faction and exports.factions:getFactionType(faction) or nil
end

function VipAirport.isEmergency(player)
	return EMERGENCY[getDutyType(player)] == true
end

local function hasWeapon(player)
	for slot = 1, 9 do
		local weapon = getPedWeapon(player, slot)
		if weapon and weapon > 0 and (slot ~= 9 or weapon < 41) and getPedTotalAmmo(player, slot) > 0 then
			return true
		end
	end
	return false
end

local function hasHost(player)
	local x, y, z = getElementPosition(player)
	for _, other in ipairs(getElementsWithinRange(x, y, z, GUEST_DISTANCE, "player", 0, 0)) do
		if other ~= player and VipAirport.isMember(other) and not isPedDead(other) then
			return true
		end
	end
	return false
end

function VipAirport.addVisitor(player)
	visitors[VipAirport.getCharacter(player)] = now() + VISIT_TIME
	access[player] = nil
end

-- Returns true, or false and "member" or "weapon", what is missing
local function checkAccess(player)
	if VipAirport.isMember(player) or VipAirport.isEmergency(player) or exports.global:isAdminOnDuty(player) then
		return true
	elseif (visitors[VipAirport.getCharacter(player)] or 0) < now() and not hasHost(player) then
		return false, "member"
	elseif hasWeapon(player) then
		return false, "weapon"
	end
	return true
end

function VipAirport.getAccess(player)
	local known, tick = access[player], getTickCount()
	if not known or tick > known.untilTick then
		local isAllowed, reason = checkAccess(player)
		known = { untilTick = tick + ACCESS_TIME, isAllowed = isAllowed, reason = reason }
		access[player] = known
	end
	return known.isAllowed, known.reason
end

local REFUSALS = {
	member = {
		"Good day. Only members and their guests from here on. Olivia at the reception sells the membership.",
		"I'm sorry, this door is for members. You can also come in together with a member.",
	},
	weapon = { "Stop, please. The detector sees a weapon. Guests can't bring weapons, only members can.", "No weapons for guests. Please leave it in your car and come back." },
}

local function refuse(player, reason)
	local tick = getTickCount()
	if reason == "weapon" and tick - lastAlarm > ALARM_INTERVAL then
		lastAlarm = tick
		VipAirport.play("alarm", -38.9, -96, VipAirport.FLOOR + 1.5, 30)
	end
	if not warned[player] or tick - warned[player] > WARN_INTERVAL then
		warned[player] = tick
		local texts = REFUSALS[reason]
		VipAirport.say("guard", texts[math.random(#texts)])
	end
end

---- Doors

local function keepOpen(name, time)
	open[name] = getTickCount() + time
end

local function checkDoors(player, u, v, z)
	for _, door in ipairs(VipAirport.DOORS) do
		local across, side = VipAirport.getAtDoor(door, u, v)
		if math.abs(across) < DOOR_REACH and side < DOOR_SIDE and math.abs(z - door.z - 1) < 1.6 then
			if door.name == "pass" and across < 0 then
				local isAllowed, reason = VipAirport.getAccess(player)
				if isAllowed then
					keepOpen("pass", OPEN_TIME)
				else
					refuse(player, reason)
				end
			elseif door.name ~= "exit" or across > 0 or open.exit and across > -0.8 then
				keepOpen(door.name, OPEN_TIME)
			end
		end
	end
end

local function checkGate(player, u, v)
	local gate = VipAirport.GATE
	local across = v - gate.v
	if math.abs(across) > GATE_REACH or math.abs(u - gate.u) > GATE_SIDE then
		return
	elseif across > 0 or VipAirport.getAccess(player) then
		keepOpen("gate", GATE_TIME)
	else
		local tick = getTickCount()
		if not warned[player] or tick - warned[player] > WARN_INTERVAL then
			warned[player] = tick
			VipAirport.tell(player, "This gate only opens for members, the police and the medics.", true)
		end
	end
end

---- Hangars

local function getVehiclesAt(u, v, distance)
	local x, y = VipAirport.toWorld(u, v)
	return getElementsWithinRange(x, y, VipAirport.GROUND + 2, distance, "vehicle", 0, 0)
end
VipAirport.getVehiclesAt = getVehiclesAt

function VipAirport.isHangarEmpty(number)
	local hangar = VipAirport.HANGARS[number]
	for _, vehicle in ipairs(getVehiclesAt(hangar.u, hangar.v, 20)) do
		local u, v = VipAirport.getPlace(vehicle)
		if VipAirport.getHangarAt(u, v) == number then
			return false
		end
	end
	return true
end

-- The hangar that a player has rented, or nothing
function VipAirport.getRentedHangar(player)
	local character = VipAirport.getCharacter(player)
	for number in ipairs(VipAirport.HANGARS) do
		local rent = state.hangars[tostring(number)]
		if rent and rent.owner == character and rent.ends > now() then
			return number
		end
	end
end

-- When the rent has ended, the door still opens until the last vehicle is out
local function isRenter(player, number)
	local rent = state.hangars[tostring(number)]
	return rent ~= nil and rent.owner == VipAirport.getCharacter(player)
end

local function isDoorwayFree(number)
	local hangar = VipAirport.HANGARS[number]
	local x, y = VipAirport.toWorld(hangar.u, -46)
	for _, vehicle in ipairs(getElementsWithinRange(x, y, VipAirport.GROUND + 2, 22, "vehicle", 0, 0)) do
		local u, v = VipAirport.getPlace(vehicle)
		if math.abs(u - hangar.u) < 13 and v > -57 and v < -33 then
			return false
		end
	end
	for _, player in ipairs(getElementsWithinRange(x, y, VipAirport.GROUND + 1, 13, "player", 0, 0)) do
		local u, v = VipAirport.getPlace(player)
		if math.abs(u - hangar.u) < 11.5 and v > -49.5 and v < -40.5 then
			return false
		end
	end
	return true
end

local function checkHangar(player, u, v)
	local number = VipAirport.getHangarAt(u, v, HANGAR_FRONT)
	if number and math.abs(u - VipAirport.HANGARS[number].u) < 9 and isRenter(player, number) then
		keepOpen("hangar" .. number, OPEN_TIME * 2)
	end
end

local function updateHangars()
	local tick = getTickCount()
	for number, hangar in ipairs(VipAirport.HANGARS) do
		local name = "hangar" .. number
		local holder = held[number]
		if holder then
			if isElement(holder) and VipAirport.isNear(holder, { hangar.u, hangar.v, VipAirport.GROUND }, HANGAR_LEAVE) then
				keepOpen(name, STEP * 3)
			else
				held[number] = nil
			end
		end
		if open[name] and open[name] <= tick and not isDoorwayFree(number) then
			keepOpen(name, STEP * 5)
		end
	end
end

VipAirport.on("hangar", function(player, number)
	local hangar = type(number) == "number" and VipAirport.HANGARS[number]
	if not hangar then
		return
	end
	local u, v = VipAirport.getPlace(player)
	local isInside = VipAirport.getHangarAt(u, v) == number
	if not isInside and not VipAirport.isNear(player, hangar.panel, 4) then
		return
	elseif not isInside and not isRenter(player, number) and not VipAirport.isEmergency(player) then
		return VipAirport.tell(player, "This door only opens for who has rented the hangar.", true)
	end
	held[number] = not held[number] and not open["hangar" .. number] and player or nil
	if held[number] then
		keepOpen("hangar" .. number, STEP * 3)
	else
		open["hangar" .. number] = getTickCount()
	end
end)

VipAirport.on("rent", function(player, number, method)
	local hangar = type(number) == "number" and VipAirport.HANGARS[number]
	if not hangar or not VipAirport.isNearPerson(player, "clerk") then
		return
	elseif not VipAirport.isMember(player) then
		return VipAirport.say("clerk", "The hangars are only for members, I'm sorry.")
	end
	local key, own = tostring(number), VipAirport.getRentedHangar(player)
	local rent = state.hangars[key]
	if own and own ~= number then
		return VipAirport.say("clerk", "You already have hangar " .. own .. ". It's one for each member.")
	elseif rent and rent.owner ~= VipAirport.getCharacter(player) then
		return VipAirport.say("clerk", "I'm sorry, hangar " .. number .. " is taken.")
	elseif not rent and not VipAirport.isHangarEmpty(number) then
		return VipAirport.say("clerk", "Something still stands in hangar " .. number .. ". Please take another one.")
	end
	local ends = getNextEnd(rent and rent.ends)
	if not ends then
		return VipAirport.say("clerk", "Your hangar is paid for " .. VipAirport.MAX_WEEKS .. " weeks already.")
	end
	local isPaid, reason = VipAirport.pay(player, VipAirport.HANGAR_PRICE, method, "Hangar " .. number .. ", 1 week")
	if not isPaid then
		return VipAirport.tell(player, reason, true)
	end
	state.hangars[key] = { owner = VipAirport.getCharacter(player), name = VipAirport.getName(player), ends = ends }
	save()
	publish()
	VipAirport.say("clerk", rent and "Thank you. Hangar " .. number .. " is yours for one more week." or "Hangar " .. number .. " is yours. The door opens by itself when you come with your aircraft.")
	VipAirport.tell(player, "Hangar " .. number .. " is paid for " .. VipAirport.formatRest(ends, now()) .. ". Use /park in it, so your aircraft stays there.")
	VipAirport.log(player, "HANGAR " .. number .. " FOR $" .. VipAirport.HANGAR_PRICE .. " BY " .. method)
	triggerClientEvent(player, "airport:done", resourceRoot)
end)

---- What has to be looked at again and again

local function show()
	local tick, isChanged, list = getTickCount(), false, {}
	for name, ends in pairs(open) do
		if ends > tick then
			list[name] = true
			isChanged = isChanged or not shown[name]
		else
			open[name] = nil
		end
	end
	for name in pairs(shown) do
		isChanged = isChanged or not list[name]
	end
	if isChanged then
		shown = list
		setElementData(resourceRoot, "airport:open", list)
	end
end

setTimer(function()
	for _, player in ipairs(getElementsByType("player")) do
		if VipAirport.isInWorld(player) and VipAirport.getCharacter(player) and not isPedDead(player) then
			local u, v, z = VipAirport.getPlace(player)
			if VipAirport.isOnPlot(u, v, z) then
				local vehicle = getPedOccupiedVehicle(player)
				if not vehicle then
					checkDoors(player, u, v, z)
				elseif getPedOccupiedVehicleSeat(player) == 0 then
					checkGate(player, u, v)
					checkHangar(player, u, v)
				end
			end
		end
	end
	updateHangars()
	show()
end, STEP, 0)

local function getPlayerOf(character)
	for _, player in ipairs(getElementsByType("player")) do
		if VipAirport.getCharacter(player) == character then
			return player
		end
	end
end

-- Tells people a day before something ends, and takes away what has ended
local function checkEnds()
	local time, isChanged = now(), false
	for key, member in pairs(state.members) do
		if member.ends - time < 86400 then
			local player = getPlayerOf(tonumber(key))
			if player and member.ends <= time then
				state.members[key], isChanged = nil, true
				VipAirport.tell(player, "Your membership has ended. The reception is happy to see you again.", true)
			elseif player and not member.isWarned then
				member.isWarned, isChanged = true, true
				VipAirport.tell(player, "Your membership ends in " .. VipAirport.formatRest(member.ends, time) .. ". You can pay for another week at the reception.")
			elseif time - member.ends > KEEP_TIME then
				state.members[key], isChanged = nil, true
			end
		end
	end
	for number in ipairs(VipAirport.HANGARS) do
		local rent = state.hangars[tostring(number)]
		if rent and rent.ends - time < 86400 then
			local player = getPlayerOf(rent.owner)
			if rent.ends <= time and VipAirport.isHangarEmpty(number) then
				state.hangars[tostring(number)], isChanged = nil, true
				held[number] = nil
				if player then
					VipAirport.tell(player, "The rent of hangar " .. number .. " has ended.", true)
				end
			elseif player and rent.ends <= time and not rent.isEndTold then
				rent.isEndTold, isChanged = true, true
				VipAirport.tell(player, "The rent of hangar " .. number .. " has ended. Please pay for another week or take your aircraft out.", true)
			elseif player and rent.ends > time and not rent.isWarned then
				rent.isWarned, isChanged = true, true
				VipAirport.tell(player, "The rent of hangar " .. number .. " ends in " .. VipAirport.formatRest(rent.ends, time) .. ". You can pay for another week at the reception.")
			end
		end
	end
	if isChanged then
		save()
		publish()
	end
end

setTimer(function()
	checkEnds()
	for _, player in ipairs(getElementsByType("player")) do
		updateMember(player)
	end
end, REFRESH, 0)

---- Start and end

addEventHandler("onResourceStart", resourceRoot, function()
	load()
	for id, person in pairs(VipAirport.PEOPLE) do
		local name, skin, u, v, z, rotation = unpack(person)
		local x, y = VipAirport.toWorld(u, v)
		local ped = createPed(skin, x, y, z, (rotation + VipAirport.ANGLE) % 360)
		setElementFrozen(ped, true)
		setElementData(ped, "name", name)
		setElementData(ped, "talk", 0)
		setElementData(ped, "park:person", true) -- can't be hurt
		VipAirport.people[id] = ped
	end
	setElementData(resourceRoot, "airport:open", {})
	publish()
end)

addEventHandler("onPlayerQuit", root, function()
	access[source], warned[source] = nil, nil
end)

---- /vipairport, for the leaders of the Government and higher staff

local function isStaff(player)
	return exports.integration:isPlayerLeadAdmin(player) or exports.integration:isPlayerLeadScripter(player)
end

local function canManage(player)
	local isMember, rank = exports.factions:isPlayerInFaction(player, Park.GOVERNMENT)
	return isMember and (tonumber(rank) or 0) >= LEADER_RANK or isStaff(player)
end

local function changeMember(player, action, name, weeks)
	local target, targetName = exports.global:findPlayerByPartialNick(player, name)
	if not target then
		return
	elseif not VipAirport.getCharacter(target) then
		return outputChatBox("This player isn't logged in.", player, 255, 90, 90)
	end
	if action == "give" then
		weeks = math.max(1, math.min(math.floor(tonumber(weeks) or 1), 52))
		addMember(target, now() + weeks * VipAirport.WEEK)
		giveCard(target)
		VipAirport.tell(target, "You are a member of the " .. VipAirport.NAME .. " for " .. VipAirport.formatRest(now() + weeks * VipAirport.WEEK, now() - 60) .. ".")
	else
		state.members[tostring(VipAirport.getCharacter(target))] = nil
		save()
		updateMember(target)
		VipAirport.tell(target, "Your membership was taken away.", true)
	end
	outputChatBox(targetName .. (action == "give" and " is a member now." or " isn't a member any more."), player, 120, 230, 130)
	exports.logs:dbLog(player, 4, target, "VIP AIRPORT MEMBERSHIP " .. action:upper() .. (action == "give" and " " .. weeks .. " WEEKS" or ""))
end

addCommandHandler("vipairport", function(player, _, action, name, weeks)
	if getElementData(player, "loggedin") ~= 1 or not canManage(player) then
		return
	elseif action and isStaff(player) and (action == "give" or action == "remove") and name then
		return changeMember(player, action, name, weeks)
	elseif action then
		return outputChatBox(isStaff(player) and "SYNTAX: /vipairport [give or remove] [player] [weeks]" or "SYNTAX: /vipairport", player, 255, 194, 14)
	end
	local time, names, hangars = now(), {}, {}
	for _, member in pairs(state.members) do
		if member.ends > time then
			table.insert(names, member.name .. " (" .. VipAirport.formatRest(member.ends, time) .. ")")
		end
	end
	for number in ipairs(VipAirport.HANGARS) do
		local rent = state.hangars[tostring(number)]
		table.insert(hangars, number .. ": " .. (rent and rent.name or "free"))
	end
	table.sort(names)
	outputChatBox(VipAirport.NAME .. ": " .. VipAirport.formatMoney(total) .. " earned since the last restart, the runway is " .. (state.isRunwayClosed and "closed." or "open."), player, 255, 194, 14)
	outputChatBox("Members: " .. (#names > 0 and table.concat(names, ", ") or "nobody yet"), player, 255, 255, 255)
	outputChatBox("Hangars: " .. table.concat(hangars, ", "), player, 255, 255, 255)
end)
