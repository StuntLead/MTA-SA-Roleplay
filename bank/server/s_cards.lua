--[[
	Bank cards and the ATMs that read them. A card is an item with the value "number;character;kind". What counts is the table
	atm_cards: a card whose number is not in there any more doesn't work.
]]

local NORMAL, GOLD, BLACK = 1, 2, Bank.BLACK
local MAX_TRIES = 3
local LIMIT_TIME = Bank.LIMIT_HOURS * 60 * 60 * 1000
local ATM_LIMIT_TIME = 2 * 60 * 1000 -- an ATM has its own limit for each player
local WEALTH_DELAY = 2000

local tries = {} -- [number] = how often a wrong PIN was typed
local used = {} -- [number, or player and ATM] = { { tick, amount }, ... }

---- The item

local function readItem(value)
	local number, owner, kind = tostring(value):match("^([^;]*);([^;]*);?([^;]*)")
	return { number = number, owner = tonumber(owner), kind = tonumber(kind) or NORMAL, value = value }
end

-- For other resources: the name of the owner, the number, the ID of the character and the kind
function getCardInfo(item)
	if not item or not item[2] then
		return "?", "?", false
	end
	local card = readItem(item[2])
	return exports.cache:getCharacterNameFromID(card.owner), card.number or "?", card.owner or false, card.kind
end

local function getCardItems(element)
	local cards = {}
	for slot, item in ipairs(exports["item-system"]:getItems(element) or {}) do
		if tonumber(item[1]) == Bank.CARD_ITEM then
			local card = readItem(item[2])
			card.slot = slot
			table.insert(cards, card)
		end
	end
	return cards
end

local function describe(card)
	return card and { number = card.number, kind = Bank.CARDS[card.kind] and card.kind or NORMAL, name = Bank.getName(card.owner) or "Unknown" } or false
end

function Bank.getInsertedCard(atm)
	return describe(getCardItems(atm)[1])
end

function Bank.getPocketCards(player)
	local cards = {}
	for index, card in ipairs(getCardItems(player)) do
		cards[index] = describe(card)
	end
	return cards
end

-- Changes the look of a card that its owner carries, or takes it away.
local function changeItem(player, number, kind)
	for _, card in ipairs(getCardItems(player)) do
		if card.number == number then
			if kind then
				exports["item-system"]:updateItemValue(player, card.slot, ("%s;%d;%d"):format(card.number, card.owner, kind))
			else
				exports["item-system"]:takeItem(player, Bank.CARD_ITEM, card.value)
			end
			return
		end
	end
end

---- The card of a character

local function readRow(row)
	return row and { id = tonumber(row.card_id), number = row.card_number, owner = tonumber(row.card_owner), kind = tonumber(row.limit_type) or NORMAL, isLocked = tonumber(row.card_locked) == 1, pin = tostring(row.card_pin) }
end

-- The black card is only for the rich. With less money it turns into a gold one.
local function checkWealth(card)
	if card and card.kind == BLACK and Bank.getWealth(card.owner) < Bank.WEALTH then
		Bank.query("UPDATE `atm_cards` SET `limit_type` = ? WHERE `card_id` = ?", GOLD, card.id)
		card.kind = GOLD
		local owner = Bank.getHolder(card.owner)
		if owner then
			changeItem(owner, card.number, GOLD)
			Bank.tell(owner, "You have less than " .. Bank.format(Bank.WEALTH) .. " in the bank. Your black card is a gold card now.")
		end
	end
	return card
end

local function loadCard(column, value)
	local rows = Bank.query("SELECT * FROM `atm_cards` WHERE `" .. column .. "` = ? AND `card_type` = 1 ORDER BY `card_id` DESC LIMIT 1", value)
	return checkWealth(readRow(rows and rows[1]))
end

-- What the windows show about a card. The PIN stays here.
local function getView(card)
	return card and { number = card.number, kind = card.kind, isLocked = card.isLocked, left = Bank.getLeft(card), isDefaultPin = card.pin == "0000" } or nil
end

function Bank.getCard(character)
	return getView(loadCard("card_owner", character))
end

local function isPin(pin)
	return type(pin) == "string" and pin:match("^%d%d%d%d$") ~= nil
end

local function createNumber()
	while true do
		local parts = {}
		for index = 1, 4 do
			parts[index] = math.random(1000, 9999)
		end
		local number = table.concat(parts, " ")
		local rows = Bank.query("SELECT `card_id` FROM `atm_cards` WHERE `card_number` = ?", number)
		if not rows then
			return
		elseif #rows == 0 then
			return number
		end
	end
end

