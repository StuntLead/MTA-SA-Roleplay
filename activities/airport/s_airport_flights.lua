--[[
	Everything that flies: who takes off and lands, the flight board, the tower, missing licenses, fuel, repairs and the welcome
	for members.

	Element data of the resource: "airport:flights", a list of { time, sign, name, kind } for the board, newest first, and
	"airport:arrivals" { [stand] = { vehicle, name, start } } while a member is welcomed.
]]

local STEP = 500
local FIELD_HEIGHT, AIR_HEIGHT = 5, 12 -- above the ground: below it has landed, above it flies
local LANDING_STEPS = 3
local APPROACH_DISTANCE, FAR_DISTANCE = 950, 1200
local BOARD_SIZE = 7
local REPORT_INTERVAL, WARN_INTERVAL = 10 * 60000, 5 * 60000
local ARRIVAL_TIME, ARRIVAL_WAIT = 4 * 60000, 4 * 60000
local SERVICE_TIME = 8000
local TOWER_INTERVAL, TOWER_COOLDOWN = 1000, 2500
local STILL = 0.01

local flights = {} -- [vehicle] = { state = "ground" or "air", steps, pilot, isFar, arrival }
local board = {}
local reported, licenseTold = {}, {}
local arrivals = {}
local serviced = {} -- [vehicle] = true
local watchers = {} -- [player] = true, who looks at a radar screen
local lastOrder = {}

---- The board

local function getClock()
	local hour, minute = getTime()
	return ("%02d:%02d"):format(hour, minute)
end

local function setBoard(vehicle, kind)
	local sign, name = VipAirport.getCallsign(vehicle), VipAirport.getAircraftName(vehicle)
	for index = #board, 1, -1 do
		if board[index].sign == sign and board[index].kind == "APPROACH" then
			table.remove(board, index)
		end
	end
	table.insert(board, 1, { time = getClock(), sign = sign, name = name, kind = kind })
	board[BOARD_SIZE + 1] = nil
	setElementData(resourceRoot, "airport:flights", board)
end

---- The tower

local function radio(player, text)
	outputChatBox("[Tower] #ffffff" .. text, player, 110, 200, 255, true)
end

local function radioAll(vehicle, text)
	for _, occupant in pairs(getVehicleOccupants(vehicle) or {}) do
		if getElementType(occupant) == "player" then
			radio(occupant, text)
		end
	end
end

local function hasLicense(player)
	return #(exports.mdc:getPlayerPilotLicenses(player) or {}) > 0
end

local function isEmergencyFlight(player)
	return VipAirport.isEmergency(player) or exports.global:isAdminOnDuty(player)
end

local function getRunwayBlocker(except)
	local box = VipAirport.RUNWAY
	for _, player in ipairs(getElementsByType("player")) do
		local vehicle = getPedOccupiedVehicle(player)
		if vehicle and vehicle ~= except and VipAirport.isInWorld(vehicle) then
			local u, v, z = VipAirport.getPlace(vehicle)
			if VipAirport.isInBox(box, u, v) and z < VipAirport.GROUND + FIELD_HEIGHT then
				return vehicle
			end
		end
	end
end

local function getWeather()
	local direction, speed = VipAirport.getWind(VipAirport.now())
	return ("Wind %03d at %d knots."):format(direction == 0 and 360 or direction, speed)
end

local function greet(player, vehicle)
	local sign = VipAirport.getCallsign(vehicle)
	if VipAirport.isRunwayClosed() then
		return radio(player, sign .. ", our runway is closed at the moment. Please fly somewhere else. " .. getWeather())
	elseif getVehicleType(vehicle) == "Helicopter" then
		return radio(player, sign .. ", welcome. The three helipads are in the south-east, behind the fuel stand. " .. getWeather())
	end
	local isBlocked = getRunwayBlocker(vehicle)
	radio(player, sign .. ", welcome. Runway " .. VipAirport.getLandingEnd(VipAirport.now()) .. (isBlocked and " is occupied, please wait in the air. " or " is free, you can land. ") .. getWeather())
