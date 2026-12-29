--[[
	Where players use the bank: at the counter, at an ATM, or online with a phone or a computer.

	Each player who uses it has a session. A client asks with "bank:ask" and gets one "bank:answer". Each kind of question is
	added with Bank.on, with the places where it is allowed. Questions run as a coroutine, so Bank.query can wait for the
	database without stopping the server.
]]

local NPC_TYPES = { ["bank.banking"] = "home", ["bank.cards"] = "cards" } -- peds of ped-system, and the page they show first
local COUNTER_RANGE, ATM_RANGE = 8, 5

local requests = {} -- [name] = { places, run }
local failed = {} -- [coroutine] = what to do when it has an error
local sessions = {} -- [player] = { place, x, y, z, interior, dimension, atm, card, isOpen }

---- Questions

local function proceed(thread, ...)
	local isOk, message = coroutine.resume(thread, ...)
	if not isOk then
		outputDebugString("[BANK] " .. tostring(message), 1)
	end
	if coroutine.status(thread) == "dead" then
		local onError = failed[thread]
		failed[thread] = nil
		if not isOk and onError then
			onError()
		end
	end
end

-- Runs something that uses Bank.query.
function Bank.start(run, onError)
	local thread = coroutine.create(run)
	failed[thread] = onError
	proceed(thread)
end

-- Returns the rows, how many were changed, and the ID of a new row. Nothing when the database has an error.
function Bank.query(text, ...)
	local thread = coroutine.running()
	local query = dbQuery(function(query)
		local rows, count, id = dbPoll(query, 0)
		proceed(thread, rows or nil, count, id)
	end, exports.mysql:getConn("mta"), text, ...)
	if query then
		return coroutine.yield()
	end
end

-- places: "counter", "atm", "online" and "exchange" as a list, or nothing for all places of the bank itself.
-- run(player, data, account, session) returns the answer, or nil and what went wrong.
function Bank.on(name, places, run)
	local allowed = {}
	for _, place in ipairs(places or { "counter", "atm", "online" }) do
		allowed[place] = true
	end
	requests[name] = { places = allowed, run = run }
end

-- Whether a player can use this account
function Bank.mayUse(player, account, session)
	if type(account) ~= "number" then
		return false
	elseif session.place == "atm" then
		return session.isOpen == true and account == session.card.owner
	elseif account > 0 then
		return account == tonumber(getElementData(player, "dbid"))
	end
	local factions = getElementData(player, "faction")
	return type(factions) == "table" and factions[-account] ~= nil and exports.factions:hasMemberPermissionTo(player, -account, "manage_finance") == true
end

local function isThere(player, session)
	if session.place == "online" or session.isOnline then
		return true
	elseif session.atm and not isElement(session.atm) then
		return false
	end
	local x, y, z = getElementPosition(player)
	return getElementInterior(player) == session.interior and getElementDimension(player) == session.dimension
		and getDistanceBetweenPoints3D(x, y, z, session.x, session.y, session.z) <= (session.atm and ATM_RANGE or COUNTER_RANGE)
end

addEvent("bank:ask", true)
addEventHandler("bank:ask", resourceRoot, function(number, name, data)
	local player, request = client, requests[name]
	local session = sessions[player]
	if not session or not request or type(number) ~= "number" then
		return
	end
	local wasOpen = session.isOpen
	local function answer(result, problem)
		if isElement(player) then
			triggerClientEvent(player, "bank:answer", resourceRoot, number, result or false, problem or false, wasOpen and not session.isOpen)
		end
	end
	data = type(data) == "table" and data or {}
	if getElementData(player, "loggedin") ~= 1 or not request.places[session.place] then
		return answer(nil, "This isn't possible here.")
	elseif not isThere(player, session) then
		return answer(nil, "You are too far away.")
	elseif session.isBusy then
		return answer(nil, "One moment please, the bank is still working.")
	elseif name:sub(1, 4) ~= "atm." and not Bank.mayUse(player, data.account, session) then
		return answer(nil, "You can't use this account.")
	end
	session.isBusy = request.isAlone
	Bank.start(function()
		local result, problem = request.run(player, data, data.account, session)
		if request.isAlone then
			session.isBusy = nil
		end
		answer(result, problem)
	end, function()
		if request.isAlone then
			session.isBusy = nil
		end
		answer(nil, "The bank has an error. Tell it to a scripter.")
	end)
end)

-- The same as Bank.on for everything that moves money: the next question has to wait until this one is done.
function Bank.onMoney(name, places, run)
	Bank.on(name, places, run)
	requests[name].isAlone = true
end

---- Messages

function Bank.tell(player, text)
	exports.hud:sendBottomNotification(player, Bank.NAME, text)
end

-- Everybody online who can use the account
function Bank.getUsers(account)
	if account > 0 then
		return { Bank.getHolder(account) }
	end
	local users = {}
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 and Bank.mayUse(player, account, { place = "online" }) then
			table.insert(users, player)
		end
	end
	return users
end

