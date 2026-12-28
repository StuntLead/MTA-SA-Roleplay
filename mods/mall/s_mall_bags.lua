--[[
	The bags of the boutiques: selling them, and who has which one. A bag isn't an item, it belongs to a character and
	can't be lost or stolen. One of them can be carried: everybody sees it and it holds a few kg more.
	The seller of a boutique (an NPC) always sells. Somebody of the mall's faction on duty can offer a bag to a customer
	and gets a commission. The leaders change the prices and bring out limited editions, whose pieces are numbered.
	Characters sell or give their bags to each other.
]]

local MALL_SHARE = 0.4 -- of the price goes to the mall, the rest leaves the game
local COMMISSION = 0.1 -- of the price for the staff, a part of the share
local OFFER_TIME = 60000
local STORE_MARGIN = 2
local TRANSFER, WAGE, INCOME = 2, 3, 13 -- kinds of bank transactions
local METHODS = { cash = true, bank = true, gc = true }
local THANKS = {
	"Thank you! Enjoy your new bag.", "An excellent choice. We hope to see you again soon.", "It suits you. Have a wonderful day!",
}

local say, log, formatMoney, setData = Mall.say, Mall.log, Mall.formatMoney, Mall.setData
local bags = {} -- by ID: { id, owner, firstOwner, bag, look, edition, piece, price, date, isCarried }
local editions = {} -- by ID: { id, bag, look, name, price, amount, sold, isClosed }
local prices = {} -- by number of the bag, for those with another price than in real life
local lastBag, lastEdition = 0, 0
local carried = {} -- by player: the ID of their bag
local offers = {} -- by customer: { seller, ware or bag, price, timer }
local sellers = {} -- by store: the NPC
local isLoaded = false

local function getCharacter(player)
	return getElementData(player, "loggedin") == 1 and tonumber(getElementData(player, "dbid")) or 0
end

local function getName(player)
	return exports.global:getPlayerName(player)
end

---- What is for sale

local function isOnSale(edition)
	return not edition.isClosed and edition.sold < edition.amount
end

local function publishCatalog()
	local list = {}
	for id = 1, lastEdition do
		if editions[id] and isOnSale(editions[id]) then
			table.insert(list, editions[id])
		end
	end
	setData(resourceRoot, "mall:bags", { prices = prices, editions = list })
end

-- What a customer wants: { bag, look, edition, price, title }, or nothing and why not
local function getWare(number, look, editionID)
	local edition = editionID and editions[editionID]
	if editionID and not (edition and isOnSale(edition)) then
		return nil, "This limited edition is sold out."
	elseif edition then
		return { bag = edition.bag, look = edition.look, edition = edition, price = edition.price, title = Mall.BAGS[edition.bag].name .. ", " .. edition.name }
	end
	local bag = Mall.BAGS[number]
	if bag and bag.looks[look] then
		return { bag = number, look = look, price = prices[number] or bag.price, title = bag.name .. ", " .. bag.looks[look][1] }
	end
	return nil, "This bag doesn't exist."
end

---- The bags of a character

local function describe(bag)
	local edition = editions[bag.edition]
	return {
		id = bag.id, bag = bag.bag, look = bag.look, firstOwner = bag.firstOwner, date = bag.date, isCarried = bag.isCarried,
		edition = edition and edition.name, piece = edition and bag.piece, amount = edition and edition.amount,
	}
end

local function getBagsOf(character)
	local list = {}
	for _, bag in pairs(bags) do
		if bag.owner == character then
			table.insert(list, bag)
		end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

local function saveBag(bag)
	dbExec(Mall.getConnection(), "UPDATE `mall_bags` SET `owner` = ?, `carried` = ? WHERE `id` = ?", bag.owner, bag.isCarried and 1 or 0, bag.id)
end

