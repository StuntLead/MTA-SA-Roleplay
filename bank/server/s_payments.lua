-- Cash, sending money, the history and the contacts of an account

local WITHDRAW, DEPOSIT, TRANSFER, FACTION_TRANSFER, FACTION_WITHDRAW, FACTION_DEPOSIT = 0, 1, 2, 3, 4, 5
local WAGE = 6
local LOG_TYPE = 25
local HISTORY_ROWS, SEARCH_ROWS, RECENT_ROWS = 300, 8, 8
local MIN_LETTERS = 3
local OWN_CHARACTER = "You can't move money between your own characters."

local function log(player, target, text)
	exports.logs:dbLog(player, LOG_TYPE, target or player, text)
end

---- Rules

-- Whether another character belongs to the same person. Moving money there is not allowed.
function Bank.isOwnOtherCharacter(player, character)
	if character <= 0 or character == tonumber(getElementData(player, "dbid")) then
		return false
	end
	local rows = Bank.query("SELECT c.`account`, d.`mtaserial` FROM `characters` c LEFT JOIN `account_details` d ON d.`account_id` = c.`account` WHERE c.`id` = ? LIMIT 1", character)
	local row = rows and rows[1]
	return row ~= nil and isElement(player) and (tonumber(row.account) == tonumber(getElementData(player, "account:id")) or row.mtaserial == getPlayerSerial(player))
end

local isOwnOtherCharacter = Bank.isOwnOtherCharacter

local function reportOwnCharacter(player, session, action, account)
	exports.global:sendWrnToStaff(("%s tried to %s with their own other character %s, but the bank stopped it."):format(exports.global:getPlayerFullIdentity(player), action, tostring(Bank.getName(account))), "ALT>ALT")
	if session.place == "atm" then
		Bank.swallowCard(session.atm, session.card.number)
		session.isOpen = false
		return nil, OWN_CHARACTER .. " The card is locked now."
	end
	return nil, OWN_CHARACTER
end

local function maySend(player)
	return (tonumber(getElementData(player, "hoursplayed")) or 0) >= Bank.MIN_HOURS
end