end

local function reportFlight(player, vehicle)
	local tick = getTickCount()
	if reported[player] and tick - reported[player] < REPORT_INTERVAL then
		return
	end
	reported[player] = tick
	local text = ("A %s with the registration %s took off without a pilot license on file"):format(VipAirport.getAircraftName(vehicle), VipAirport.getCallsign(vehicle))
	dbQuery(function(result)
		local _, _, id = dbPoll(result, 0)
		if id then
			triggerEvent("mdc:called", root, id) -- the police computers show it
		end
	end, exports.mysql:getConn("mta"), "INSERT INTO `mdc_calls` (`caller`, `number`, `description`) VALUES (?, ?, ?)", "Howard Pike", "Tower", VipAirport.NAME .. " - " .. text)
	for _, officer in ipairs(exports.factions:getPlayersInFaction(VipAirport.POLICE) or {}) do
		if isElement(officer) and exports.global:hasItem(officer, 6) then
			triggerClientEvent(officer, "phones:radioDispatchBeep", officer)
			outputChatBox("[RADIO] This is dispatch, the tower of the VIP airport reports a flight, over.", officer, 0, 183, 239)
			outputChatBox("[RADIO] Situation: '" .. text .. "', over.", officer, 0, 183, 239)
			outputChatBox("[RADIO] Location: '" .. VipAirport.NAME .. ", north of Richman', out.", officer, 0, 183, 239)
		end
	end
	VipAirport.log(player, "NO LICENSE: " .. text)
end

---- Following the aircraft

local function getMemberIn(vehicle)
	for _, occupant in pairs(getVehicleOccupants(vehicle) or {}) do
		if getElementType(occupant) == "player" and VipAirport.isMember(occupant) then
			return occupant
		end
	end
end

local function takeOff(player, vehicle)
	setBoard(vehicle, "DEPARTED")
	if not hasLicense(player) and not isEmergencyFlight(player) then
		radio(player, VipAirport.getCallsign(vehicle) .. ", we have no license of you on file. This flight is reported to the LSPD.")
		reportFlight(player, vehicle)
	else
		radio(player, VipAirport.getCallsign(vehicle) .. ", have a good flight.")
	end
end

local function land(player, vehicle, flight)
	setBoard(vehicle, "LANDED")
	local member = getMemberIn(vehicle)
	if member then
		flight.arrival = getTickCount() + ARRIVAL_WAIT
		radio(player, "Welcome back. The two VIP stands are right behind the terminal, we roll out the red carpet for you.")
	else
		radio(player, "Welcome to the " .. VipAirport.NAME .. ". The stands are behind the terminal.")
	end
end

local function follow(player, vehicle)
	local u, v, z = VipAirport.getPlace(vehicle)
	local height, distance = z - VipAirport.GROUND, math.sqrt(u * u + v * v)
	local flight = flights[vehicle]
	if not flight then
		flight = { steps = 0, isFar = distance > APPROACH_DISTANCE }
		flights[vehicle] = flight
	end
	local isDown = VipAirport.isOnField(u, v) and height < FIELD_HEIGHT and height > -2
	if isDown then
		flight.steps = flight.steps + 1
		if flight.steps >= LANDING_STEPS and flight.state ~= "ground" then
			if flight.state == "air" then
				land(player, vehicle, flight)
			end
			flight.state = "ground"
		end
		if flight.state == "ground" and getVehicleEngineState(vehicle) and not licenseTold[player] and not hasLicense(player) and not isEmergencyFlight(player) then
			licenseTold[player] = getTickCount()
			radio(player, "Good day. We have no pilot license of you on file. If you take off without one, we have to call the LSPD.")
		end
	else
		flight.steps = 0
		if height > AIR_HEIGHT then
			if flight.state == "ground" and distance < APPROACH_DISTANCE then
				takeOff(player, vehicle)
			end
			flight.state = "air"
		elseif distance > APPROACH_DISTANCE then
			flight.state = nil -- on the ground somewhere else
		end
		if distance > FAR_DISTANCE then
			flight.isFar = true
		elseif flight.isFar and distance < APPROACH_DISTANCE and flight.state == "air" then
			flight.isFar = false
			setBoard(vehicle, "APPROACH")
			greet(player, vehicle)
		end
	end
	return u, v, isDown
