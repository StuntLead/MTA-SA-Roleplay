-- Self-driving taxi: orders, payment and who may get in. The app itself is in the phone resource (phone_tesla_c.lua).

TeslaOrders = {}

local WAITING_TIME = 3 * 60 * 1000 -- how long it waits for the customer
local BOARDING_TIME = 6000 -- after the customer got in, for friends
local LEAVING_TIME = 45 * 1000 -- to get out at the destination
local PATIENCE = 2 * 60 * 1000 -- how long orders wait for a car that can't drive, before the money goes back
local ROAD_DISTANCE = 80 -- how far a customer can be from a road
local MAP_DISTANCE = 120 -- how far a place on the map can be from a road
local PICKUP_DISTANCE = 300 -- how far the customer can go after ordering, the car still finds them
local PRICE_DISTANCE, PRICE_TIME = 100, 5 * 60 * 1000 -- how long a price that was shown stays the same
local GATE_TIME = 30 * 1000 -- how long it waits at a closed gate
local GOVERNMENT = "Government of Los Santos"

local orders = {} -- the first one is being driven. state: queued, coming, waiting, riding, arrived
local isGoingHome = false
local nextStart, problemSince

local function notify(player, message)
	if player then
		exports.hud:sendBottomNotification(player, "Tesla", message)
	end
end

local function getPlayer(order)
	if not isElement(order.player) or getElementData(order.player, "dbid") ~= order.character then
		order.player = nil
		for _, player in ipairs(getElementsByType("player")) do
			if getElementData(player, "loggedin") == 1 and getElementData(player, "dbid") == order.character then
				order.player = player
			end
		end
	end
	return order.player
end

local function getOrder(player)
	local character = getElementData(player, "dbid")
	for index, order in ipairs(orders) do
		if order.character == character then
			return order, index
		end
	end
	return nil
end

-- Money

local function getGovernment()
	return getTeamFromName(GOVERNMENT) or nil
end

local function takePayment(player, method, price, destination)
	if method == "bank" then
		if not exports.bank:hasBankMoney(player, price) then
			return false, "You don't have $" .. exports.global:formatMoney(price) .. " in the bank."
		elseif not exports.bank:takeBankMoney(player, price) then
			return false, "The payment didn't work. Try again."
		end
	else
		if not exports.global:hasMoney(player, price) then
			return false, "You don't have $" .. exports.global:formatMoney(price) .. " in cash."
		elseif not exports.global:takeMoney(player, price) then
			return false, "The payment didn't work. Try again."
		end
	end

	local government = getGovernment()
	if government then
		exports.global:giveMoney(government, price)
		if method == "bank" then
			exports.bank:addBankTransactionLog(getElementData(player, "dbid"), -getElementData(government, "id"), price, 2, "Tesla ride", "To " .. destination)
		end
	end
	exports.logs:dbLog(player, 25, player, "TESLA RIDE $" .. price .. " (" .. method .. ") TO " .. destination)
	return true
end

local function giveMoneyBack(order)
	local player = getPlayer(order)
	if player and order.method == "cash" then
		exports.global:giveMoney(player, order.price)
	elseif player then
		exports.bank:giveBankMoney(player, order.price)
	else
		dbExec(exports.mysql:getConn("mta"), "UPDATE characters SET bankmoney = bankmoney + ? WHERE id = ?", order.price, order.character)
	end
	local government = getGovernment()
	if government then
		exports.global:takeMoney(government, order.price, true)
	end
	notify(player, "The car can't make it. You got your $" .. exports.global:formatMoney(order.price) .. " back.")
	if player then
		exports.logs:dbLog(player, 25, player, "TESLA RIDE REFUND $" .. order.price .. " (" .. order.method .. ")")
	end
end

-- What the app shows

local function sendStatus(player)
	local order, index = getOrder(player)
	local status = false
	if order then
		status = { state = order.state, destination = order.to.name, before = index - 1, vehicle = TeslaCar.getVehicle() or false }
		if order.state == "coming" or order.state == "riding" then
			status.seconds, status.metres, status.x, status.y, status.z = TeslaCar.getProgress()
		elseif order.state == "waiting" then
			status.left = math.max(0, math.ceil((order.deadline - getTickCount()) / 1000))
			status.x, status.y, status.z = order.stopX, order.stopY, order.stopZ
		end
	end
	triggerClientEvent(player, "tesla:status", player, status)
end

local function sendAllStatus()
	for _, order in ipairs(orders) do
		local player = getPlayer(order)
		if player then
			sendStatus(player)
		end
	end
end