local function showCarried(player, bag)
	carried[player] = bag and bag.id or nil
	setData(player, "mall:bag", bag and describe(bag) or false)
	setData(player, "mall:bag:space", bag and Mall.BAGS[bag.bag].space or 0)
end

-- The bag somebody carries holds a part of their things: without it these must still fit.
local function canCarry(player, bag)
	local old = bags[carried[player]]
	local change = (bag and Mall.BAGS[bag.bag].space or 0) - (old and Mall.BAGS[old.bag].space or 0)
	local items = exports["item-system"]
	return change >= 0 or items:getCarriedWeight(player) <= items:getMaxWeight(player) + change
end

local function setCarried(player, bag)
	local old = bags[carried[player]]
	if old == bag then
		return
	end
	if old then
		old.isCarried = false
		saveBag(old)
	end
	if bag then
		bag.isCarried = true
		saveBag(bag)
	end
	showCarried(player, bag)
end

local function sendBags(player)
	local list = {}
	for index, bag in ipairs(getBagsOf(getCharacter(player))) do
		list[index] = describe(bag)
	end
	triggerClientEvent(player, "mall:bag:list", resourceRoot, list)
end

local function refreshBags(player)
	if isElement(player) then
		triggerClientEvent(player, "mall:bag:changed", resourceRoot)
	end
end

local function restoreCarried(player)
	local character = getCharacter(player)
	if not isLoaded or character == 0 then
		return
	end
	for _, bag in pairs(bags) do
		if bag.owner == character and bag.isCarried then
			return showCarried(player, bag)
		end
	end
	showCarried(player, nil)
end

---- Start

local function load()
	local connection = Mall.getConnection()
	if not connection then
		return
	end
	dbExec(connection, "CREATE TABLE IF NOT EXISTS `mall_bags` (`id` INT NOT NULL PRIMARY KEY, `owner` INT NOT NULL, `first_owner` VARCHAR(60) NOT NULL DEFAULT '', "
		.. "`bag` VARCHAR(20) NOT NULL, `look` INT NOT NULL, `edition` INT NOT NULL DEFAULT 0, `piece` INT NOT NULL DEFAULT 0, "
		.. "`price` INT NOT NULL DEFAULT 0, `bought` INT NOT NULL DEFAULT 0, `carried` TINYINT(1) NOT NULL DEFAULT 0)")
	dbExec(connection, "CREATE TABLE IF NOT EXISTS `mall_editions` (`id` INT NOT NULL PRIMARY KEY, `bag` VARCHAR(20) NOT NULL, `look` INT NOT NULL, "
		.. "`name` VARCHAR(60) NOT NULL DEFAULT '', `price` INT NOT NULL, `amount` INT NOT NULL, `sold` INT NOT NULL DEFAULT 0, `closed` TINYINT(1) NOT NULL DEFAULT 0)")
	local numbers = {}
	for number, bag in ipairs(Mall.BAGS) do
		numbers[bag.key] = number
	end
	local function query(text, handler)
		dbQuery(function(result)
			local rows = dbPoll(result, 0)
			if rows then
				handler(rows)
			else
				outputDebugString("[Verona Mall] The bags couldn't be loaded from the database.", 1)
			end
		end, Mall.getConnection(), text)
	end

	query("SELECT * FROM `mall_settings`", function(settings)
		for _, row in ipairs(settings) do
			local number = numbers[tostring(row.name):match("^price:(.+)$")]
			if number then
				prices[number] = tonumber(row.value)
			end
		end
		query("SELECT * FROM `mall_editions`", function(editionRows)
			for _, row in ipairs(editionRows) do
				local id, number, look = tonumber(row.id), numbers[row.bag], tonumber(row.look)
				lastEdition = math.max(lastEdition, id)
				if number and Mall.getLook(number, look) then
					editions[id] = {
						id = id, bag = number, look = look, name = row.name, price = tonumber(row.price), amount = tonumber(row.amount),
						sold = tonumber(row.sold), isClosed = tonumber(row.closed) == 1,
					}
				end
			end
			query("SELECT * FROM `mall_bags`", function(bagRows)
				for _, row in ipairs(bagRows) do
					local id, number, look = tonumber(row.id), numbers[row.bag], tonumber(row.look)
					lastBag = math.max(lastBag, id)
					if number and Mall.getLook(number, look) then
						bags[id] = {
							id = id, owner = tonumber(row.owner), firstOwner = row.first_owner, bag = number, look = look, edition = tonumber(row.edition),
							piece = tonumber(row.piece), price = tonumber(row.price), date = tonumber(row.bought), isCarried = tonumber(row.carried) == 1,
						}
					end
				end
				isLoaded = true
				publishCatalog()
				for _, player in ipairs(getElementsByType("player")) do
					restoreCarried(player)
				end
			end)
		end)
	end)