-- A new card, also instead of the old one. The old number doesn't work any more then.
Bank.onMoney("card.new", { "counter" }, function(player, data)
	local character = tonumber(getElementData(player, "dbid"))
	local kind = tonumber(data.kind)
	local product, old = Bank.CARDS[kind or 0], loadCard("card_owner", character)
	if not product then
		return nil, "Choose a card."
	elseif not isPin(data.pin) then
		return nil, "The PIN needs 4 digits."
	elseif data.pin == "0000" then
		return nil, "0000 is too easy. Choose another PIN."
	elseif kind == BLACK and Bank.getWealth(character) < Bank.WEALTH then
		return nil, "The black card needs " .. Bank.format(Bank.WEALTH) .. " in the bank."
	elseif not exports.global:hasSpaceForItem(player, Bank.CARD_ITEM, 1) then
		return nil, "Your inventory is full."
	end
	local price = old and old.kind == kind and Bank.COPY_PRICE or product.price
	local number = createNumber()
	if not number or not isElement(player) then
		return nil, "The bank couldn't make the card."
	end
	local isPaid = Bank.change(character, -price)
	if not isPaid and not exports.global:takeMoney(player, price) then
		return nil, "The card costs " .. Bank.format(price) .. "."
	end
	Bank.query("DELETE FROM `atm_cards` WHERE `card_owner` = ? AND `card_type` = 1", character)
	local _, _, id = Bank.query("INSERT INTO `atm_cards` (`card_owner`, `card_number`, `limit_type`, `card_pin`) VALUES (?, ?, ?, ?)", character, number, kind, data.pin)
	if not id then
		if isPaid then
			Bank.change(character, price)
		else
			exports.global:giveMoney(player, price)
		end
		return nil, "The bank couldn't make the card. You have your money back."
	end
	Bank.earn(isPaid and character or nil, price, "Bank card")
	if isElement(player) then
		if old then
			changeItem(player, old.number)
		end
		exports["item-system"]:giveItem(player, Bank.CARD_ITEM, ("%s;%d;%d"):format(number, character, kind))
		triggerEvent("sendAme", player, "gets a new " .. product.name:lower() .. " bank card.")
	end
	return { card = Bank.getCard(character), balance = Bank.getBalance(character) }
end)

-- Everywhere, so that a lost card can be locked on the phone at once
Bank.on("card.lock", { "counter", "online" }, function(player, data)
	local character = tonumber(getElementData(player, "dbid"))
	Bank.query("UPDATE `atm_cards` SET `card_locked` = ? WHERE `card_owner` = ? AND `card_type` = 1", data.isLocked and 1 or 0, character)
	return { card = Bank.getCard(character) }
end)

Bank.on("card.cancel", { "counter" }, function(player)
	local character = tonumber(getElementData(player, "dbid"))
	local card = loadCard("card_owner", character)
	if card then
		Bank.query("DELETE FROM `atm_cards` WHERE `card_owner` = ? AND `card_type` = 1", character)
		changeItem(player, card.number)
	end
	return { card = false }
end)

Bank.on("card.pin", { "counter", "atm" }, function(player, data, _, session)
	if not isPin(data.pin) then
		return nil, "The PIN needs 4 digits."
	elseif data.pin == "0000" then
		return nil, "0000 is too easy. Choose another PIN."
	end
	local isATM = session.place == "atm"
	local column, value = isATM and "card_number" or "card_owner", isATM and session.card.number or tonumber(getElementData(player, "dbid"))
	if not Bank.query("UPDATE `atm_cards` SET `card_pin` = ? WHERE `" .. column .. "` = ? AND `card_type` = 1", data.pin, value) then
		return nil, "The bank couldn't save the PIN."
	end
	return { card = getView(loadCard(column, value)) }
end)

---- Limits

local function getUsed(key, time)
	local sum, now, rest = 0, getTickCount(), {}
	for _, entry in ipairs(used[key] or {}) do
		if now - entry[1] < time then
			sum = sum + entry[2]
			table.insert(rest, entry)
		end
	end
	used[key] = #rest > 0 and rest or nil
	return sum
end

local function addUsed(key, amount)
	used[key] = used[key] or {}
	table.insert(used[key], { getTickCount(), amount })
end

-- How much a card can still move at ATMs, or nothing when it has no limit
function Bank.getLeft(card)
	local limit = Bank.CARDS[card.kind] and Bank.CARDS[card.kind].limit or Bank.CARDS[NORMAL].limit
	return limit > 0 and math.max(0, limit - getUsed(card.number, LIMIT_TIME)) or nil
end

local function getATMKey(player, session)
	return tostring(getElementData(player, "dbid")) .. "@" .. tostring(getElementData(session.atm, "dbid"))
end

local function getATMLeft(player, session)
	local limit = tonumber(getElementData(session.atm, "limit")) or 0
	return limit > 0 and math.max(0, limit - getUsed(getATMKey(player, session), ATM_LIMIT_TIME)) or nil
end

-- Returns what is wrong, or nothing. The card is read again, because it can be locked since it was put in.
function Bank.checkLimits(player, session, amount)
	local inserted, card = getCardItems(session.atm)[1], loadCard("card_number", session.card.number)
	if not isElement(player) or not inserted or inserted.number ~= session.card.number or not card or card.isLocked then
		session.isOpen = false
		return "This card doesn't work any more."
	end
	session.card = card
	local left, atmLeft = Bank.getLeft(card), getATMLeft(player, session)
	if left and amount > left then
		return ("The limit of this card is %s in %d hours. %s is left."):format(Bank.format(Bank.CARDS[card.kind].limit), Bank.LIMIT_HOURS, Bank.format(left))
	elseif atmLeft and amount > atmLeft then
		return ("This ATM gives %s now. Wait two minutes or go to the bank."):format(Bank.format(atmLeft))
	end