-- Windows that show this account load their page again.
function Bank.refresh(account)
	for player, session in pairs(sessions) do
		if session.place ~= "atm" and Bank.mayUse(player, account, session) then
			triggerClientEvent(player, "bank:changed", resourceRoot, account)
		end
	end
end

---- Opening

-- For other windows that ask with "bank:ask", like the one of the stock exchange. session: { place, isOnline }, or with
-- x, y, z, interior and dimension instead of isOnline.
function Bank.openSession(player, session)
	sessions[player] = session
end

local function getAccounts(player)
	local character = tonumber(getElementData(player, "dbid"))
	local accounts = { { id = character, name = Bank.getName(character) or "You", balance = Bank.getBalance(character) } }
	for faction in pairs(getElementData(player, "faction") or {}) do
		if Bank.mayUse(player, -faction, { place = "online" }) and Bank.getHolder(-faction) then
			table.insert(accounts, { id = -faction, name = Bank.getName(-faction), balance = Bank.getBalance(-faction) })
		end
	end
	return accounts
end

local function open(player, session, page, name)
	sessions[player] = session
	Bank.start(function()
		local info = { place = session.place, page = page, name = name, hours = tonumber(getElementData(player, "hoursplayed")) or 0 }
		info.accounts = getAccounts(player)
		info.card = Bank.getCard(info.accounts[1].id)
		info.savings = Bank.getWealth(info.accounts[1].id) - info.accounts[1].balance
		info.requests = Bank.countRequests(info.accounts)
		if isElement(player) and sessions[player] == session then
			triggerClientEvent(player, "bank:open", resourceRoot, info)
		end
	end, function()
		sessions[player] = nil
	end)
end

-- wanted: the page of the person at the counter who was clicked, if the ped isn't known
local function openCounter(player, ped, wanted)
	local x, y, z = getElementPosition(player)
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	local page, name
	if isElement(ped) and NPC_TYPES[getElementData(ped, "rpp.npc.type") or ""] then
		local pedX, pedY, pedZ = getElementPosition(ped)
		if getElementInterior(ped) == interior and getElementDimension(ped) == dimension and getDistanceBetweenPoints3D(x, y, z, pedX, pedY, pedZ) <= COUNTER_RANGE then
			page, name = NPC_TYPES[getElementData(ped, "rpp.npc.type")], getElementData(ped, "name")
		end
	end
	if Bank.isInVault(player) then
		page, name = "vault", "Walter Briggs"
	end
	local nearest
	for _, place in ipairs(page ~= "vault" and Bank.PEDS or {}) do
		local distance = getDistanceBetweenPoints3D(x, y, z, place.x, place.y, place.z)
		local isBetter = place.page and (not page or place.page == wanted and (page ~= wanted or nearest and distance < nearest))
		if isBetter and place.interior == interior and place.dimension == dimension and distance <= COUNTER_RANGE then
			page, name, nearest = place.page, place.name, distance
		end
	end
	if page then
		open(player, { place = "counter", x = x, y = y, z = z, interior = interior, dimension = dimension }, page, name and tostring(name):gsub("_", " ") or nil)
	end
	return page ~= nil
end

local function openATM(player, atm)
	if not isElement(atm) or getElementType(atm) ~= "object" or getElementModel(atm) ~= Bank.ATM_MODEL or getElementParent(getElementParent(atm)) ~= resourceRoot then
		return
	end
	for other, session in pairs(sessions) do
		if other ~= player and session.atm == atm and isThere(other, session) then
			return Bank.tell(player, "Somebody else is using this ATM. Please wait in line.")
		end
	end
	local x, y, z = getElementPosition(atm)
	local session = { place = "atm", atm = atm, x = x, y = y, z = z, interior = getElementInterior(atm), dimension = getElementDimension(atm) }
	if not isThere(player, session) then
		return
	end
	sessions[player] = session
	triggerClientEvent(player, "bank:openATM", resourceRoot, Bank.getInsertedCard(atm), Bank.getPocketCards(player), exports.global:getElementZoneName(atm))
end

-- place: "counter" with the ped, "atm" with the ATM, or "online". page: what the counter shows first, see Bank.PEDS
function openBank(player, place, element, page)
	if getElementData(player, "loggedin") ~= 1 or isPedDead(player) then
		return
	elseif place == "counter" then
		if not openCounter(player, element, page) then
			Bank.tell(player, "Come a bit closer to the counter.")
		end
	elseif place == "atm" then
		openATM(player, element)
	elseif place == "online" then
		open(player, { place = "online" }, "home")
	end
end

addEvent("bank:visit", true)
addEventHandler("bank:visit", resourceRoot, function(place, element, page)
	openBank(client, place, isElement(element) and element or nil, page)
end)

-- From the peds of other resources
addEvent("bank:showGeneralServiceGUI", true)
addEventHandler("bank:showGeneralServiceGUI", root, function(_, ped)
	if client then
		openBank(client, "counter", ped, "home")
	end
end)

addEvent("bank:closed", true)
addEventHandler("bank:closed", resourceRoot, function()
	local session = sessions[client]
	sessions[client] = nil
	if session and session.atm and isThere(client, session) then
		Bank.ejectCard(client, session.atm)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	sessions[source] = nil
end)