end

addEventHandler("onResourceStart", resourceRoot, function()
	for store, boutique in pairs(Mall.BOUTIQUES) do
		local name, skin, x, y, z, rotation = unpack(boutique.seller)
		local ped = createPed(skin, x, y, z, rotation)
		setElementFrozen(ped, true)
		setElementData(ped, "name", name)
		setElementData(ped, "talk", 0)
		setElementData(ped, "mall:seller", store)
		sellers[store] = ped
	end
	load()
end)

addEventHandler("onCharacterLogin", root, function()
	restoreCarried(source)
end)

addEvent("accounts:characters:change", true)
addEventHandler("accounts:characters:change", root, function()
	if client then
		showCarried(client, nil)
	end
end)

---- Buying

local function isInStore(player, store)
	local x, y, z = getElementPosition(player)
	return getElementDimension(player) == 0 and getElementInterior(player) == 0 and Mall.getStoreAt(x, y, z, STORE_MARGIN) == store
end

local function isClosed(store)
	local status = getElementData(Mall.getElement(store), "status")
	return status and status.locked == true
end

-- Why this player can't get another bag, or nothing
local function getProblem(player)
	if not isLoaded then
		return "The boutiques aren't open yet. Try it again in a minute."
	elseif #getBagsOf(getCharacter(player)) >= Mall.MAX_BAGS then
		return "You already have " .. Mall.MAX_BAGS .. " bags."
	end
end

-- Premium Cars uses the next ones too. Returns true, or false and why not
function Mall.takeCredits(player, cost, title)
	local credits = tonumber(getElementData(player, "credits")) or 0
	if credits < cost or not exports.donators:takeGC(player, cost) then
		return false, ("You need %d GCs for that, but you have %d."):format(cost, credits)
	end
	exports.donators:addPurchaseHistory(player, title, -cost)
	credits = exports.global:formatMoney(tonumber(getElementData(player, "credits")) or 0)
	exports.hud:sendTopRightNotification(player, { { "Personal finance update" }, { "" }, { ("   - GCs: %s (-%d)"):format(credits, cost) } })
	return true
end

function Mall.takePayment(player, price, method, title)
	if method == "gc" then
		return Mall.takeCredits(player, Mall.getPriceInGC(price), title)
	elseif method == "bank" then
		if not exports.bank:hasBankMoney(player, price) or not exports.bank:takeBankMoney(player, price) then
			return false, "You don't have " .. formatMoney(price) .. " in the bank."
		end
	elseif not exports.global:takeMoney(player, price) then
		return false, "You don't have " .. formatMoney(price) .. " in cash."
	end
	return true
end

-- share and commission: parts of the price, the commission comes out of the share
function Mall.payMall(price, title, staff, share, commission)
	share = math.floor(price * share)
	local faction = Mall.getFaction()
	local team = exports.factions:getFactionFromID(faction)
	if staff then
		commission = math.floor(price * commission)
		share = share - commission
		if exports.bank:giveBankMoney(staff, commission) then
			exports.bank:addBankTransactionLog(-faction, getElementData(staff, "dbid"), commission, WAGE, "Commission, Verona Mall", title)
			say(staff, true, "You sold a " .. title .. ". Your commission: " .. formatMoney(commission) .. ", it's in your bank account.")
		end
	end
	if team and share > 0 then
		exports.bank:giveBankMoney(team, share)
		exports.bank:addBankTransactionLog(nil, -faction, share, INCOME, "Sale in the Verona Mall", title)
	end