-- Places on the map

-- Without additions like "Interstate 425 West - Liberty Tunnel"
local function getStreetName(x, y)
	local street, nearest = nil, 40
	for _, node in pairs(vehicleNodes[getAreaID(x, y)] or {}) do
		if node.streetname then
			local distance = getDistanceBetweenPoints2D(x, y, node.x, node.y)
			if distance < nearest then
				street, nearest = node.streetname, distance
			end
		end
	end
	return street and street:gsub(" %- .*", ""):gsub("[,/].*", "") or nil
end

local function getPlaceName(x, y, z)
	local street = getStreetName(x, y)
	local area = getZoneName(x, y, z)
	if not area or area == "Unknown" or area == "" or area == street then
		return street or "the place you chose"
	end
	return street and street .. ", " .. area or area
end

-- The road closest to a place on the map. z is only known after it was found once.
local function findPlace(x, y, z)
	for _, value in ipairs({ x or false, y or false, z or 0 }) do
		if type(value) ~= "number" or value ~= value or math.abs(value) > 4000 then
			return nil
		end
	end
	local index, distance, along = TeslaRoads.getNearest(x, y, z)
	if not index or distance > MAP_DISTANCE then
		return nil
	end
	x, y, z = TeslaRoads.getPlace(index, along)
	return { x = x, y = y, z = z, name = getPlaceName(x, y, z) }
end

-- Prices

local function isOutside(player)
	return getElementInterior(player) == 0 and getElementDimension(player) == 0
end

local function isRoadNear(x, y, z)
	local _, distance = TeslaRoads.getNearest(x, y, z)
	return distance ~= nil and distance <= ROAD_DISTANCE
end

local prices = {} -- the last ones shown to each player: { [destination] = price }

-- 1, 2, ... are the fixed destinations, 0 is a place on the map
local function getDestination(number, x, y, z)
	if number == 0 then
		return findPlace(x, y, z)
	end
	local destination = TESLA_DESTINATIONS[number]
	return destination and { name = destination.name, x = destination.x, y = destination.y, z = destination.z, nearSide = true }
end

-- The price of a ride from where the player is now. Returns nil if there is no way, or the player is inside.
-- pause: see TeslaRoads.getDistance
local function getPrice(player, number, destination, pause)
	if not isOutside(player) then
		return nil
	end
	local x, y, z = getElementPosition(player)
	if not isRoadNear(x, y, z) then
		return nil
	end
	local shown = prices[player] or {}
	prices[player] = shown
	local last, now = shown[number], getTickCount()
	if last and now - last.time < PRICE_TIME and getDistanceBetweenPoints2D(last.toX, last.toY, destination.x, destination.y) < 5
		and getDistanceBetweenPoints3D(x, y, z, last.x, last.y, last.z) < PRICE_DISTANCE then
		return last.price, last.metres
	end
	local metres = TeslaRoads.getDistance({ x = x, y = y, z = z }, destination, pause)
	if not metres then
		return nil
	end
	local price
	price, metres = TeslaRoute.getPrice(metres)
	shown[number] = { price = price, metres = metres, x = x, y = y, z = z, toX = destination.x, toY = destination.y, time = now }
	return price, metres
end

addEventHandler("onPlayerQuit", root, function()
	prices[source] = nil
end)

-- Rides

local startNext

local function removeOrder(order)
	for index, other in ipairs(orders) do
		if other == order then
			table.remove(orders, index)
			break
		end
	end
	local player = getPlayer(order)
	if player then
		sendStatus(player)
	end
	sendAllStatus()
end

-- The first order is over. The car stops first, if it's driving.
local function finishFirst()
	removeOrder(orders[1])
	if TeslaCar.isDriving() then
		TeslaCar.stop(startNext)
	else
		nextStart = getTickCount() + 2000
	end
end

local function onLost()
	isGoingHome = false
	nextStart = getTickCount() + 2000
	if orders[1] and orders[1].state ~= "queued" then
		giveMoneyBack(orders[1])
		removeOrder(orders[1])
	end
end

local function onAtDestination()
	local order = orders[1]
	order.state = "arrived"
	order.deadline = getTickCount() + LEAVING_TIME
	local player = getPlayer(order)
	if player and getPedOccupiedVehicle(player) == TeslaCar.getVehicle() then
		local message = "You have arrived at " .. order.to.name .. ". You can get out now."
		if order.isGateClosed then
			message = "The gate stayed closed, so your ride ends here. You can get out now."
		elseif order.isStopped then
			message = "You can get out here."
		end
		notify(player, message)
	end
	sendAllStatus()
