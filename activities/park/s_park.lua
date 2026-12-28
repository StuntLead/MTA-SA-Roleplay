-- Tickets, day passes, the money of the park, its workers, and the guards at the entrance.

local FLUSH_INTERVAL = 10 * 60 * 1000 -- one line in the finances of the Government for everything in ten minutes
local TRANSACTION_TYPE = 6
local LEADER_RANK = 15 -- the same as for /settax and /setbudget
local SHOP_DISTANCE = 6
local MAX_TICKETS = 10

local pending = 0 -- not yet in the bank account of the Government
local total = { tickets = 0, passes = 0, income = 0, wages = 0, rides = 0, riders = 0 } -- since the start of the resource
local workers = {} -- [player] = what they earned in this shift

Park.isOpen = true
Park.people = {}

---- The people who work here

local PEOPLE = {
	-- name, skin, x, y, z, rotation
	seller = { "Penny Marlow", 211, 351.9, -2016.25, 7.96, 270 },
	guard1 = { "Frank Dole", 71, 364.35, -2009.4, 7.84, 0 },
	guard2 = { "Tony Briggs", 71, 375.65, -2009.4, 7.84, 0 },
}
for id, ride in pairs(Park.RIDES) do
	PEOPLE[id] = { ride.operator[1], ride.operator[2], ride.desk[1], ride.desk[2], ride.desk[3], ride.operator[3] }
end

for id, person in pairs(PEOPLE) do
	local name, skin, x, y, z, rotation = unpack(person)
	local ped = createPed(skin, x, y, z, rotation)
	setElementFrozen(ped, true)
	setElementData(ped, "name", name)
	setElementData(ped, "talk", 0)
	setElementData(ped, "park:person", true)
	Park.people[id] = ped
end

function Park.say(person, text)
	exports["chat-system"]:localIC(Park.people[person], text, 1)
end

function Park.tell(player, text, isError)
	outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
end

function Park.isNear(player, x, y, z, distance)
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return false
	end
	local playerX, playerY, playerZ = getElementPosition(player)
	return getDistanceBetweenPoints3D(playerX, playerY, playerZ, x, y, z) <= distance
end

---- Money

local function flush()
	local government = pending ~= 0 and exports.factions:getFactionFromID(Park.GOVERNMENT)
	if not government then
		return
	end
	local account = -Park.GOVERNMENT
	if pending > 0 then
		exports.bank:giveBankMoney(government, pending)
		exports.bank:addBankTransactionLog(nil, account, pending, TRANSACTION_TYPE, "Santa Maria Fun Pier", "Income of the park")
	else
		exports.bank:takeBankMoney(government, -pending, true)
		exports.bank:addBankTransactionLog(account, nil, -pending, TRANSACTION_TYPE, "Santa Maria Fun Pier", "Wages of the park")
	end
	pending = 0
end
setTimer(flush, FLUSH_INTERVAL, 0)
addEventHandler("onResourceStop", resourceRoot, flush)

---- Tickets and day passes. The value of a pass is "until;name;until as a number".

local function hasPass(player)
	local name, now = getPlayerName(player):gsub("_", " "), getRealTime().timestamp
	for _, item in pairs(exports["item-system"]:getItems(player) or {}) do
		if item[1] == Park.PASS_ITEM then
			local _, owner, ends = unpack(split(tostring(item[2]), ";"))
			if owner == name and (tonumber(ends) or 0) > now then
				return true
			end
		end
	end
	return false
end

-- "pass", "ticket" or false: with what this player can ride
function Park.getAdmission(player, ride)
	return hasPass(player) and "pass" or exports.global:hasItem(player, Park.TICKET_ITEM, Park.RIDES[ride].name) and "ticket" or false
end

function Park.takeTicket(player, ride)
	local admission = Park.getAdmission(player, ride)
	if admission == "ticket" then
		return exports.global:takeItem(player, Park.TICKET_ITEM, Park.RIDES[ride].name) and admission
	end
	return admission
end

local function formatTime(timestamp)
	local time = getRealTime(timestamp)
	return ("%s %d, %02d:%02d"):format(exports.global:numberToMonth(time.month + 1), time.monthday, time.hour, time.minute)
end

