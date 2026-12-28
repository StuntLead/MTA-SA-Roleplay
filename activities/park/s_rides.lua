--[[
	Runs the rides of the park. The server decides who sits where and when a ride starts. Every client moves the ride itself from the
	time that has passed since then, see c_rides.lua. A ride takes the same time for everybody, so all see the same.

	Bumper cars and Ferris wheel have something of their own: Rides.setHandler(id, { onClose, onStart, onEnd, getExtra, getTime, canSit,
	canGetUp, onSit, onStandUp, onDesk }), every function gets the state of the ride first.
]]

Rides = { states = {} }

local CLOSED = "The park is closed at the moment."
local SEAT_TOLERANCE = 2 -- the server sees a player a bit later than the player's own game

local seatOf = {} -- [player] = { state, seat }

for id, ride in pairs(Park.RIDES) do
	Rides.states[id] = {
		id = id, ride = ride, handler = {},
		phase = "open", -- open (nobody waits), boarding, closing, riding, opening
		start = getTickCount(), ends = nil, -- of this phase
		riders = {}, -- [seat] = { player, characterID }
		paid = {}, -- of this ride: { characterID, "pass" or "ticket" }
		worker = nil, -- the player at the desk
	}
end

function Rides.setHandler(id, handler)
	Rides.states[id].handler = handler
end

local function call(state, name, ...)
	if state.handler[name] then
		return state.handler[name](state, ...)
	end
end

---- State

function Rides.update(id, player)
	local state = Rides.states[id]
	local riders = {}
	for seat, rider in pairs(state.riders) do
		riders[seat] = rider.player
	end
	triggerClientEvent(player or root, "park:ride", resourceRoot, id, {
		phase = state.phase, elapsed = getTickCount() - state.start, left = state.ends and state.ends - getTickCount(),
		riders = riders, worker = state.worker, isOpen = Park.isOpen, variation = state.variation, extra = call(state, "getExtra"),
	})
end

function Rides.updateAll(player)
	for id in pairs(Rides.states) do
		Rides.update(id, player)
	end
end

function Rides.say(state, text)
	if not state.worker then
		Park.say(state.id, text)
	end
end

local function countRiders(state)
	local count = 0
	for _ in pairs(state.riders) do
		count = count + 1
	end
	return count
end

local nextPhase

local function setPhase(state, name, length)
	state.phase, state.start, state.ends = name, getTickCount(), length and getTickCount() + length
	if isTimer(state.timer) then
		killTimer(state.timer)
	end
	state.timer = length and setTimer(nextPhase, length, 1, state.id) or nil
	Rides.update(state.id)
end

---- Sitting down and getting up

-- isLeaving: the player quits or changes the character, nothing has to be shown any more
function Rides.standUp(state, seat, isLeaving)
	local player = state.riders[seat].player
	state.riders[seat], seatOf[player] = nil, nil
	call(state, "onStandUp", seat)
	if not isElement(player) then
		return
	end
	local x, y, z, rotation = state.ride.getExit(seat)
	removeElementData(player, "park:seat")
	removeElementData(player, "park:hands")
	setPedAnimation(player)
	setElementPosition(player, x, y, z)
	setElementRotation(player, 0, 0, rotation, "default", true)
	setElementCollisionsEnabled(player, true)
	setElementFrozen(player, false)
	if not isLeaving then
		triggerClientEvent(player, "park:stand", resourceRoot, x, y, z, rotation)
	end
end

local function getSeatPosition(state, seat)
	local time = state.phase == "riding" and getTickCount() - state.start or 0
	return Park.toWorld(state.ride.getSeat(seat, call(state, "getTime") or time, state.variation))
end

local function sitDown(state, player, seat)
	state.riders[seat], seatOf[player] = { player = player, character = getElementData(player, "dbid") }, { state, seat }
	local animation = Park.getPose(state.ride, seat).animation
	setElementFrozen(player, true)
	setElementCollisionsEnabled(player, false)
	setElementPosition(player, getSeatPosition(state, seat))
	setPedWeaponSlot(player, 0)
	setPedAnimation(player, animation[1], animation[2], -1, true, false, false, false)
	setElementData(player, "park:seat", state.id)
end

local function canRide(player)
	return getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player) and not isElementFrozen(player)
		and getElementData(player, "restrain") ~= 1 and not isElementAttached(player)
end

local function canReach(state, player, seat)
	local x, y, z = getElementPosition(player)
	local seatX, seatY = getSeatPosition(state, seat)
	return getElementInterior(player) == 0 and getElementDimension(player) == 0 and state.ride.isAt(x, y, z)
		and getDistanceBetweenPoints2D(x, y, seatX, seatY) <= state.ride.reach + SEAT_TOLERANCE
