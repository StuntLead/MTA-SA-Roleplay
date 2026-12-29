--[[
	Savings: up to four goals for each character, with interest for each real day.

	Interest is only for money that was there since the last interest ("base"), so moving money in and out quickly brings
	nothing.
]]

local SAVINGS = 17 -- the type of the bookings
local CHECK_INTERVAL = 10 * 60 * 1000
local DAY = 24 * 60 * 60

local function getToday()
	return math.floor(getRealTime().timestamp / DAY)
end

-- All money that a character has in the bank. Call it only from something that Bank.start runs.
function Bank.getWealth(character)
	local rows = Bank.query("SELECT SUM(`amount`) AS `total` FROM `bank_savings` WHERE `account` = ?", character)
	return Bank.getBalance(character) + (rows and rows[1] and tonumber(rows[1].total) or 0)
end

local function readGoal(row)
	return {
		id = tonumber(row.id), name = row.name, goal = tonumber(row.goal), amount = tonumber(row.amount), base = tonumber(row.base), earned = tonumber(row.earned),
		interest = tonumber(row.last_interest),
	}
end

local function getGoal(account, id)
	local rows = Bank.query("SELECT * FROM `bank_savings` WHERE `id` = ? AND `account` = ?", tonumber(id) or 0, account)
	return rows and rows[1] and readGoal(rows[1])
end

local function readName(name)
	name = type(name) == "string" and utf8.sub(name:gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", ""), 1, Bank.GOAL_LENGTH) or ""
	return name ~= "" and name or nil
end

Bank.on("savings", { "counter", "online" }, function(_, _, account)
	local list = {}
	for index, row in ipairs(Bank.query("SELECT * FROM `bank_savings` WHERE `account` = ? ORDER BY `id`", account) or {}) do
		list[index] = readGoal(row)
	end
	local card = Bank.getCard(account)
	return { goals = list, rate = card and card.kind == Bank.BLACK and Bank.SAVINGS_RATE_BLACK or Bank.SAVINGS_RATE }
end)

Bank.onMoney("savings.new", { "counter", "online" }, function(_, data, account)
	local name, goal = readName(data.name), Bank.checkAmount(data.goal)
	if account < 0 then
		return nil, "Only persons can save."
	elseif not name then
		return nil, "What do you save for? Type a name."
	elseif not goal then
		return nil, "How much do you want to save? Type a whole amount."
	end
	local rows = Bank.query("SELECT COUNT(*) AS `count` FROM `bank_savings` WHERE `account` = ?", account)
	if not rows or tonumber(rows[1].count) >= Bank.SAVINGS then
		return nil, "You can save for " .. Bank.SAVINGS .. " things at the same time."
	end
	Bank.query("INSERT INTO `bank_savings` (`account`, `name`, `goal`, `day`) VALUES (?, ?, ?, ?)", account, name, goal, getToday())
	return true
end)

Bank.onMoney("savings.in", { "counter", "online" }, function(player, data, account)
	local amount, goal = Bank.checkAmount(data.amount), getGoal(account, data.id)
	if not amount then
		return nil, "Type a whole amount."
	elseif not goal then
		return nil, "This goal isn't there any more."
	elseif goal.amount + amount > Bank.MAX_AMOUNT then
		return nil, "That is too much for one goal."
	elseif not Bank.change(account, -amount) then
		return nil, "There isn't enough money on the account."
	end
	local _, count = Bank.query("UPDATE `bank_savings` SET `amount` = `amount` + ? WHERE `id` = ?", amount, goal.id)
	if count ~= 1 then
		Bank.change(account, amount)
		return nil, "This goal isn't there any more."
	end
	addBankTransactionLog(account, 0, amount, SAVINGS, goal.name, "Saved")
	exports.logs:dbLog(player, 25, player, "SAVED " .. Bank.format(amount) .. " FOR " .. goal.name)
	return { balance = Bank.getBalance(account), isReached = goal.amount < goal.goal and goal.amount + amount >= goal.goal }
end)

Bank.onMoney("savings.out", { "counter", "online" }, function(player, data, account)
	local amount, goal = Bank.checkAmount(data.amount), getGoal(account, data.id)
	if not amount then
		return nil, "Type a whole amount."
	elseif not goal or goal.amount < amount then
		return nil, "There isn't that much in it."
	end
	-- "base" first: it is set from the new amount, which the database has already changed otherwise
	local _, count = Bank.query("UPDATE `bank_savings` SET `base` = LEAST(`base`, `amount` - ?), `amount` = `amount` - ? WHERE `id` = ? AND `amount` >= ?", amount, amount, goal.id, amount)
	if count ~= 1 then
		return nil, "There isn't that much in it."
	elseif not Bank.change(account, amount) then
		Bank.query("UPDATE `bank_savings` SET `amount` = `amount` + ? WHERE `id` = ?", amount, goal.id)
		return nil, "The bank couldn't move the money. Nothing has changed."
	end
	addBankTransactionLog(0, account, amount, SAVINGS, goal.name, "Taken from the savings")
	exports.logs:dbLog(player, 25, player, "TOOK " .. Bank.format(amount) .. " FROM THE SAVINGS FOR " .. goal.name)
	return { balance = Bank.getBalance(account) }
end)

Bank.onMoney("savings.remove", { "counter", "online" }, function(_, data, account)
	local _, count = Bank.query("DELETE FROM `bank_savings` WHERE `id` = ? AND `account` = ? AND `amount` = 0", tonumber(data.id) or 0, account)
	if count ~= 1 then
		return nil, "Take the money out first."
	end
	return true
end)

---- Interest

-- Once a day for each goal. The database sets the columns one after another, and each one uses the ones before it.
function Bank.payInterest()
	local today = getToday()
	Bank.query("UPDATE `bank_savings` SET `last_interest` = FLOOR(LEAST(`base`, ?) * IF(`account` IN (SELECT `card_owner` FROM `atm_cards` WHERE `card_type` = 1 AND `limit_type` = ?), ?, ?) / 100), "
		.. "`amount` = LEAST(`amount` + `last_interest`, ?), `earned` = `earned` + `last_interest`, `base` = `amount`, `day` = ? WHERE `day` < ?",
		Bank.SAVINGS_LIMIT, Bank.BLACK, Bank.SAVINGS_RATE_BLACK, Bank.SAVINGS_RATE, Bank.MAX_AMOUNT, today, today)
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(function()
		Bank.start(Bank.payInterest)
	end, CHECK_INTERVAL, 0)
end)
