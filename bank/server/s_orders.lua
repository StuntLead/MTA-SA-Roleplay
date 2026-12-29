-- Standing orders, which pay somebody again and again, and requests, with which somebody asks for money

local MAX_ORDERS, MAX_REQUESTS, MAX_REQUESTS_TO_ONE = 20, 20, 3
local CHECK_INTERVAL = 5 * 60 * 1000
local LOGIN_DELAY = 15 * 1000
local MAX_FAILS = 3 -- an order without enough money is tried again the next day, and stops after this many times
local DAY = 24 * 60 * 60

local function getTime()
	return getRealTime().timestamp
end

local function getRepeat(days)
	for _, item in ipairs(Bank.REPEATS) do
		if item[1] == days and days > 0 then
			return item[2]
		end
	end
end

---- Standing orders

local function readOrder(row)
	return {
		id = tonumber(row.id), target = tonumber(row.target), name = Bank.getName(row.target) or "Unknown", amount = tonumber(row.amount), reason = row.reason, days = tonumber(row.days),
		next = tonumber(row.next_run), fails = tonumber(row.fails),
	}
end

function Bank.addOrder(player, account, target, amount, reason, days, first)
	if not getRepeat(days) or first < 0 or first > Bank.DAYS or first ~= math.floor(first) then
		return nil, "Choose how often it should be paid."
	end
	local rows = Bank.query("SELECT COUNT(*) AS `count` FROM `bank_orders` WHERE `account` = ?", account)
	if not rows then
		return nil, "The bank couldn't save this."
	elseif tonumber(rows[1].count) >= MAX_ORDERS then
		return nil, "An account can have " .. MAX_ORDERS .. " standing orders."
	end
	local _, _, id = Bank.query("INSERT INTO `bank_orders` (`account`, `target`, `amount`, `reason`, `days`, `next_run`) VALUES (?, ?, ?, ?, ?, ?)", account, target, amount, reason, days, getTime() + first * DAY)
	if not id then
		return nil, "The bank couldn't save this."
	end
	exports.logs:dbLog(player, 25, Bank.getHolder(target) or "ch" .. target, ("STANDING ORDER %s %s FROM %s TO %s REASON (%s)"):format(Bank.format(amount), getRepeat(days):upper(), tostring(Bank.getName(account)), tostring(Bank.getName(target)), reason))
	if first == 0 then
		Bank.payOrders()
	end
	return { order = id, balance = Bank.getBalance(account) }
end

-- The one that is paid next
function Bank.getNextOrder(account)
	local rows = Bank.query("SELECT * FROM `bank_orders` WHERE `account` = ? AND `next_run` > 0 ORDER BY `next_run` LIMIT 1", account)
	return rows and rows[1] and readOrder(rows[1]) or nil
end

local function tellUsers(account, text)
	for _, player in ipairs(Bank.getUsers(account)) do
		Bank.tell(player, text)
	end
end

local function payOrder(row)
	local order, account = readOrder(row), tonumber(row.account)
	local now, interval = getTime(), order.days * DAY
	-- The next date is saved first, so that nothing can be paid twice.
	local nextTime = order.next + interval
	if nextTime <= now then
		nextTime = now + interval -- the server was off for a long time
	end
	local _, count = Bank.query("UPDATE `bank_orders` SET `next_run` = ?, `fails` = 0 WHERE `id` = ? AND `next_run` = ?", nextTime, order.id, order.next)
	if count ~= 1 then
		return
	end
	local isPaid, problem = Bank.transfer(account, order.target, order.amount, order.reason, "Standing order")
	if not isPaid then
		local fails = order.fails + 1
		local isStopped = fails >= MAX_FAILS
		Bank.query("UPDATE `bank_orders` SET `next_run` = ?, `fails` = ? WHERE `id` = ?", isStopped and 0 or now + DAY, fails, order.id)
		tellUsers(account, ("%s to %s wasn't paid. %s %s"):format(Bank.format(order.amount), order.name, problem, isStopped and "The standing order has stopped." or "The bank tries again tomorrow."))
	end
	Bank.refresh(account)
end

-- Call it only from something that Bank.start runs.
function Bank.payOrders()
	local rows = Bank.query("SELECT * FROM `bank_orders` WHERE `next_run` > 0 AND `next_run` <= ? ORDER BY `next_run`", getTime())
	for _, row in ipairs(rows or {}) do
		payOrder(row)
	end
end

local function check()
	Bank.start(function()
		Bank.payOrders()
		Bank.query("DELETE FROM `bank_requests` WHERE `time` < ?", getTime() - Bank.REQUEST_DAYS * DAY)
	end)
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(check, CHECK_INTERVAL, 0)
end)

Bank.on("orders", { "counter", "online" }, function(_, _, account)
	local list = {}
	for index, row in ipairs(Bank.query("SELECT * FROM `bank_orders` WHERE `account` = ? ORDER BY `next_run` = 0, `next_run`", account) or {}) do
		list[index] = readOrder(row)
	end
	return list
end)

Bank.on("order.remove", { "counter", "online" }, function(_, data, account)
	Bank.query("DELETE FROM `bank_orders` WHERE `id` = ? AND `account` = ?", tonumber(data.id) or 0, account)
	return true
end)