end

-- Gives a new bag to a customer who has paid for it.
local function createBag(player, ware)
	lastBag = lastBag + 1
	local bag = {
		id = lastBag, owner = getCharacter(player), firstOwner = getName(player), bag = ware.bag, look = ware.look, edition = 0, piece = 0,
		price = ware.price, date = getRealTime().timestamp, isCarried = false,
	}
	local edition = ware.edition
	if edition then
		edition.sold = edition.sold + 1
		bag.edition, bag.piece = edition.id, edition.sold
		dbExec(Mall.getConnection(), "UPDATE `mall_editions` SET `sold` = ? WHERE `id` = ?", edition.sold, edition.id)
	end
	bags[bag.id] = bag
	dbExec(Mall.getConnection(), "INSERT INTO `mall_bags` SET `id` = ?, `owner` = ?, `first_owner` = ?, `bag` = ?, `look` = ?, `edition` = ?, `piece` = ?, `price` = ?, `bought` = ?",
		bag.id, bag.owner, bag.firstOwner, Mall.BAGS[bag.bag].key, bag.look, bag.edition, bag.piece, bag.price, bag.date)
	if edition then
		publishCatalog()
	end
	return bag
end

-- staff: who sold it, or nothing for the NPC. Returns true, or false and why not
local function sell(player, ware, method, staff)
	local problem = getProblem(player)
	if problem then
		return false, problem
	end
	local isPaid, reason = Mall.takePayment(player, ware.price, method, ware.title)
	if not isPaid then
		return false, reason
	end
	Mall.payMall(ware.price, ware.title, staff, MALL_SHARE, COMMISSION)
	if method == "bank" then
		exports.bank:addBankTransactionLog(getElementData(player, "dbid"), nil, ware.price, TRANSFER, "Verona Mall", ware.title)
	end
	local bag = createBag(player, ware)
	local title = Mall.getBagTitle(describe(bag))
	local isInHand = not carried[player]
	if isInHand then
		setCarried(player, bag)
	end
	say(player, true, title .. " is yours. " .. (isInHand and "You carry it now." or "It's with your other bags.") .. " Type /bags to change that.")
	log(player, ("BOUGHT BAG %d (%s) FOR %d BY %s%s"):format(bag.id, title, ware.price, method, staff and ", SOLD BY " .. getName(staff) or ""))
	refreshBags(player)
	return true, title
end

local function addClientEvent(name, handler)
	addEvent(name, true)
	addEventHandler(name, resourceRoot, function(...)
		if client and getCharacter(client) > 0 then
			handler(client, ...)
		end
	end)
end