end

---- The welcome for members on the VIP stands

local function publishArrivals()
	local list = {}
	for index in ipairs(VipAirport.VIP_STANDS) do
		local arrival = arrivals[index]
		list[index] = arrival and { vehicle = arrival.vehicle, name = arrival.name, id = arrival.id } or false
	end
	setElementData(resourceRoot, "airport:arrivals", list)
end

local function isStill(vehicle)
	local x, y, z = getElementVelocity(vehicle)
	return x * x + y * y + z * z < STILL * STILL
end

local function checkArrival(vehicle, flight, u, v)
	if not flight.arrival then
		return
	elseif getTickCount() > flight.arrival then
		flight.arrival = nil
		return
	end
	for index, stand in ipairs(VipAirport.VIP_STANDS) do
		if not arrivals[index] and math.abs(u - stand.u) < VipAirport.STAND_SIZE and math.abs(v - stand.v) < VipAirport.STAND_SIZE and isStill(vehicle) then
			local member = getMemberIn(vehicle)
			flight.arrival = nil
			if not member then
				return
			end
			local name = VipAirport.getName(member)
			arrivals[index] = { vehicle = vehicle, name = name, id = getTickCount(), ends = getTickCount() + ARRIVAL_TIME, u = u, v = v }
			publishArrivals()
			for _, listener in ipairs(getElementsByType("player")) do
				local listenerU, listenerV, listenerZ = VipAirport.getPlace(listener)
				if listener ~= member and VipAirport.isInWorld(listener) and VipAirport.isOnPlot(listenerU, listenerV, listenerZ) then
					VipAirport.tell(listener, "Ladies and gentlemen, please welcome " .. name .. ", just arrived with a " .. VipAirport.getAircraftName(vehicle) .. ".")
				end
			end
			VipAirport.play("bell", -31, -86, VipAirport.FLOOR + 3, 60)
			return
		end
	end
end

local function checkArrivalEnds()
	local isChanged = false
	for index in ipairs(VipAirport.VIP_STANDS) do
		local arrival = arrivals[index]
		if arrival then
			local isGone = not isElement(arrival.vehicle) or getTickCount() > arrival.ends
			if not isGone then
				local u, v = VipAirport.getPlace(arrival.vehicle)
				isGone = getDistanceBetweenPoints2D(u, v, arrival.u, arrival.v) > 1.5
			end
			if isGone then
				arrivals[index], isChanged = nil, true
			end
		end
	end
	if isChanged then
		publishArrivals()
	end
end

setTimer(function()
	for _, player in ipairs(getElementsByType("player")) do
		local vehicle = getPedOccupiedVehicle(player)
		if vehicle and getPedOccupiedVehicleSeat(player) == 0 and VipAirport.isAircraft(vehicle) and VipAirport.isInWorld(vehicle) and VipAirport.getCharacter(player) then
			local u, v, isDown = follow(player, vehicle)
			if isDown then
				checkArrival(vehicle, flights[vehicle], u, v)
			end
		end
	end
	checkArrivalEnds()
end, STEP, 0)

setTimer(function()
	local tick = getTickCount()
	for player, time in pairs(licenseTold) do
		if tick - time > WARN_INTERVAL then
			licenseTold[player] = nil
		end
	end
	for vehicle in pairs(flights) do
		if not isElement(vehicle) then
			flights[vehicle] = nil
		end
	end
end, 60000, 0)

---- Fuel and repairs. The pilot stays in the aircraft