end

local function removePassengers(vehicle)
	local x, y, z = getElementPosition(vehicle)
	local _, _, heading = getElementRotation(vehicle)
	for seat, passenger in pairs(getVehicleOccupants(vehicle) or {}) do
		removePedFromVehicle(passenger)
		local side = seat * 1.2
		setElementPosition(passenger, x + math.cos(math.rad(heading)) * 2.5 - math.sin(math.rad(heading)) * side,
			y + math.sin(math.rad(heading)) * 2.5 + math.cos(math.rad(heading)) * side, z + 0.3)
	end
end

local function startRide(order)
	if TeslaCar.drive(order.to, onAtDestination, onLost) then
		order.state = "riding"
	else
		giveMoneyBack(order)
		finishFirst()
	end
	sendAllStatus()
end

-- The car stands in front of a closed gate with people inside. It never takes them through: they could get into places
-- they aren't allowed in. This is called again and again while it stands there.
function TeslaOrders.onGate()
	local order, now = orders[1], getTickCount()
	if not order or order.state ~= "riding" or order.isStopped then
		return
	end
	if not order.gateNews or now - order.gateNews > 10000 then
		order.gateSince = now
		notify(getPlayer(order), "There is a closed gate ahead. If it isn't opened in " .. GATE_TIME / 1000 .. " seconds, your ride ends here.")
	elseif now - order.gateSince > GATE_TIME then
		order.isStopped, order.isGateClosed = true, true
		TeslaCar.stop(onAtDestination)
	end
	order.gateNews = now
end

local function onAtCustomer()
	local order = orders[1]
	order.state = "waiting"
	order.deadline = getTickCount() + WAITING_TIME
	order.stopX, order.stopY, order.stopZ = getElementPosition(TeslaCar.getVehicle())
	notify(getPlayer(order), "Your car is here! Get in as a passenger. It waits for " .. WAITING_TIME / 60000 .. " minutes.")
	sendAllStatus()
end

local function goHome()
	local vehicle = TeslaCar.getVehicle()
	local home = getElementData(vehicle, "respawnposition")
	if type(home) ~= "table" or not tonumber(home[1]) then
		TeslaCar.setEngine(false)
		return
	end
	local x, y, z = getElementPosition(vehicle)
	if getDistanceBetweenPoints3D(x, y, z, home[1], home[2], home[3]) < 6 then
		TeslaCar.setEngine(false)
		return
	end
	isGoingHome = TeslaCar.drive({ x = home[1], y = home[2], z = home[3], heading = tonumber(home[6]) or 0 }, function()
		isGoingHome = false
		if orders[1] then
			startNext()
		else
			setElementPosition(vehicle, home[1], home[2], home[3])
			setElementRotation(vehicle, home[4] or 0, home[5] or 0, home[6] or 0)
			TeslaCar.setEngine(false)
		end
	end, onLost)
	if not isGoingHome then
		TeslaCar.setEngine(false) -- there is no way home, so it stays here
	end
end

function startNext()
	nextStart, isGoingHome = nil, false
	local order = orders[1]
	local vehicle = TeslaCar.getVehicle()
	if vehicle and not getVehicleOccupant(vehicle, 0) then
		removePassengers(vehicle) -- whoever is still inside would block the car for the next customer
	end
	if TeslaCar.getProblem() then
		if order then
			problemSince = problemSince or getTickCount()
			if getTickCount() - problemSince > PATIENCE then
				giveMoneyBack(order)
				removeOrder(order)
			end
			nextStart = getTickCount() + 5000
		end
		return
	end
	problemSince = nil
	if not order then
		goHome()
		return
	end

	local player = getPlayer(order)
	if not player then
		finishFirst() -- left the game before the car could come
		return
	end
	if isOutside(player) then
		-- not after a long way: the price was for a ride from where it was ordered
		local x, y, z = getElementPosition(player)
		if isRoadNear(x, y, z) and getDistanceBetweenPoints2D(x, y, order.x, order.y) < PICKUP_DISTANCE then
			order.x, order.y, order.z = x, y, z
		end
	end
	if TeslaCar.drive({ x = order.x, y = order.y, z = order.z }, onAtCustomer, onLost) then
		order.state = "coming"
		local seconds = TeslaCar.getProgress()
		notify(player, "Your car is on its way. It will be there in about " .. math.max(1, math.ceil(seconds / 60)) .. " min.")
	else
		giveMoneyBack(order)
		finishFirst()
	end
	sendAllStatus()
end