-- isRunning: whether it should be paid. A stopped one starts again tomorrow.
Bank.on("order.set", { "counter", "online" }, function(_, data, account)
	Bank.query("UPDATE `bank_orders` SET `next_run` = ?, `fails` = 0 WHERE `id` = ? AND `account` = ?", data.isRunning and getTime() + DAY or 0, tonumber(data.id) or 0, account)
	return true
end)

---- Requests

local function readRequest(row)
	return { id = tonumber(row.id), account = tonumber(row.account), payer = tonumber(row.payer), from = Bank.getName(row.account) or "Unknown", to = Bank.getName(row.payer) or "Unknown", amount = tonumber(row.amount), reason = row.reason, time = tonumber(row.time) }
end

-- How many requests wait for an answer: { [account] = count }
function Bank.countRequests(accounts)
	local counts = {}
	for _, account in ipairs(accounts) do
		local rows = Bank.query("SELECT COUNT(*) AS `count` FROM `bank_requests` WHERE `payer` = ? AND `time` >= ?", account.id, getTime() - Bank.REQUEST_DAYS * DAY)
		counts[account.id] = rows and tonumber(rows[1].count) or 0
	end
	return counts
end

function Bank.addRequest(account, payer, amount, reason)
	local rows = Bank.query("SELECT COUNT(*) AS `count`, SUM(`payer` = ?) AS `same` FROM `bank_requests` WHERE `account` = ? AND `time` >= ?", payer, account, getTime() - Bank.REQUEST_DAYS * DAY)
	if not rows then
		return nil, "The bank couldn't save this."
	elseif tonumber(rows[1].count) >= MAX_REQUESTS or (tonumber(rows[1].same) or 0) >= MAX_REQUESTS_TO_ONE then
		return nil, "Too many of your requests are still waiting for an answer."
	end
	local _, _, id = Bank.query("INSERT INTO `bank_requests` (`account`, `payer`, `amount`, `reason`, `time`) VALUES (?, ?, ?, ?, ?)", account, payer, amount, reason, getTime())
	if not id then
		return nil, "The bank couldn't save this."
	end
	tellUsers(payer, ("%s asks for %s: %s. Answer in the banking app of your phone or in the bank."):format(tostring(Bank.getName(account)), Bank.format(amount), reason))
	Bank.refresh(payer)
	return { request = id, balance = Bank.getBalance(account) }
end

Bank.on("requests", { "counter", "online" }, function(_, _, account)
	local result = { toPay = {}, asked = {} }
	for _, row in ipairs(Bank.query("SELECT * FROM `bank_requests` WHERE (`payer` = ? OR `account` = ?) AND `time` >= ? ORDER BY `id` DESC", account, account, getTime() - Bank.REQUEST_DAYS * DAY) or {}) do
		local request = readRequest(row)
		table.insert(request.payer == account and result.toPay or result.asked, request)
	end
	return result
end)

-- isPaid: yes or no
Bank.onMoney("request.answer", { "counter", "online" }, function(player, data, account, session)
	local rows = Bank.query("SELECT * FROM `bank_requests` WHERE `id` = ? AND `payer` = ?", tonumber(data.id) or 0, account)
	local request = rows and rows[1] and readRequest(rows[1])
	if not request then
		return nil, "This request isn't open any more."
	end
	if data.isPaid then
		local isAllowed, problem = Bank.checkSender(player, session, account, request.account, request.amount)
		if not isAllowed then
			return nil, problem
		elseif Bank.getBalance(account) < request.amount then
			return nil, "There isn't enough money on the account."
		end
	end
	local _, count = Bank.query("DELETE FROM `bank_requests` WHERE `id` = ?", request.id)
	if count ~= 1 then
		return nil, "This request isn't open any more."
	elseif data.isPaid then
		local isDone, problem = Bank.transfer(account, request.account, request.amount, request.reason, "Request")
		if not isDone then
			Bank.query("INSERT INTO `bank_requests` (`account`, `payer`, `amount`, `reason`, `time`) VALUES (?, ?, ?, ?, ?)", request.account, account, request.amount, request.reason, request.time)
			return nil, problem
		end
		exports.logs:dbLog(player, 25, Bank.getHolder(request.account) or "ch" .. request.account, ("PAID REQUEST %s FROM %s TO %s REASON (%s)"):format(Bank.format(request.amount), request.to, request.from, request.reason))
	else
		tellUsers(request.account, ("%s doesn't pay the %s for: %s"):format(request.to, Bank.format(request.amount), request.reason))
	end
	return { balance = Bank.getBalance(account) }
end)

Bank.on("request.remove", { "counter", "online" }, function(_, data, account)
	Bank.query("DELETE FROM `bank_requests` WHERE `id` = ? AND `account` = ?", tonumber(data.id) or 0, account)
	return true
end)

addEventHandler("onCharacterLogin", root, function()
	setTimer(function(player)
		if isElement(player) and getElementData(player, "loggedin") == 1 then
			local character = tonumber(getElementData(player, "dbid"))
			Bank.start(function()
				local count = Bank.countRequests({ { id = character } })[character]
				if count > 0 and isElement(player) then
					Bank.tell(player, (count == 1 and "One request for money waits" or count .. " requests for money wait") .. " for your answer. Look into the banking app of your phone.")
				end
			end)
		end
	end, LOGIN_DELAY, 1, source)
end)