-- Returns the aircraft if it stands still in a place, or nothing
local function getServiceVehicle(player, box)
	local vehicle = getPedOccupiedVehicle(player)
	if not vehicle or getPedOccupiedVehicleSeat(player) ~= 0 or not VipAirport.isAircraft(vehicle) or serviced[vehicle] or (tonumber(getElementData(vehicle, "dbid")) or 0) <= 0 then
		return
	end
	local u, v, z = VipAirport.getPlace(vehicle)
	return VipAirport.isInBox(box, u, v) and z < VipAirport.GROUND + FIELD_HEIGHT and isStill(vehicle) and vehicle or nil
end

-- finish() is called after some seconds if the aircraft still stands there
local function startService(player, vehicle, box, kind, finish)
	serviced[vehicle] = true
	triggerClientEvent(player, "airport:service", resourceRoot, kind, SERVICE_TIME)
	setTimer(function()
		serviced[vehicle] = nil
		if not isElement(player) or not isElement(vehicle) then
			return
		elseif getServiceVehicle(player, box) ~= vehicle then
			return VipAirport.tell(player, "You have moved. Please stand still until we are done.", true)
		end
		finish()
	end, SERVICE_TIME, 1)
end

VipAirport.on("fuel", function(player)
	local box = VipAirport.FUEL_STAND
	local vehicle = getServiceVehicle(player, box)
	if not vehicle then
		return
	elseif getVehicleEngineState(vehicle) then
		return VipAirport.tell(player, "Please turn the engine off first (J).", true)
	end
	local size = exports.vehicle_fuel:getMaxFuel(vehicle) or 100
	if size - (tonumber(getElementData(vehicle, "fuel")) or 0) < 1 then
		return VipAirport.tell(player, "The tank is full.")
	end
	startService(player, vehicle, box, "fuel", function()
		local fuel = tonumber(getElementData(vehicle, "fuel")) or 0
		local amount = math.ceil(size - fuel)
		local isPaid, reason = VipAirport.payEither(player, amount * VipAirport.FUEL_PRICE, "Fuel, " .. amount .. " litres")
		if not isPaid then
			return VipAirport.tell(player, amount .. " litres are " .. VipAirport.formatMoney(amount * VipAirport.FUEL_PRICE) .. ". " .. reason, true)
		end
		exports.anticheat:setEld(vehicle, "fuel", size)
		triggerEvent("fuel:sync", vehicle, player)
		VipAirport.tell(player, "The tank is full: " .. amount .. " litres for " .. VipAirport.formatMoney(amount * VipAirport.FUEL_PRICE) .. ".")
	end)
end, true)

VipAirport.on("repair", function(player)
	local box = VipAirport.WORKSHOP
	local vehicle = getServiceVehicle(player, box)
	if not vehicle then
		return
	elseif getVehicleEngineState(vehicle) then
		return VipAirport.tell(player, "Please turn the engine off first (J).", true)
	elseif tonumber(getElementData(vehicle, "Impounded")) and tonumber(getElementData(vehicle, "Impounded")) > 0 then
		return VipAirport.say("mechanic", "This one is impounded. I'm not allowed to touch it.")
	end
	VipAirport.say("mechanic", "Let me have a look at it.")
	startService(player, vehicle, box, "repair", function()
		local price = VipAirport.getRepairPrice(vehicle)
		local isPaid, reason = VipAirport.payEither(player, price, "Aircraft service")
		if not isPaid then
			return VipAirport.tell(player, "The repair is " .. VipAirport.formatMoney(price) .. ". " .. reason, true)
		end
		fixVehicle(vehicle)
		exports.anticheat:setEld(vehicle, "enginebroke", 0)
		exports.anticheat:setEld(vehicle, "battery", 100)
		if not exports.vehicle:getArmoredCars()[getElementModel(vehicle)] and getElementData(vehicle, "bulletproof") ~= 1 then
			setVehicleDamageProof(vehicle, false)
		end
		VipAirport.say("mechanic", "Done, she is like new. Have a safe flight.")
		VipAirport.tell(player, "The service was " .. VipAirport.formatMoney(price) .. ".")
	end)
end, true)