local function readReason(reason)
	reason = type(reason) == "string" and utf8.sub(reason:gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", ""), 1, 100) or ""
	return reason ~= "" and reason or nil
end

-- What an answer has after money was moved
local function getState(account, session)
	return { balance = Bank.getBalance(account), left = session.card and Bank.getLeft(session.card) }
end

---- Cash

Bank.onMoney("cash.out", { "counter", "atm" }, function(player, data, account, session)
	local amount = Bank.checkAmount(data.amount)
	if not amount then
		return nil, "Type a whole amount."
	end
	if session.place == "atm" then
		local problem = Bank.checkLimits(player, session, amount)
		if problem then
			return nil, problem
		elseif isOwnOtherCharacter(player, account) then
			return reportOwnCharacter(player, session, "withdraw " .. Bank.format(amount), account)
		end
	end
	local fee = session.place == "atm" and Bank.ATM_FEE or 0
	if not Bank.change(account, -(amount + fee)) then
		return nil, fee > 0 and "There isn't enough money on the account. The ATM also takes a fee of " .. Bank.format(fee) .. "." or "There isn't enough money on the account."
	elseif not isElement(player) or not exports.global:giveMoney(player, amount, true) then
		Bank.change(account, amount + fee)
		return nil, "You couldn't take the money."
	end
	if session.place == "atm" then
		Bank.useLimits(player, session, amount)
		Bank.earn(account, fee, "ATM fee")
		addBankTransactionLog(account, 0, amount, WITHDRAW, nil, "At the " .. Bank.getATMName(session.atm), session.card.number)
		log(player, player, "WITHDREW " .. Bank.format(amount) .. " FROM " .. tostring(Bank.getName(account)) .. " (CARD " .. session.card.number .. ")")
	elseif account < 0 then
		addBankTransactionLog(account, tonumber(getElementData(player, "dbid")), amount, FACTION_WITHDRAW)
		log(player, Bank.getHolder(account), "WITHDRAW FROM BUSINESS " .. amount)
	else
		addBankTransactionLog(account, 0, amount, WITHDRAW, nil, "At the counter")
		log(player, player, "WITHDRAW " .. amount)
	end
	return getState(account, session)
end)

Bank.onMoney("cash.in", { "counter", "atm" }, function(player, data, account, session)
	local amount = Bank.checkAmount(data.amount)
	if not amount then
		return nil, "Type a whole amount."
	elseif session.place == "atm" then
		if tonumber(getElementData(session.atm, "depositable")) ~= 1 then
			return nil, "This ATM only gives money. Go to the bank to pay in."
		elseif isOwnOtherCharacter(player, account) then
			return reportOwnCharacter(player, session, "deposit " .. Bank.format(amount), account)
		end
	end
	if not isElement(player) or not exports.global:takeMoney(player, amount, nil, true) then
		return nil, "You don't have that much money in your hand."
	elseif not Bank.change(account, amount) then
		exports.global:giveMoney(player, amount, true)
		return nil, "The bank couldn't take the money. You have it back."
	end
	if session.place == "atm" then
		addBankTransactionLog(0, account, amount, DEPOSIT, nil, "At the " .. Bank.getATMName(session.atm), nil, session.card.number)
		log(player, player, "DEPOSITED " .. Bank.format(amount) .. " TO " .. tostring(Bank.getName(account)) .. " (CARD " .. session.card.number .. ")")
	elseif account < 0 then
		addBankTransactionLog(tonumber(getElementData(player, "dbid")), account, amount, FACTION_DEPOSIT)
		log(player, Bank.getHolder(account), "DEPOSIT TO BUSINESS " .. amount)
	else
		addBankTransactionLog(0, account, amount, DEPOSIT, nil, "At the counter")
		log(player, player, "DEPOSIT " .. amount)
	end
	return getState(account, session)
end)

---- Sending

-- Moves money between two accounts and tells the receiver. Returns whether it worked, or nil and what went wrong.
function Bank.transfer(from, to, amount, reason, details, card)
	if not Bank.change(from, -amount) then
		return nil, "There isn't enough money on the account."
	elseif not Bank.change(to, amount) then
		Bank.change(from, amount)
		return nil, "The bank doesn't find the receiver any more."
	end
	addBankTransactionLog(from, to, amount, from < 0 and FACTION_TRANSFER or TRANSFER, reason, details, card)
	local receiver = to > 0 and Bank.getHolder(to)
	if receiver then
		Bank.tell(receiver, ("%s sent you %s: %s"):format(tostring(Bank.getName(from)), Bank.format(amount), tostring(reason)))
	end
	Bank.refresh(to)
	return true
end

-- Checks everything about sending money, or about asking for it. Returns the target, the amount and the reason, or nil and
-- what is wrong.
local function readPayment(player, data, account)
	local target, amount, reason = tonumber(data.target), Bank.checkAmount(data.amount), readReason(data.reason)
	if not maySend(player) then
		return nil, "You can do this after " .. Bank.MIN_HOURS .. " hours of playing."
	elseif not target or target ~= math.floor(target) or not Bank.getName(target) then
		return nil, "Choose a person or a faction from the list."
	elseif target == account then
		return nil, "This is the same account."
	elseif not amount then
		return nil, "Type a whole amount."
	elseif not reason then
		return nil, "Write what it is for."
	end
	return target, amount, reason
end

function Bank.checkSender(player, session, account, target, amount)
	if (account > 0 or session.place == "atm") and (isOwnOtherCharacter(player, target) or isOwnOtherCharacter(player, account)) then
		return reportOwnCharacter(player, session, "send " .. Bank.format(amount), target)
	end
	return true
end

-- With "days" it's a standing order, which starts in "first" days.
Bank.onMoney("send", nil, function(player, data, account, session)
	local target, amount, reason = readPayment(player, data, account)
	if not target then
		return nil, amount
	end
	local card = session.card and session.card.number
	if session.place == "atm" then
		local problem = Bank.checkLimits(player, session, amount)
		if problem then
			return nil, problem
		end
	end
	local isAllowed, problem = Bank.checkSender(player, session, account, target, amount)
	if not isAllowed then
		return nil, problem
	end
	local days, first = tonumber(data.days) or 0, tonumber(data.first) or 0
	if days ~= 0 and session.place ~= "atm" then
		return Bank.addOrder(player, account, target, amount, reason, days, first)
	end
	local isDone
	isDone, problem = Bank.transfer(account, target, amount, reason, session.atm and "From the " .. Bank.getATMName(session.atm) or nil, card)
	if not isDone then
		return nil, problem
	elseif session.place == "atm" then
		Bank.useLimits(player, session, amount)
	end
	log(player, Bank.getHolder(target) or "ch" .. target, "TRANSFERRED " .. Bank.format(amount) .. " FROM " .. tostring(Bank.getName(account)) .. " TO " .. tostring(Bank.getName(target)) .. " REASON (" .. reason .. ")")
	return getState(account, session)
end)

Bank.onMoney("ask", { "counter", "online" }, function(player, data, account)
	local target, amount, reason = readPayment(player, data, account)
	if not target then
		return nil, amount
	elseif account > 0 and isOwnOtherCharacter(player, target) then
		return nil, OWN_CHARACTER
	end
	return Bank.addRequest(account, target, amount, reason)
end)

---- Finding somebody

Bank.on("search", nil, function(_, data, account)
	local text = type(data.text) == "string" and data.text:gsub("_", " "):gsub("[%%\\]", ""):gsub("^%s+", ""):gsub("%s+$", "") or ""
	if utf8.len(text) == nil or utf8.len(text) < MIN_LETTERS then
		return {}
	end
	local found = {}
	for _, team in ipairs(getElementsByType("team")) do
		local id = tonumber(getElementData(team, "id"))
		if id and id > 0 and -id ~= account and #found < SEARCH_ROWS and getTeamName(team):lower():find(text:lower(), 1, true) then
			table.insert(found, { id = -id, name = getTeamName(team) })
		end
	end
	local rows = Bank.query("SELECT `id`, `charactername` FROM `characters` WHERE `cked` = 0 AND `id` <> ? AND REPLACE(`charactername`, '_', ' ') LIKE ? ORDER BY `charactername` LIMIT " .. SEARCH_ROWS, account, "%" .. text .. "%")
	for _, row in ipairs(rows or {}) do
		table.insert(found, { id = tonumber(row.id), name = (tostring(row.charactername):gsub("_", " ")) })
	end
	return found
end)

local function addNames(rows)
	local list = {}
	for _, row in ipairs(rows or {}) do
		local id = tonumber(row.target)
		local name = Bank.getName(id)
		if name then
			table.insert(list, { id = id, name = name })
		end
	end
	return list
end

Bank.on("contacts", nil, function(_, _, account, session)
	if session.place == "atm" then
		return { saved = {}, recent = {} } -- the card can be stolen
	end
	local saved = addNames(Bank.query("SELECT `target` FROM `bank_contacts` WHERE `account` = ?", account))
	table.sort(saved, function(a, b) return a.name < b.name end)
	local recent = addNames(Bank.query("SELECT `to` AS `target`, MAX(`id`) AS `last` FROM `wiretransfers` WHERE `from` = ? AND `type` IN (?, ?) AND `to` IS NOT NULL AND `to` <> 0 AND `to` <> ? GROUP BY `to` ORDER BY `last` DESC LIMIT " .. RECENT_ROWS,
		account, TRANSFER, FACTION_TRANSFER, -Bank.FACTION))
	return { saved = saved, recent = recent }
end)

Bank.on("contact.set", { "counter", "online" }, function(_, data, account)
	local target = tonumber(data.target)
	if not target or not Bank.getName(target) then
		return nil, "The bank doesn't find this account."
	elseif data.isSaved then
		Bank.query("INSERT IGNORE INTO `bank_contacts` (`account`, `target`) VALUES (?, ?)", account, target)
	else
		Bank.query("DELETE FROM `bank_contacts` WHERE `account` = ? AND `target` = ?", account, target)
	end
	return true
end)

---- What happened on the account

local HIDDEN = { -- cash that a person moves for a faction isn't on their own account, and the wages of a faction are too many
	person = " AND w.`type` NOT IN (" .. FACTION_WITHDRAW .. ", " .. FACTION_DEPOSIT .. ")",
	faction = " AND w.`type` <> " .. WAGE,
}

local function getBookings(account, limit)
	local rows = Bank.query("SELECT w.`id`, w.`from`, w.`to`, w.`amount`, w.`type`, w.`reason`, w.`details`, UNIX_TIMESTAMP(w.`time`) AS `stamp` FROM `wiretransfers` w WHERE (w.`from` = ? OR w.`to` = ?)"
		.. (account < 0 and HIDDEN.faction or HIDDEN.person) .. " ORDER BY w.`id` DESC LIMIT " .. limit, account, account)
	local list = {}
	for index, row in ipairs(rows or {}) do
		local from, to = tonumber(row.from) or 0, tonumber(row.to) or 0
		local isOut = from == account
		local partner = isOut and to or from
		local kind = tonumber(row.type)
		list[index] = {
			id = tonumber(row.id), amount = math.abs(tonumber(row.amount) or 0), isOut = isOut, kind = kind, time = tonumber(row.stamp), name = Bank.getName(partner),
			category = Bank.getCategory(kind, isOut, partner ~= 0), reason = row.reason or nil, details = row.details or nil,
		}
	end
	return list
end

Bank.on("overview", { "counter", "online" }, function(player, _, account)
	local rows = Bank.query("SELECT DATEDIFF(CURDATE(), DATE(w.`time`)) AS `age`, w.`type`, w.`from` = ? AS `isOut`, COALESCE(w.`to`, 0) <> 0 AS `hasPartner`, SUM(ABS(w.`amount`)) AS `total` FROM `wiretransfers` w WHERE (w.`from` = ? OR w.`to` = ?)"
		.. (account < 0 and HIDDEN.faction or HIDDEN.person) .. " AND w.`time` > NOW() - INTERVAL ? DAY GROUP BY `age`, w.`type`, `isOut`, `hasPartner`", account, account, account, Bank.DAYS)
	local sums = {}
	for index, row in ipairs(rows or {}) do
		local isOut = tonumber(row.isOut) == 1
		sums[index] = { age = tonumber(row.age), isOut = isOut, category = Bank.getCategory(tonumber(row.type), isOut, tonumber(row.hasPartner) == 1), total = tonumber(row.total) or 0 }
	end
	return { sums = sums, last = getBookings(account, 5), order = Bank.getNextOrder(account), balance = Bank.getBalance(account), requests = Bank.countRequests({ { id = account } })[account] or 0 }
end)

Bank.on("history", nil, function(_, _, account)
	return getBookings(account, HISTORY_ROWS)
end)