local lastStatus = 0
local function tick()
	local now = getTickCount()
	local vehicle = TeslaCar.getVehicle()
	if nextStart and now >= nextStart then
		if TeslaCar.isDriving() then
			nextStart = nil
			TeslaCar.stop(startNext)
		else
			startNext()
		end
	end

	local order = orders[1]
	if order and vehicle then
		local player = getPlayer(order)
		local isInside = player and getPedOccupiedVehicle(player) == vehicle
		local isEmpty = not next(getVehicleOccupants(vehicle) or {})
		if order.state == "waiting" then
			if isInside then
				order.leaveAt = order.leaveAt or now + BOARDING_TIME
				if now >= order.leaveAt then
					startRide(order)
				end
			else
				order.leaveAt = nil
				if now > order.deadline then
					notify(player, "You didn't get in, so your car has left. There is no money back.")
					removePassengers(vehicle)
					finishFirst()
				end
			end
		elseif order.state == "riding" and isEmpty then
			finishFirst()
		elseif order.state == "arrived" then
			if isEmpty then
				finishFirst()
			elseif now > order.deadline then
				removePassengers(vehicle)
			end
		end
	end
	if now - lastStatus > 2000 then
		lastStatus = now
		sendAllStatus()
	end
end

-- The app

addEvent("tesla:open", true)
addEventHandler("tesla:open", root, function()
	if not client or client ~= source then
		return
	end
	local names = {}
	for number, destination in ipairs(TESLA_DESTINATIONS) do
		names[number] = destination.name
	end
	triggerClientEvent(client, "tesla:app", client, { price = TESLA_PRICE, kmPrice = TESLA_KM_PRICE, destinations = names })
	sendStatus(client)
end)

local function sendPrice(player, number, destination, price, metres)
	triggerClientEvent(player, "tesla:price", player, number, price or false, metres or false, destination.x, destination.y)
end