---- The radar in the tower

local function canControl(player)
	return exports.factions:isPlayerInFaction(player, VipAirport.PILOTS) or hasLicense(player) or exports.global:isAdminOnDuty(player)
end

local function getTraffic()
	local list = {}
	for _, player in ipairs(getElementsByType("player")) do
		local vehicle = getPedOccupiedVehicle(player)
		if vehicle and getPedOccupiedVehicleSeat(player) == 0 and VipAirport.isAircraft(vehicle) and VipAirport.isInWorld(vehicle) then
			local u, v, z = VipAirport.getPlace(vehicle)
			local speedX, speedY, speedZ = getElementVelocity(vehicle)
			local _, _, rotation = getElementRotation(vehicle)
			table.insert(list, {
				vehicle = vehicle, sign = VipAirport.getCallsign(vehicle), name = VipAirport.getAircraftName(vehicle), u = math.floor(u), v = math.floor(v), height = math.floor(z),
				speed = math.floor(math.sqrt(speedX ^ 2 + speedY ^ 2 + speedZ ^ 2) * 180), rotation = math.floor(rotation - VipAirport.ANGLE) % 360,
				hasLicense = hasLicense(player) or isEmergencyFlight(player),
			})
		end
	end
	return list
end

VipAirport.on("watch", function(player, isWatching)
	local u, v, z = VipAirport.getPlace(player)
	watchers[player] = isWatching and VipAirport.isInTower(u, v, z) and { canControl = canControl(player) } or nil
	if watchers[player] then
		triggerClientEvent(player, "airport:traffic", resourceRoot, getTraffic(), watchers[player].canControl)
	end
end)

setTimer(function()
	if not next(watchers) then
		return
	end
	local traffic = getTraffic()
	for player, watcher in pairs(watchers) do
		local isThere = isElement(player) and VipAirport.isInWorld(player)
		if isThere then
			isThere = VipAirport.isInTower(VipAirport.getPlace(player))
		end
		if isThere then
			triggerClientEvent(player, "airport:traffic", resourceRoot, traffic, watcher.canControl)
		else
			watchers[player] = nil
		end
	end
end, TOWER_INTERVAL, 0)

local ORDERS = {
	land = function() return "you can land on runway " .. VipAirport.getLandingEnd(VipAirport.now()) .. ". " .. getWeather() end,
	start = function() return "you can take off. " .. getWeather() end,
	hold = function() return "please hold your position and wait." end,
	leave = function() return "please leave our airspace." end,
}

VipAirport.on("order", function(player, kind, vehicle)
	local tick = getTickCount()
	local u, v, z = VipAirport.getPlace(player)
	if not ORDERS[kind] or not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" or not VipAirport.isAircraft(vehicle) or not VipAirport.isInTower(u, v, z)
		or lastOrder[player] and tick - lastOrder[player] < TOWER_COOLDOWN or not canControl(player) then
		return
	end
	lastOrder[player] = tick
	local text = VipAirport.getCallsign(vehicle) .. ", " .. ORDERS[kind]()
	radioAll(vehicle, text)
	radio(player, text)
end)

VipAirport.on("runway", function(player)
	local u, v, z = VipAirport.getPlace(player)
	if VipAirport.isInTower(u, v, z) and canControl(player) then
		VipAirport.setRunwayClosed(not VipAirport.isRunwayClosed())
		VipAirport.say("tower", VipAirport.isRunwayClosed() and "The runway is closed." or "The runway is open again.")
		VipAirport.log(player, VipAirport.isRunwayClosed() and "RUNWAY CLOSED" or "RUNWAY OPEN")
	end
end)

---- Start and end

addEventHandler("onResourceStart", resourceRoot, function()
	setElementData(resourceRoot, "airport:flights", board)
	publishArrivals()
end)

addEventHandler("onPlayerQuit", root, function()
	reported[source], licenseTold[source], watchers[source], lastOrder[source] = nil, nil, nil, nil
end)