end

local function isBoarding(state)
	return state.phase == "open" or state.phase == "boarding"
end

local function updateCountdown(state)
	local count, times = countRiders(state), state.ride.times
	if count == 0 then
		setPhase(state, "open")
	elseif state.phase == "open" then
		setPhase(state, "boarding", state.worker and times.worker or times.boarding)
		Rides.say(state, state.ride.welcome)
	elseif not state.worker and count == state.ride.seats and state.ends - getTickCount() > times.full then
		setPhase(state, "boarding", times.full)
	else
		Rides.update(state.id)
	end
end

function Rides.refuse(state, player)
	Park.tell(player, "You need a ticket for the " .. state.ride.name .. ". Penny sells them at the ticket stand near the entrance.", true)
end

addEvent("park:sit", true)
addEventHandler("park:sit", resourceRoot, function(id, seat)
	local player, state = client, Rides.states[id]
	seat = math.floor(tonumber(seat) or 0)
	if not player or not state or seat < 1 or seat > state.ride.seats or state.riders[seat] or seatOf[player] or Rides.getDesk(player) or not canRide(player) then
		return
	elseif not (state.handler.canSit and state.handler.canSit(state, seat) or not state.handler.canSit and isBoarding(state)) or not canReach(state, player, seat) then
		return
	elseif not Park.isOpen then
		return Park.tell(player, CLOSED, true)
	elseif not Park.getAdmission(player, id) then
		return Rides.refuse(state, player)
	end
	sitDown(state, player, seat)
	if state.handler.onSit then
		state.handler.onSit(state, seat)
		Rides.update(id)
	else
		updateCountdown(state)
	end
end)

addEvent("park:getup", true)
addEventHandler("park:getup", resourceRoot, function()
	local place = client and seatOf[client]
	if not place then
		return
	end
	local state, seat = place[1], place[2]
	if state.handler.canGetUp then
		if state.handler.canGetUp(state, seat) then
			Rides.standUp(state, seat)
			Rides.update(state.id)
		end
	elseif isBoarding(state) then
		Rides.standUp(state, seat)
		updateCountdown(state)
	end
end)

-- Hands up, or down again
addEvent("park:hands", true)
addEventHandler("park:hands", resourceRoot, function(areUp)
	if client and seatOf[client] then
		setElementData(client, "park:hands", areUp == true or nil)
	end
end)

---- The ride

local function close(state)
	call(state, "onClose")
	setPhase(state, "closing", state.ride.times.closing)
	if countRiders(state) > 0 then
		Rides.say(state, state.ride.start)
	end
end

local function start(state)
	state.paid = {}
	for seat, rider in pairs(state.riders) do
		local admission = isElement(rider.player) and Park.takeTicket(rider.player, state.id)
		if admission then
			table.insert(state.paid, { rider.character, admission })
		else -- gave the ticket away in the meantime
			Rides.standUp(state, seat)
			if isElement(rider.player) then
				Rides.refuse(state, rider.player)
			end
		end
	end
	if #state.paid == 0 and not state.worker then
		call(state, "onEnd")
		return setPhase(state, "open")
	end
	local length = state.ride.times.riding
	state.variation = state.ride.variations and math.random(state.ride.variations) or nil
	setPhase(state, "riding", type(length) == "function" and length(state.variation) or length)
	call(state, "onStart")
end