-- shownPrice is what the player saw before pressing Order. Nobody pays a price they haven't seen.
local function order(player, number, method, shownPrice, mapX, mapY, mapZ)
	local destination = getDestination(number, mapX, mapY, mapZ)
	if not destination or (method ~= "cash" and method ~= "bank") or getElementData(player, "loggedin") ~= 1 or isPedDead(player) then
		return "That didn't work. Try again."
	elseif getOrder(player) then
		return "You already have a ride."
	elseif not isOutside(player) then
		return "Go outside first."
	end
	if not orders[1] then
		local problem = not isGoingHome and TeslaCar.getProblem()
		if problem then
			return problem
		end
	end
	local x, y, z = getElementPosition(player)
	if not isRoadNear(x, y, z) then
		return "There is no road close to you."
	elseif getDistanceBetweenPoints2D(x, y, destination.x, destination.y) < 60 then
		return number == 0 and "You are already there." or "You are already at " .. destination.name .. "."
	end
	local price, metres = getPrice(player, number, destination)
	if not price then
		return "The car can't drive there from here."
	elseif price ~= shownPrice then
		sendPrice(player, number, destination, price, metres)
		return "The price is $" .. exports.global:formatMoney(price) .. " now. Press Order again if that's fine."
	end
	local isPaid, problem = takePayment(player, method, price, destination.name)
	if not isPaid then
		return problem
	end

	table.insert(orders, { state = "queued", character = getElementData(player, "dbid"), player = player,
		to = destination, method = method, price = price, x = x, y = y, z = z })
	if #orders == 1 then
		nextStart = getTickCount()
	else
		notify(player, "You are in line. The car comes to you after " .. (#orders - 1) .. (#orders == 2 and " other ride." or " other rides."))
	end
	return nil
end

local ORDER_TIME = 500 -- milliseconds between two tries
local ordered = {}

addEvent("tesla:order", true)
addEventHandler("tesla:order", root, function(number, method, shownPrice, x, y, z)
	if client and client == source then
		local problem = "One moment. Try again."
		if getTickCount() - (ordered[client] or -ORDER_TIME) >= ORDER_TIME then
			ordered[client] = getTickCount()
			problem = order(client, tonumber(number), method, shownPrice, x, y, z)
		end
		triggerClientEvent(client, "tesla:answer", client, problem or false)
		sendStatus(client)
	end
end)

-- The app asks for prices. Finding the way across the whole map takes about 0.1 seconds. That would be felt by everybody,
-- so it's done in small parts. If a player asks for several prices, only the last one matters.
local PART_TIME = 50
local questions, jobs = {}, {}
local jobTimer

local function answerQuestions(player)
	while questions[player] do
		local question = questions[player]
		questions[player] = nil
		local price, metres = getPrice(player, question.number, question.destination, coroutine.yield)
		if isElement(player) and not questions[player] then
			sendPrice(player, question.number, question.destination, price, metres)
		end
	end
end

local function continueJob(player)
	local job = jobs[player]
	local isFine, problem = coroutine.resume(job, player)
	if not isFine then
		outputDebugString("Tesla price: " .. tostring(problem), 1)
	end
	if coroutine.status(job) == "dead" then
		jobs[player] = nil
	end
end

local function continueJobs()
	for player in pairs(jobs) do
		if isElement(player) then
			continueJob(player)
		else
			jobs[player] = nil
		end
	end
	if not next(jobs) then
		killTimer(jobTimer)
		jobTimer = nil
	end
end

local function askPrice(player, number, destination)
	questions[player] = { number = number, destination = destination }
	if not jobs[player] then
		jobs[player] = coroutine.create(answerQuestions)
		continueJob(player)
		if jobs[player] and not jobTimer then
			jobTimer = setTimer(continueJobs, PART_TIME, 0)
		end
	end
end

addEventHandler("onPlayerQuit", root, function()
	questions[source], jobs[source], ordered[source] = nil, nil, nil
end)

-- A click on the map
addEvent("tesla:pick", true)
addEventHandler("tesla:pick", root, function(x, y)
	if client and client == source then
		local place = findPlace(x, y)
		triggerClientEvent(client, "tesla:place", client, place or false)
		if place then
			askPrice(client, 0, place)
		end
	end
end)

addEvent("tesla:quote", true)
addEventHandler("tesla:quote", root, function(number, x, y, z)
	number = tonumber(number)
	if client and client == source and number then
		local destination = getDestination(number, x, y, z)
		if destination then
			askPrice(client, number, destination)
		end
	end
end)

addEvent("tesla:cancel", true)
addEventHandler("tesla:cancel", root, function()
	local current = client and client == source and getOrder(client)
	if not current then
		return
	elseif current.state == "queued" then
		removeOrder(current)
	elseif current.state == "coming" or current.state == "waiting" then
		if TeslaCar.getVehicle() then
			removePassengers(TeslaCar.getVehicle())
		end
		finishFirst()
	elseif current.state == "riding" and not current.isStopped and TeslaCar.isDriving() then
		current.isStopped = true
		TeslaCar.stop(onAtDestination)
	end
end)

-- Getting in and out

local function canDriveByHand(player, vehicle)
	return exports.factions:isPlayerInFaction(player, getElementData(vehicle, "faction")) or exports.integration:isPlayerScripter(player)
		or exports.integration:isPlayerTrialAdmin(player, true)
end

local function onStartEnter(player, seat)
	local current = orders[1]
	local isIdle = not current and not TeslaCar.isDriving()
	local message
	if seat == 0 then
		if not isIdle then
			message = "The car drives by itself. Take another seat."
		elseif not canDriveByHand(player, source) then
			message = "The car drives by itself. Order a ride with the Tesla app on your phone."
		end
	elseif isIdle then
		if not getVehicleOccupant(source, 0) then
			message = "Order a ride with the Tesla app on your phone."
		end
	elseif not current or current.state ~= "waiting" then
		message = "This car is not waiting for you."
	else
		local customer = getPlayer(current)
		if player ~= customer and not (customer and getPedOccupiedVehicle(customer) == source) then
			message = "This car is waiting for somebody else."
		end
	end
	if message then
		cancelEvent()
		notify(player, message)
	end
end

local function onStartExit(player)
	if TeslaCar.isDriving() then
		cancelEvent()
		notify(player, "Press \"Stop here\" in the Tesla app if you want to get out.")
	end
end

function TeslaOrders.onVehicleFound(vehicle)
	setVehicleDamageProof(vehicle, true)
	addEventHandler("onVehicleStartEnter", vehicle, onStartEnter)
	addEventHandler("onVehicleStartExit", vehicle, onStartExit)
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(tick, 500, 0)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, waiting in ipairs(orders) do
		if waiting.state ~= "arrived" then
			giveMoneyBack(waiting)
			waiting.state = "arrived"
		end
		local player = getPlayer(waiting)
		if player then
			triggerClientEvent(player, "tesla:status", player, false)
		end
	end
	local vehicle = TeslaCar.getVehicle()
	if vehicle and (orders[1] or TeslaCar.isDriving()) then
		setElementVelocity(vehicle, 0, 0, 0)
		setElementSyncer(vehicle, true)
		setElementFrozen(vehicle, true)
	end
end)