addEvent("park:buy", true)
addEventHandler("park:buy", resourceRoot, function(kind, amount)
	local player = client
	amount = math.floor(tonumber(amount) or 1)
	if not player or getElementData(player, "loggedin") ~= 1 or isPedDead(player) or not Park.isNear(player, Park.COUNTER[1], Park.COUNTER[2], Park.COUNTER[3], SHOP_DISTANCE) then
		return
	elseif not Park.isOpen then
		return Park.say("seller", "I'm sorry, the park is closed at the moment.")
	end
	local ride = Park.RIDES[kind]
	local isPass = kind == "pass"
	if not ride and not isPass or amount < 1 or amount > MAX_TICKETS then
		return
	end
	if isPass and hasPass(player) then
		return Park.say("seller", "You already have a day pass that is still good.")
	end
	local item, value, price = Park.TICKET_ITEM, ride and ride.name, ride and ride.price * amount or Park.PASS_PRICE
	if isPass then
		local ends = getRealTime().timestamp + Park.PASS_HOURS * 3600
		item, amount = Park.PASS_ITEM, 1
		value = formatTime(ends) .. ";" .. getPlayerName(player):gsub("_", " ") .. ";" .. ends
	end
	if not exports.global:hasSpaceForItem(player, item, value) then
		return Park.say("seller", "Your pockets are full.")
	elseif not exports.global:hasMoney(player, price) or not exports.global:takeMoney(player, price) then
		return Park.say("seller", "That is $" .. exports.global:formatMoney(price) .. ", please. You don't have enough money with you.")
	end
	local given = 0
	for _ = 1, amount do
		if not exports.global:giveItem(player, item, value) then
			break
		end
		given = given + 1
	end
	if given < amount then -- money back for what didn't fit
		local back = ride and ride.price * (amount - given) or price
		exports.global:giveMoney(player, back)
		price = price - back
		Park.say("seller", "That doesn't fit in your pockets. Here is your money back.")
	end
	if given == 0 then
		return
	end
	pending, total.income = pending + price, total.income + price
	total[isPass and "passes" or "tickets"] = total[isPass and "passes" or "tickets"] + given
	triggerClientEvent(player, "park:bought", resourceRoot)
	if isPass then
		Park.say("seller", "Here is your day pass. You can take every ride until " .. formatTime(getRealTime().timestamp + Park.PASS_HOURS * 3600) .. ". Have fun!")
	else
		Park.say("seller", given == 1 and "Here is your ticket. Enjoy the " .. ride.name .. "!" or "Here are your " .. given .. " tickets. Enjoy the " .. ride.name .. "!")
	end
	exports.logs:dbLog(player, 25, player, "FUN PIER " .. given .. "x " .. (isPass and "DAY PASS" or ride.name) .. " $" .. price)
end)

---- Working here: the workers run the rides in place of the NPC

local paidPassRides = {} -- [character ID] = { the times of the last rides that were paid }

function Park.isWorker(player)
	return workers[player] ~= nil
end

function Park.stopWork(player)
	local earned = workers[player]
	if not earned then
		return
	end
	workers[player] = nil
	Rides.releaseDesk(player)
	if isElement(player) then
		removeElementData(player, "park:worker")
		Park.tell(player, earned > 0 and "Your shift is over. You earned $" .. exports.global:formatMoney(earned) .. " today." or "Your shift is over.")
	end
end

addEvent("park:work", true)
addEventHandler("park:work", resourceRoot, function()
	local player = client
	if not player or getElementData(player, "loggedin") ~= 1 or isPedDead(player) or not Park.isNear(player, Park.COUNTER[1], Park.COUNTER[2], Park.COUNTER[3], SHOP_DISTANCE) then
		return
	elseif workers[player] then
		return Park.stopWork(player)
	elseif not Park.isOpen then
		return Park.say("seller", "I'm sorry, the park is closed at the moment.")
	end
	workers[player] = 0
	setElementData(player, "park:worker", true)
	Park.say("seller", "Welcome to the team! Choose any ride and go to its desk, the person there will let you run it.")
	Park.tell(player, "Your shift has started. You get money for every rider, the big rides pay more. Come back here to end your shift.")
end)

-- riders = { { characterID, "pass" or "ticket" } }, wage = for one of them
function Park.payWorker(player, riders, wagePerRider)
	if not workers[player] then
		return
	end
	local now, count = getRealTime().timestamp, 0
	for _, rider in ipairs(riders) do
		local isPaid = rider[2] == "ticket"
		if not isPaid and rider[1] ~= getElementData(player, "dbid") then
			local times = {}
			for _, time in ipairs(paidPassRides[rider[1]] or {}) do
				if now - time < 3600 then
					table.insert(times, time)
				end
			end
			isPaid = #times < Park.PAID_PASS_RIDES
			if isPaid then
				table.insert(times, now)
			end
			paidPassRides[rider[1]] = times
		end
		count = count + (isPaid and 1 or 0)
	end
	local wage = count * wagePerRider
	if wage > 0 then
		exports.global:giveMoney(player, wage)
		workers[player] = workers[player] + wage
		pending, total.wages = pending - wage, total.wages + wage
		Park.tell(player, "You get $" .. wage .. " for " .. count .. (count == 1 and " rider." or " riders."))
	end