function Rides.pay(state, paid)
	if #paid > 0 then
		Park.countRide(#paid)
		if state.worker then
			Park.payWorker(state.worker, paid, state.ride.wage)
		end
	end
end

local function finish(state)
	call(state, "onEnd")
	for seat in pairs(state.riders) do
		Rides.standUp(state, seat)
	end
	if #state.paid > 0 then
		Rides.say(state, state.ride.goodbye)
	end
	Rides.pay(state, state.paid)
	state.paid = {}
	setPhase(state, "open")
end

function nextPhase(id)
	local state = Rides.states[id]
	if state.phase == "boarding" then
		close(state)
	elseif state.phase == "closing" then
		start(state)
	elseif state.phase == "riding" then
		setPhase(state, "opening", state.ride.times.opening)
	elseif state.phase == "opening" then
		finish(state)
	end
end

---- The desks: a worker in place of the NPC

-- The ride that this player runs
function Rides.getDesk(player)
	for _, state in pairs(Rides.states) do
		if state.worker == player then
			return state
		end
	end
end

local function isAtDesk(state, player)
	local desk = state.ride.desk
	return Park.isNear(player, desk[1], desk[2], desk[3], Park.DESK_DISTANCE)
end

local function takeDesk(state, player)
	state.worker = player
	setElementDimension(Park.people[state.id], 65000) -- the NPC has a break
	if state.phase == "boarding" then
		setPhase(state, "boarding", state.ride.times.worker)
	else
		Rides.update(state.id)
	end
	local name = state.ride.operator[4]
	Park.tell(player, "You run the " .. state.ride.name .. " now. You get $" .. state.ride.wage .. " for every rider. " .. (state.handler.help or "Press E at the desk to start it.")
		.. " Walk away from the desk to give it back to " .. name .. ".")
end

function Rides.releaseDesk(player)
	local state = Rides.getDesk(player)
	if not state then
		return
	end
	state.worker = nil
	setElementDimension(Park.people[state.id], 0)
	if state.phase == "boarding" then
		setPhase(state, "boarding", math.min(state.ride.times.boarding, math.max(1000, state.ends - getTickCount())))
	else
		Rides.update(state.id)
	end
	return state
end

addEvent("park:desk", true)
addEventHandler("park:desk", resourceRoot, function(id)
	local player, state = client, Rides.states[id]
	if not player or not state or not Park.isWorker(player) or isPedDead(player) or seatOf[player] or not isAtDesk(state, player) then
		return
	elseif not state.worker then
		if not Rides.getDesk(player) then
			takeDesk(state, player)
		end
	elseif state.worker == player then
		if state.handler.onDesk then
			state.handler.onDesk(state, player)
		elseif isBoarding(state) then
			close(state)
		end
	end
end)

setTimer(function()
	for _, state in pairs(Rides.states) do
		local player = state.worker
		if player and (isPedDead(player) or not isAtDesk(state, player)) then
			Rides.releaseDesk(player)
			Park.tell(player, "You left the desk, " .. state.ride.operator[4] .. " runs the ride again.", true)
		end
	end
end, 1000, 0)

---- Nobody may stand in the way of a ride that moves

local lastWarnings = {} -- [ride] = time

local function clearTheWay()
	local players
	for id, state in pairs(Rides.states) do
		if state.ride.isDangerous and (state.phase == "riding" or state.handler.isAlwaysMoving) then
			players = players or getElementsByType("player")
			for _, player in ipairs(players) do
				local x, y, z = getElementPosition(player)
				if state.ride.isDangerous(x, y, z) and not seatOf[player] and getElementDimension(player) == 0 and getElementInterior(player) == 0
					and not isPedDead(player) and not getPedOccupiedVehicle(player) and not isElementFrozen(player) and getElementAlpha(player) > 0 then
					local gate = state.ride.gate
					setElementPosition(player, gate[1], gate[2], gate[3])
					setElementRotation(player, 0, 0, gate[4], "default", true)
					Park.tell(player, "Please don't stand in the way of the ride, that is dangerous.", true)
					if getTickCount() - (lastWarnings[id] or -60000) > 20000 then
						lastWarnings[id] = getTickCount()
						Rides.say(state, "Hey! Stay out of there while it is moving!")
					end
				end
			end
		end
	end
end
setTimer(clearTheWay, 700, 0)

---- Riders who go away. They must stand on the ground before their position is saved.

local function onLeave(player)
	local place = seatOf[player]
	if not place then
		return
	end
	local state = place[1]
	Rides.standUp(state, place[2], true)
	if isBoarding(state) and not state.handler.canSit then
		updateCountdown(state)
	else
		Rides.update(state.id)
	end
end

addEventHandler("onPlayerQuit", root, function()
	onLeave(source)
end, true, "high+10")

addEventHandler("accounts:characters:change", root, function()
	if client and client == source then
		onLeave(client)
	end
end, true, "high+10")

addEventHandler("onPlayerWasted", root, function()
	onLeave(source)
end)

-- An admin teleported the rider, or something else took the rider away
addEvent("park:gone", true)
addEventHandler("park:gone", resourceRoot, function()
	if client and seatOf[client] and (getElementInterior(client) ~= 0 or getElementDimension(client) ~= 0) then
		local interior, dimension = getElementInterior(client), getElementDimension(client)
		local x, y, z = getElementPosition(client)
		onLeave(client)
		setElementInterior(client, interior)
		setElementDimension(client, dimension)
		setElementPosition(client, x, y, z)
	end
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, state in pairs(Rides.states) do
		for seat in pairs(state.riders) do
			Rides.standUp(state, seat, true)
		end
	end
end)

addEvent("park:hello", true)
addEventHandler("park:hello", resourceRoot, function()
	if client then
		Rides.updateAll(client)
	end
end)