-- From the NPC. price: what the customer has seen
addClientEvent("mall:bag:buy", function(player, number, look, editionID, method, price)
	local ware, problem = getWare(number, look, editionID)
	if ware and not METHODS[method] then
		return
	elseif ware and not isInStore(player, Mall.BAGS[ware.bag].store) then
		ware, problem = nil, "You aren't in the boutique."
	elseif ware and isClosed(Mall.BAGS[ware.bag].store) then
		ware, problem = nil, "The boutique is closed."
	elseif ware and ware.price ~= price then
		ware, problem = nil, "The price has just changed to " .. formatMoney(ware.price) .. "."
	end
	local isSold, message = false, problem
	if ware then
		isSold, message = sell(player, ware, method)
	end
	if isSold then
		exports["chat-system"]:localIC(sellers[Mall.BAGS[ware.bag].store], THANKS[math.random(#THANKS)], 1)
	end
	triggerClientEvent(player, "mall:bag:result", resourceRoot, isSold, message)
end)

---- Offers: from the staff to a customer, and between two characters

local function dropOffer(customer)
	local offer = offers[customer]
	if offer then
		if isTimer(offer.timer) then
			killTimer(offer.timer)
		end
		offers[customer] = nil
	end
	return offer
end

local function areTogether(player, other)
	local x, y, z = getElementPosition(player)
	return isElement(other) and getElementDimension(player) == getElementDimension(other) and getElementInterior(player) == getElementInterior(other)
		and getDistanceBetweenPoints3D(x, y, z, getElementPosition(other)) <= Mall.SELL_DISTANCE
end

-- Returns the player who gets an offer, or nothing after telling the seller why not
function Mall.findCustomer(player, name)
	local customer = exports.global:findPlayerByPartialNick(player, tostring(name))
	if not isElement(customer) then
		return -- findPlayerByPartialNick has told them
	elseif customer == player then
		say(player, false, "You can't sell it to yourself.")
	elseif getCharacter(customer) == 0 or not areTogether(player, customer) then
		say(player, false, "This player must be close to you.")
	elseif offers[customer] then
		say(player, false, "This player already has an offer to answer.")
	else
		return customer
	end
end

-- shown: what the customer sees, as from describe()
local function makeOffer(player, customer, offer, shown)
	offer.seller = player
	offer.timer = setTimer(function()
		offers[customer] = nil
		if isElement(customer) then
			triggerClientEvent(customer, "mall:bag:offerEnded", resourceRoot)
		end
		say(player, false, "Your offer has run out.")
	end, OFFER_TIME, 1)
	offers[customer] = offer
	triggerClientEvent(customer, "mall:bag:offer", resourceRoot, getName(player), shown, offer.price, offer.ware ~= nil, OFFER_TIME)
	say(player, true, "You offered it to " .. getName(customer) .. (offer.price > 0 and " for " .. formatMoney(offer.price) or " as a gift") .. ".")
end

addClientEvent("mall:bag:offerWare", function(player, number, look, editionID, name)
	local ware, problem = getWare(number, look, editionID)
	if not ware then
		return say(player, false, problem)
	elseif not Mall.isStaffOnDuty(player) or not isInStore(player, Mall.BAGS[ware.bag].store) then
		return say(player, false, "Only the staff of the mall can do this: on duty, and in the boutique.")
	end
	local customer = Mall.findCustomer(player, name)
	if customer then
		local edition = ware.edition
		makeOffer(player, customer, { ware = ware, price = ware.price }, {
			bag = ware.bag, look = ware.look, edition = edition and edition.name, piece = edition and edition.sold + 1, amount = edition and edition.amount,
		})
	end
end)

-- price: 0 = a gift
addClientEvent("mall:bag:offerOwn", function(player, id, name, price)
	local bag = bags[id]
	if not bag or bag.owner ~= getCharacter(player) then
		return
	elseif type(price) ~= "number" or price ~= math.floor(price) or price < 0 or price > Mall.MAX_BAG_PRICE then
		return say(player, false, "The price must be a number from 0 to " .. formatMoney(Mall.MAX_BAG_PRICE) .. ".")
	end
	local customer = Mall.findCustomer(player, name)
	if customer then
		makeOffer(player, customer, { bag = bag, price = price }, describe(bag))
	end
end)

-- Returns true, or false and why not. The second reason is for the seller, if it's another one.
local function handOver(seller, customer, bag, price, method)
	if bag.owner ~= getCharacter(seller) then
		return false, "This bag isn't for sale any more."
	elseif carried[seller] == bag.id and not canCarry(seller, nil) then
		return false, "The other one has to empty the bag first.", "You carry too much to give this bag away. Drop something first."
	end
	local problem = getProblem(customer)
	if problem then
		return false, problem
	end
	local title = Mall.getBagTitle(describe(bag))
	if price > 0 then
		local isPaid, reason = Mall.takePayment(customer, price, method, title)
		if not isPaid then
			return false, reason
		elseif method == "bank" then
			exports.bank:giveBankMoney(seller, price)
			exports.bank:addBankTransactionLog(getElementData(customer, "dbid"), getElementData(seller, "dbid"), price, TRANSFER, "Bag", title)
		else
			exports.global:giveMoney(seller, price)
		end
	end
	if carried[seller] == bag.id then
		setCarried(seller, nil)
	end
	bag.owner = getCharacter(customer)
	saveBag(bag)
	if not carried[customer] then
		setCarried(customer, bag)
	end
	say(customer, true, title .. " is yours. Type /bags to see it.")
	say(seller, true, getName(customer) .. " now has your " .. title .. (price > 0 and ", and you have " .. formatMoney(price) .. (method == "bank" and " in the bank." or " in cash.") or "."))
	log(seller, ("GAVE BAG %d (%s) TO %s FOR %d"):format(bag.id, title, getName(customer), price))
	refreshBags(customer)
	refreshBags(seller)
	return true
end

-- answer: "cash", "bank", "gc" (only for the staff's offers) or anything else for no
addClientEvent("mall:bag:answer", function(player, answer)
	local offer = dropOffer(player)
	if not offer then
		return
	elseif not METHODS[answer] or answer == "gc" and not offer.ware then
		return say(offer.seller, false, getName(player) .. " doesn't want the bag.")
	elseif not isElement(offer.seller) or getCharacter(offer.seller) == 0 or not areTogether(player, offer.seller) then
		say(offer.seller, false, getName(player) .. " is too far away.")
		return say(player, false, "The seller is too far away.")
	end
	local isSold, problem, sellersProblem
	if offer.ware then
		local ware, reason = getWare(offer.ware.bag, offer.ware.look, offer.ware.edition and offer.ware.edition.id)
		isSold, problem = false, reason
		if ware and not Mall.isStaffOnDuty(offer.seller) then
			problem = "The seller isn't on duty any more."
		elseif ware then
			ware.price = offer.price
			isSold, problem = sell(player, ware, answer, offer.seller)
		end
	else
		isSold, problem, sellersProblem = handOver(offer.seller, player, offer.bag, offer.price, answer)
	end
	if not isSold then
		say(player, false, problem)
		say(offer.seller, false, sellersProblem or getName(player) .. " couldn't get the bag.")
	end
end)

addEventHandler("onPlayerQuit", root, function()
	carried[source] = nil
	dropOffer(source)
	for customer, offer in pairs(offers) do
		if offer.seller == source then
			dropOffer(customer)
			triggerClientEvent(customer, "mall:bag:offerEnded", resourceRoot)
		end
	end
end)

---- /bags

addClientEvent("mall:bag:open", sendBags)

-- id: false = put it away
addClientEvent("mall:bag:carry", function(player, id)
	local bag = id and bags[id]
	if id and not (bag and bag.owner == getCharacter(player)) or not isLoaded then
		return
	elseif not canCarry(player, bag or nil) then
		return say(player, false, "Your things don't fit without this bag. Drop something first.")
	end
	setCarried(player, bag or nil)
	sendBags(player)
end)

---- /mallbags, for the leaders

local function sendManagement(player)
	local sales = {}
	for number in ipairs(Mall.BAGS) do
		sales[number] = { sold = 0, turnover = 0 }
	end
	for _, bag in pairs(bags) do
		sales[bag.bag].sold = sales[bag.bag].sold + 1
		sales[bag.bag].turnover = sales[bag.bag].turnover + bag.price
	end
	local list = {}
	for id = 1, lastEdition do
		if editions[id] then
			table.insert(list, editions[id])
		end
	end
	triggerClientEvent(player, "mall:bag:management", resourceRoot, prices, list, sales)
end

local function addManagerEvent(name, handler)
	addClientEvent(name, function(player, ...)
		if not Mall.isManager(player) then
			return say(player, false, "Only the leaders of the mall can do this.")
		elseif isLoaded then
			handler(player, ...)
		end
	end)
end

local function isPrice(price)
	return type(price) == "number" and price == math.floor(price) and price >= Mall.MIN_BAG_PRICE and price <= Mall.MAX_BAG_PRICE
end

local function sayPrices(player)
	say(player, false, ("The price must be a number from %s to %s."):format(formatMoney(Mall.MIN_BAG_PRICE), formatMoney(Mall.MAX_BAG_PRICE)))
end

addManagerEvent("mall:bag:manage", sendManagement)

addManagerEvent("mall:bag:price", function(player, number, price)
	local bag = Mall.BAGS[number]
	if not bag then
		return
	elseif not isPrice(price) then
		return sayPrices(player)
	end
	prices[number] = price
	dbExec(Mall.getConnection(), "INSERT INTO `mall_settings` SET `name` = ?, `value` = ? ON DUPLICATE KEY UPDATE `value` = ?", "price:" .. bag.key, tostring(price), tostring(price))
	publishCatalog()
	sendManagement(player)
	say(player, true, "The " .. bag.name .. " now costs " .. formatMoney(price) .. " or " .. Mall.getPriceInGC(price) .. " GCs.")
	log(player, "PRICE OF " .. bag.name .. ": " .. price)
end)

addManagerEvent("mall:bag:newEdition", function(player, number, look, name, price, amount)
	local bag = Mall.BAGS[number]
	if not bag or type(look) ~= "number" or not Mall.getLook(number, look) then
		return
	end
	name = Mall.clean(name, Mall.EDITION_NAME_LENGTH)
	local count = 0
	for _, edition in pairs(editions) do
		count = count + (edition.bag == number and isOnSale(edition) and 1 or 0)
	end
	if name == "" then
		return say(player, false, "The limited edition needs a name.")
	elseif not isPrice(price) then
		return sayPrices(player)
	elseif type(amount) ~= "number" or amount ~= math.floor(amount) or amount < 1 or amount > Mall.MAX_PIECES then
		return say(player, false, "There can be 1 to " .. Mall.MAX_PIECES .. " pieces.")
	elseif count >= Mall.MAX_EDITIONS then
		return say(player, false, "There are already " .. Mall.MAX_EDITIONS .. " limited editions of this bag on sale.")
	end
	lastEdition = lastEdition + 1
	editions[lastEdition] = { id = lastEdition, bag = number, look = look, name = name, price = price, amount = amount, sold = 0, isClosed = false }
	dbExec(Mall.getConnection(), "INSERT INTO `mall_editions` SET `id` = ?, `bag` = ?, `look` = ?, `name` = ?, `price` = ?, `amount` = ?",
		lastEdition, bag.key, look, name, price, amount)
	publishCatalog()
	sendManagement(player)
	say(player, true, ("%s, %s is on sale: %d pieces for %s each."):format(bag.name, name, amount, formatMoney(price)))
	log(player, ("NEW EDITION %d: %s, %s, %d PIECES FOR %d"):format(lastEdition, bag.name, name, amount, price))
end)

-- It never comes back, so what is sold becomes rarer.
addManagerEvent("mall:bag:endEdition", function(player, id)
	local edition = editions[id]
	if not edition or not isOnSale(edition) then
		return
	end
	edition.isClosed = true
	dbExec(Mall.getConnection(), "UPDATE `mall_editions` SET `closed` = 1 WHERE `id` = ?", id)
	publishCatalog()
	sendManagement(player)
	say(player, true, edition.name .. " isn't for sale any more. " .. edition.sold .. " of " .. edition.amount .. " were sold.")
	log(player, "ENDED EDITION " .. id)
end)