end

function Park.countRide(riders)
	total.rides, total.riders = total.rides + 1, total.riders + riders
end

addEventHandler("onPlayerQuit", root, function()
	Park.stopWork(source)
end)

addEvent("accounts:characters:change", true)
addEventHandler("accounts:characters:change", root, function()
	if client and client == source then
		Park.stopWork(client)
	end
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(workers) do
		removeElementData(player, "park:worker")
	end
end)

---- The guards. The game of the player tells when somebody walks or drives through the detector.

local WARN_INTERVAL = 45000
local WARNINGS = {
	"Hey, stop! The detector is beeping. No weapons in the park, please bring that back to your car.",
	"Excuse me! I can see that you carry a weapon. This is a place for families.",
	"Hold on! No weapons on the pier. Take it away and you are welcome to come back.",
}
local SECOND_WARNING = "You again? I already told you: no weapons in here! I keep my eyes on you."

local warned = {} -- [player] = { time of the last warning, how many }
local lastAlarm = 0

local function hasWeapon(player)
	for slot = 1, 9 do
		local weapon = getPedWeapon(player, slot)
		if weapon and weapon > 0 and (slot ~= 9 or weapon < 41) and getPedTotalAmmo(player, slot) > 0 then
			return true
		end
	end
	return false
end

addEvent("park:detector", true)
addEventHandler("park:detector", resourceRoot, function()
	local player = client
	if not player or getElementData(player, "loggedin") ~= 1 or not Park.isNear(player, 370, -2008, 8, 25) or not hasWeapon(player) then
		return
	elseif exports.factions:getCurrentFactionDuty(player) then
		return -- on duty: police officers and medics may come in with their gear
	end
	local now = getTickCount()
	local x = getElementPosition(player)
	if now - lastAlarm > 1500 then
		lastAlarm = now
		triggerClientEvent("park:alarm", resourceRoot, x < 370.2 and 1 or 2)
	end
	local last = warned[player]
	if last and now - last[1] < WARN_INTERVAL then
		return
	end
	local count = last and now - last[1] < 15 * 60 * 1000 and last[2] + 1 or 1
	warned[player] = { now, count }
	setTimer(function()
		if isElement(player) and Park.isNear(player, 370, -2008, 8, 40) then
			Park.say(x < 370.2 and "guard1" or "guard2", count > 1 and SECOND_WARNING or WARNINGS[math.random(#WARNINGS)])
		end
	end, 900, 1)
end)

addEventHandler("onPlayerQuit", root, function()
	warned[source] = nil
end)

---- /funpier, for the leaders of the Government and higher staff

local function canManage(player)
	local isMember, rank = exports.factions:isPlayerInFaction(player, Park.GOVERNMENT)
	return isMember and (tonumber(rank) or 0) >= LEADER_RANK
		or exports.integration:isPlayerLeadAdmin(player) or exports.integration:isPlayerLeadScripter(player)
end

addCommandHandler("funpier", function(player, _, action)
	if getElementData(player, "loggedin") ~= 1 or not canManage(player) then
		return
	end
	if action == "open" or action == "close" then
		Park.isOpen = action == "open"
		Rides.updateAll()
		exports.logs:dbLog(player, 25, player, "FUN PIER " .. action:upper())
	elseif action then
		outputChatBox("SYNTAX: /funpier [open or close]", player, 255, 194, 14)
		return
	end
	local function format(amount)
		return "$" .. exports.global:formatMoney(amount)
	end
	outputChatBox("The Santa Maria Fun Pier is " .. (Park.isOpen and "open." or "closed. A ride that already started is finished."), player, 255, 194, 14)
	outputChatBox("Since the last restart: " .. total.tickets .. " tickets and " .. total.passes .. " day passes for " .. format(total.income)
		.. ", " .. total.rides .. " rides with " .. total.riders .. " riders, " .. format(total.wages) .. " paid to workers.", player, 255, 255, 255)
end)