end

function Bank.useLimits(player, session, amount)
	addUsed(session.card.number, amount)
	if isElement(player) then
		addUsed(getATMKey(player, session), amount)
	end
end

---- ATMs

function Bank.getATMName(atm)
	return "ATM in " .. exports.global:getElementZoneName(atm)
end

-- Gives the card in the ATM to the player. The one of their own other character is destroyed.
function Bank.ejectCard(player, atm)
	local card = getCardItems(atm)[1]
	if not card then
		return
	end
	Bank.start(function()
		local isOwn = card.owner and Bank.isOwnOtherCharacter(player, card.owner)
		if not isElement(player) or not isElement(atm) then
			return
		elseif isOwn then
			exports["item-system"]:takeItem(atm, Bank.CARD_ITEM, card.value)
			Bank.tell(player, "This card belongs to your other character. The ATM keeps it.")
		elseif not exports.global:hasSpaceForItem(player, Bank.CARD_ITEM, 1) then
			Bank.tell(player, "Your inventory is full. The card stays in the ATM.")
		elseif exports["item-system"]:takeItem(atm, Bank.CARD_ITEM, card.value) then
			exports["item-system"]:giveItem(player, Bank.CARD_ITEM, card.value)
			triggerEvent("sendAme", player, "takes a bank card out of the ATM.")
			playAtmInsert(atm)
		end
	end)
end

-- The ATM keeps the card and locks it.
function Bank.swallowCard(atm, number)
	exports["item-system"]:clearItems(atm)
	Bank.query("UPDATE `atm_cards` SET `card_locked` = 1 WHERE `card_number` = ?", number)
	playAtmError(atm)
end

Bank.on("atm.insert", { "atm" }, function(player, data, _, session)
	if getCardItems(session.atm)[1] then
		return Bank.getInsertedCard(session.atm)
	end
	for _, card in ipairs(getCardItems(player)) do
		if card.number == data.number and exports["item-system"]:takeItem(player, Bank.CARD_ITEM, card.value) then
			exports["item-system"]:giveItem(session.atm, Bank.CARD_ITEM, card.value)
			triggerEvent("sendAme", player, "puts a bank card into the ATM.")
			playAtmInsert(session.atm)
			return describe(card)
		end
	end
	return nil, "You don't have this card any more."
end)

Bank.onMoney("atm.pin", { "atm" }, function(player, data, _, session)
	local item = getCardItems(session.atm)[1]
	if not item then
		return nil, "There is no card in the ATM."
	elseif not isPin(data.pin) then
		return nil, "The PIN needs 4 digits."
	end
	local card = loadCard("card_number", item.number)
	if not card or not card.owner then
		return nil, "This card is too old. Get a new one at the bank."
	elseif card.isLocked then
		return nil, "This card is locked. Its owner can unlock it at the bank or on the phone."
	elseif card.pin ~= data.pin then
		tries[card.number] = (tries[card.number] or 0) + 1
		local left = MAX_TRIES - tries[card.number]
		if left > 0 then
			playAtmError(session.atm)
			return nil, left == 1 and "Wrong PIN. This is your last try." or "Wrong PIN. You have " .. left .. " more tries."
		end
		tries[card.number] = nil
		Bank.swallowCard(session.atm, card.number)
		return { isSwallowed = true }
	end
	tries[card.number] = nil
	session.card, session.isOpen = card, true
	return {
		accounts = { { id = card.owner, name = Bank.getName(card.owner) or "Unknown", balance = Bank.getBalance(card.owner) } },
		card = getView(card), canPayIn = tonumber(getElementData(session.atm, "depositable")) == 1, hours = tonumber(getElementData(player, "hoursplayed")) or 0,
	}
end)

---- Getting rich or poor

-- isQuiet: nobody is invited to get the black card
local function checkPlayer(player, isQuiet)
	if not isElement(player) or getElementData(player, "loggedin") ~= 1 then
		return
	end
	local character = tonumber(getElementData(player, "dbid"))
	Bank.start(function()
		local card = loadCard("card_owner", character) -- this also takes the black card back
		if not isQuiet and isElement(player) and (not card or card.kind ~= BLACK) and Bank.getWealth(character) >= Bank.WEALTH then
			Bank.tell(player, "You are one of our best customers now. A free black card waits for you at the counter.")
		end
	end)
end

addEventHandler("onElementDataChange", root, function(key, old)
	if key == "bankmoney" and getElementType(source) == "player" then
		local before, now = tonumber(old or nil), tonumber(getElementData(source, key) or nil)
		if before and now and (before >= Bank.WEALTH) ~= (now >= Bank.WEALTH) then
			setTimer(checkPlayer, WEALTH_DELAY, 1, source)
		end
	end
end)

addEventHandler("onCharacterLogin", root, function()
	setTimer(checkPlayer, WEALTH_DELAY, 1, source, true)
end)
