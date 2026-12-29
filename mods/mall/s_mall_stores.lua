--[[
	Who owns the stores of the Verona Mall. The mall belongs to one faction, set with /setmallfaction. Its leaders sell the
	stores in the /mall window to a player of their choice, who gets an offer and pays the mall. The owner can change the
	name and the sign, close the shutter, get keys, and give the store back.
]]

local OFFER_TIME = 60000
local OFFER_DISTANCE = 30 -- metres between a new owner and the mall's leader, or the leader can sell from anywhere to themself
local SHUTTER_PAUSE = 2500
local INCOME = 13 -- the kind of a bank transaction

local stores = {} -- by number: { element, name, owner, faction, supplies, isClosed, note, cost, sign }
local offers = {} -- by player: { number, price, seller, timer }
local lastShutter = {}

local function getConnection()
	return exports.mysql:getConn("mta")
end

local function say(player, isGood, message)
	if isElement(player) then
		outputChatBox(message, player, isGood and 0 or 255, isGood and 255 or 0, 0)
	end
end

local function log(player, text)
	exports.logs:dbLog(player, 4, player, "MALL " .. text)
end

local function formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function clean(text, length)
	text = tostring(text or ""):gsub("%c", ""):gsub("#%x%x%x%x%x%x", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return utfSub(text, 1, length)
end

---- The data

local function setData(element, key, value)
	exports.anticheat:changeProtectedElementDataEx(element, key, value, true)
end

-- Other files of the mall use these too
Mall.getConnection, Mall.say, Mall.log, Mall.formatMoney, Mall.clean, Mall.setData = getConnection, say, log, formatMoney, clean, setData

-- Tells everybody. The names of the data are the ones an interior has, because the shops read them.
local function publish(number)
	local store = stores[number]
	setData(store.element, "name", store.name)
	setData(store.element, "sign", store.sign)
	setData(store.element, "business:note", store.note)
	setData(store.element, "status", {
		type = 1, disabled = false, locked = store.isClosed, owner = store.owner, faction = store.faction,
		cost = store.cost, supplies = store.supplies,
	})
end

local function save(number)
	local store = stores[number]
	local name = store.name ~= Mall.getDefaultName(number) and store.name or ""
	local values = { name, store.owner, store.faction, store.supplies, store.isClosed and 1 or 0, store.note, store.cost, store.sign }
	local fields = "`name` = ?, `owner` = ?, `faction` = ?, `supplies` = ?, `closed` = ?, `note` = ?, `cost` = ?, `sign` = ?"
	local all = { number }
	for _ = 1, 2 do
		for _, value in ipairs(values) do
			table.insert(all, value)
		end
	end
	return dbExec(getConnection(), "INSERT INTO `mall_stores` SET `id` = ?, " .. fields .. " ON DUPLICATE KEY UPDATE " .. fields, unpack(all))
end

local function removeKeys(number)
	exports["item-system"]:deleteAll(5, Mall.getKey(number))
end

local function createStore(number, row)
	local element = createElement("mallstore", "mallstore" .. number)
	setData(element, "dbid", number)
	setData(element, "key", Mall.getKey(number))
	local isBoutique = Mall.STORES[number].boutique ~= nil
	local wasSold = isBoutique and row and (tonumber(row.owner) or 0) > 0
	if wasSold then -- it was the store of a player before it became a boutique
		row = nil
		outputDebugString("[Verona Mall] Store " .. number .. " is " .. Mall.getDefaultName(number) .. " now. It belonged to a player before.", 2)
	end
	local name = row and tostring(row.name or "") or ""
	stores[number] = {
		element = element,
		name = name ~= "" and name or Mall.getDefaultName(number),
		owner = not isBoutique and row and tonumber(row.owner) or 0,
		faction = isBoutique and Mall.getFaction() or row and tonumber(row.faction) or 0,
		supplies = row and row.supplies and row.supplies ~= "" and row.supplies or "[ [ ] ]",
		isClosed = row ~= nil and tonumber(row.closed) == 1,
		note = row and row.note or "",
		cost = row and tonumber(row.cost) or 0,
		sign = row and Mall.SIGNS[tonumber(row.sign)] and tonumber(row.sign) or 1,
	}
	publish(number)
	if wasSold then
		save(number)
		removeKeys(number)
	end
end

local function loadStores()
	local connection = getConnection()
	if not connection then
		outputDebugString("[Verona Mall] No connection to the database, the stores can't be loaded.", 1)
		return
	end
	dbExec(connection, "CREATE TABLE IF NOT EXISTS `mall_stores` (`id` INT NOT NULL PRIMARY KEY, `name` VARCHAR(60) NOT NULL DEFAULT '', "
		.. "`owner` INT NOT NULL DEFAULT 0, `faction` INT NOT NULL DEFAULT 0, `supplies` TEXT NULL, `closed` TINYINT(1) NOT NULL DEFAULT 0, "
		.. "`note` VARCHAR(255) NOT NULL DEFAULT '', `cost` INT NOT NULL DEFAULT 0, `sign` INT NOT NULL DEFAULT 1)")
	dbExec(connection, "CREATE TABLE IF NOT EXISTS `mall_settings` (`name` VARCHAR(30) NOT NULL PRIMARY KEY, `value` VARCHAR(100) NOT NULL DEFAULT '')")
	dbQuery(function(query)
		local settings = dbPoll(query, 0)
		for _, row in ipairs(settings or {}) do
			if row.name == "faction" then
				setData(resourceRoot, "mall:faction", tonumber(row.value) or 0)
			end
		end
		dbQuery(function(storeQuery)
			local result = dbPoll(storeQuery, 0)
			if not result then
				outputDebugString("[Verona Mall] The stores couldn't be loaded from the database.", 1)
				return
			end
			local rows = {}
			for _, row in ipairs(result) do
				rows[tonumber(row.id)] = row
			end
			for number in ipairs(Mall.STORES) do
				createStore(number, rows[number])
			end
		end, getConnection(), "SELECT * FROM `mall_stores`")
	end, connection, "SELECT * FROM `mall_settings`")
end
addEventHandler("onResourceStart", resourceRoot, loadStores)

-- Exported, for the shops: saves the stock of a store. supplies is JSON.
function saveMallSupplies(element, supplies)
	local number = isElement(element) and getElementData(element, "dbid")
	local store = stores[number]
	if not store or store.element ~= element or type(supplies) ~= "string" then
		return false
	end
	store.supplies = supplies
	publish(number)
	return dbExec(getConnection(), "UPDATE `mall_stores` SET `supplies` = ? WHERE `id` = ?", supplies, number)
end

local function isOwner(player, number)
	local character = getElementData(player, "loggedin") == 1 and tonumber(getElementData(player, "dbid"))
	return character and character > 0 and stores[number].owner == character
end

-- Who may do things to a store: its owner, or the leaders of the mall for a store that is theirs.
local function isInCharge(player, number)
	local store = stores[number]
	return isOwner(player, number) or (store.faction > 0 or Mall.STORES[number].boutique) and Mall.isManager(player)
end

-- Exported, for the shops: may this player order stock?
function isInChargeOfMallStore(player, element)
	local number = isElement(element) and getElementData(element, "dbid")
	return stores[number] and stores[number].element == element and isInCharge(player, number) and true or false
end

local function getOnlineOwner(number)
	for _, player in ipairs(getElementsByType("player")) do
		if isOwner(player, number) then
			return player
		end
	end
end

---- The window

local function getOwnerName(number)
	local store = stores[number]
	if store.owner > 0 then
		local name = exports.cache:getCharacterNameFromID(store.owner)
		return name and tostring(name):gsub("_", " ") or "Somebody"
	elseif store.faction > 0 then
		return exports.factions:getFactionName(store.faction) or "The mall"
	end
	return Mall.STORES[number].boutique and "The mall" or ""
end

local function sendList(player)
	local list = {}
	for number, store in ipairs(stores) do
		list[number] = {
			number = number, name = store.name, owner = getOwnerName(number), isClosed = store.isClosed, sign = store.sign, note = store.note,
			isFree = store.owner == 0 and store.faction == 0 and not Mall.STORES[number].boutique,
			isMine = isOwner(player, number) or false,
			isInCharge = isInCharge(player, number) and true or false,
		}
	end
	local faction = Mall.getFaction()
	triggerClientEvent(player, "mall:list", resourceRoot, list, Mall.isManager(player), faction > 0 and (exports.factions:getFactionName(faction) or ("Faction " .. faction)) or false)
end

local function refreshWindows()
	triggerClientEvent("mall:changed", resourceRoot)
end

local function change(number)
	publish(number)
	save(number)
	refreshWindows()
end

local function addClientEvent(name, handler)
	addEvent(name, true)
	addEventHandler(name, resourceRoot, function(number, ...)
		if not client or getElementData(client, "loggedin") ~= 1 then
			return
		end
		number = tonumber(number)
		if number and not stores[number] then
			return
		end
		handler(client, number, ...)
	end)
end

addClientEvent("mall:open", sendList)

---- Selling

local function resetStore(number)
	local store = stores[number]
	removeKeys(number)
	store.owner, store.faction, store.cost, store.sign, store.isClosed = 0, 0, 0, 1, false
	store.name, store.note, store.supplies = Mall.getDefaultName(number), "", "[ [ ] ]"
	change(number)
end

local function dropOffer(player)
	local offer = offers[player]
	if offer then
		if isTimer(offer.timer) then
			killTimer(offer.timer)
		end
		offers[player] = nil
	end
	return offer
end

local function isStoreFree(number)
	local store = stores[number]
	return store.owner == 0 and store.faction == 0 and not Mall.STORES[number].boutique
end

addClientEvent("mall:sell", function(player, number, who, price)
	if not number or not Mall.isManager(player) then
		return
	end
	price = tonumber(price)
	if not isStoreFree(number) then
		return say(player, false, "Store " .. number .. " isn't free.")
	elseif not price or price ~= price or price < 0 or price > Mall.MAX_PRICE then
		return say(player, false, "The price must be a number from 0 to " .. formatMoney(Mall.MAX_PRICE) .. ".")
	elseif price > 0 and not exports.factions:getFactionFromID(Mall.getFaction()) then
		return say(player, false, "The mall has no faction yet that can get the money. A lead admin sets it with /setmallfaction [faction ID].")
	end
	price = math.floor(price)

	local buyer = who == true and player or exports.global:findPlayerByPartialNick(player, tostring(who))
	if not isElement(buyer) then
		return -- findPlayerByPartialNick has told them
	elseif getElementData(buyer, "loggedin") ~= 1 then
		return say(player, false, "This player isn't logged in.")
	end
	if buyer ~= player then
		local x, y, z = getElementPosition(player)
		if getElementDimension(buyer) ~= getElementDimension(player) or getDistanceBetweenPoints3D(x, y, z, getElementPosition(buyer)) > OFFER_DISTANCE then
			return say(player, false, "The buyer must be close to you.")
		end
	end
	if offers[buyer] then
		return say(player, false, "This player already has an offer to answer.")
	end

	offers[buyer] = {
		number = number, price = price, seller = player,
		timer = setTimer(function()
			offers[buyer] = nil
			if isElement(buyer) then
				triggerClientEvent(buyer, "mall:offerEnded", resourceRoot)
			end
			say(player, false, "The offer for store " .. number .. " has run out.")
		end, OFFER_TIME, 1),
	}
	triggerClientEvent(buyer, "mall:offer", resourceRoot, number, price, exports.global:getPlayerName(player), OFFER_TIME)
	if buyer ~= player then
		say(player, true, "You offered store " .. number .. " to " .. exports.global:getPlayerName(buyer) .. " for " .. formatMoney(price) .. ".")
	end
end)

local function pay(buyer, price, isByBank)
	if price == 0 then
		return true
	end
	local team = exports.factions:getFactionFromID(Mall.getFaction())
	if not team then
		return false, "The mall's faction doesn't exist any more."
	end
	if isByBank then
		if not exports.bank:hasBankMoney(buyer, price) or not exports.bank:takeBankMoney(buyer, price) then
			return false, "You don't have " .. formatMoney(price) .. " in the bank."
		end
	elseif not exports.global:takeMoney(buyer, price) then
		return false, "You don't have " .. formatMoney(price) .. " in cash."
	end
	exports.bank:giveBankMoney(team, price)
	exports.bank:addBankTransactionLog(isByBank and getElementData(buyer, "dbid") or 0, -getElementData(team, "id"), price, INCOME, "Sale of a store in the Verona Mall", exports.global:getPlayerName(buyer))
	return true
end

-- answer: "cash", "bank" or anything else for no
addClientEvent("mall:answer", function(player, number, answer)
	local offer = offers[player]
	if not offer or offer.number ~= number then
		return
	end
	dropOffer(player)
	if answer ~= "cash" and answer ~= "bank" then
		if offer.seller ~= player then
			say(offer.seller, false, exports.global:getPlayerName(player) .. " doesn't want store " .. number .. ".")
		end
		return
	elseif not isStoreFree(number) then
		return say(player, false, "Somebody else has bought this store.")
	end
	local isPaid, problem = pay(player, offer.price, answer == "bank")
	if not isPaid then
		say(player, false, problem)
		if offer.seller ~= player then
			say(offer.seller, false, exports.global:getPlayerName(player) .. " couldn't pay for store " .. number .. ".")
		end
		return
	end

	local store = stores[number]
	store.owner, store.faction, store.cost = tonumber(getElementData(player, "dbid")), 0, offer.price
	change(number)
	exports.global:giveItem(player, 5, Mall.getKey(number), { key_name = "Verona Mall, store " .. number })
	say(player, true, "Store " .. number .. " of the Verona Mall is yours. Type /mall for its name, sign, shutter and keys.")
	if offer.seller ~= player then
		say(offer.seller, true, exports.global:getPlayerName(player) .. " has bought store " .. number .. " for " .. formatMoney(offer.price) .. ".")
	end
	log(player, "BOUGHT STORE " .. number .. " FOR " .. offer.price)
end)

-- The mall uses a free store itself. Its shops then earn money for the faction.
addClientEvent("mall:keep", function(player, number)
	if not number or not Mall.isManager(player) or not isStoreFree(number) then
		return
	elseif not exports.factions:getFactionFromID(Mall.getFaction()) then
		return say(player, false, "The mall has no faction yet. A lead admin sets it with /setmallfaction [faction ID].")
	end
	stores[number].faction = Mall.getFaction()
	change(number)
	say(player, true, "Store " .. number .. " now belongs to the mall. The income of its shops goes to the bank of the faction.")
	log(player, "KEPT STORE " .. number)
end)

addClientEvent("mall:takeBack", function(player, number)
	if not number or not Mall.isManager(player) or isStoreFree(number) or Mall.STORES[number].boutique then
		return
	end
	local owner = getOnlineOwner(number)
	resetStore(number)
	say(player, true, "Store " .. number .. " is free again.")
	if owner and owner ~= player then
		say(owner, false, "The mall has taken back store " .. number .. ".")
	end
	log(player, "TOOK BACK STORE " .. number)
end)

addClientEvent("mall:giveBack", function(player, number)
	if not number or not isOwner(player, number) then
		return
	end
	resetStore(number)
	say(player, true, "You gave store " .. number .. " back to the mall.")
	log(player, "GAVE BACK STORE " .. number)
end)

---- What an owner can do

addClientEvent("mall:rename", function(player, number, name, sign, note)
	if not number or not (isInCharge(player, number) or Mall.isManager(player)) then
		return
	end
	local store = stores[number]
	name = clean(name, Mall.NAME_LENGTH)
	store.name = name ~= "" and name or Mall.getDefaultName(number)
	store.sign = Mall.SIGNS[tonumber(sign)] and tonumber(sign) or store.sign
	store.note = clean(note, Mall.NOTE_LENGTH)
	change(number)
	say(player, true, "The sign of store " .. number .. " now says " .. store.name .. ".")
	log(player, "RENAMED STORE " .. number .. " TO " .. store.name)
end)

-- From the window of a shop in this store
addClientEvent("mall:note", function(player, number, note)
	if number and isInCharge(player, number) then
		stores[number].note = clean(note, Mall.NOTE_LENGTH)
		change(number)
	end
end)

local function toggleShutter(player, number)
	if getTickCount() - (lastShutter[number] or -SHUTTER_PAUSE) < SHUTTER_PAUSE then
		return
	end
	lastShutter[number] = getTickCount()
	local store = stores[number]
	store.isClosed = not store.isClosed
	change(number)
	say(player, true, "The shutter of " .. store.name .. " goes " .. (store.isClosed and "down." or "up."))
end

addClientEvent("mall:shutter", function(player, number)
	if number and (isInCharge(player, number) or Mall.isManager(player)) then
		toggleShutter(player, number)
	end
end)

addClientEvent("mall:key", function(player, number)
	if not number or not isInCharge(player, number) then
		return
	elseif exports.global:giveItem(player, 5, Mall.getKey(number), { key_name = "Verona Mall, store " .. number }) then
		say(player, true, "You have a new key for store " .. number .. ". Who has it can stock the shelves and use the shutter.")
	else
		say(player, false, "Your inventory is full.")
	end
end)

-- For everybody with a key: at the store
addCommandHandler("shutter", function(player)
	if getElementData(player, "loggedin") ~= 1 or getElementDimension(player) ~= 0 then
		return
	end
	local x, y, z = getElementPosition(player)
	local number = Mall.getStoreAt(x, y, z, 5)
	if not number or not stores[number] then
		return say(player, false, "You aren't at a store of the Verona Mall.")
	elseif isInCharge(player, number) or Mall.isManager(player) or exports.global:hasItem(player, 5, Mall.getKey(number)) then
		toggleShutter(player, number)
	else
		say(player, false, "You don't have a key for " .. stores[number].name .. ".")
	end
end)

---- The faction

addCommandHandler("setmallfaction", function(player, commandName, faction)
	if getElementData(player, "loggedin") ~= 1 or not (exports.integration:isPlayerLeadAdmin(player) or exports.integration:isPlayerScripter(player)) then
		return
	end
	faction = tonumber(faction)
	if not faction then
		local current = Mall.getFaction()
		outputChatBox("SYNTAX: /" .. commandName .. " [faction ID, 0 = none]", player, 255, 194, 14)
		return outputChatBox("Now: " .. (current > 0 and ((exports.factions:getFactionName(current) or "a faction that doesn't exist") .. " (ID " .. current .. ")") or "none"), player, 255, 194, 14)
	elseif faction ~= 0 and not exports.factions:getFactionFromID(faction) then
		return say(player, false, "There is no faction with the ID " .. faction .. ".")
	end

	local old = Mall.getFaction()
	setData(resourceRoot, "mall:faction", faction)
	dbExec(getConnection(), "INSERT INTO `mall_settings` SET `name` = 'faction', `value` = ? ON DUPLICATE KEY UPDATE `value` = ?", tostring(faction), tostring(faction))
	for number, store in ipairs(stores) do
		if Mall.STORES[number].boutique or old > 0 and store.faction == old then
			store.faction = faction
			publish(number)
			save(number)
		end
	end
	refreshWindows()
	say(player, true, faction == 0 and "The mall has no faction now." or ("The Verona Mall now belongs to " .. exports.factions:getFactionName(faction) .. "."))
	log(player, "FACTION " .. faction)
end)

addEventHandler("onPlayerQuit", root, function()
	dropOffer(source)
	for buyer, offer in pairs(offers) do
		if offer.seller == source then
			dropOffer(buyer)
			triggerClientEvent(buyer, "mall:offerEnded", resourceRoot)
		end
	end
end)
