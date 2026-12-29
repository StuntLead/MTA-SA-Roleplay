--[[
	Loans. For a car, a house or a business the bank first promises a loan. Whoever has a promise pays "by bank" in a shop or
	at a house, and the bank pays its part of the price (payPurchase and finishPurchase, for other resources). Cash is paid out
	at once.

	Everything that isn't over is kept in "loans", so other resources get an answer at once.
]]

local LOANS, INTEREST = 18, 12 -- the types of the bookings
local HOUR, DAY = 60 * 60, 24 * 60 * 60
local CHECK_INTERVAL = 5 * 60 * 1000
local LOAD_TIME = 4000 -- until the tables are there after the first start
local LOGIN_DELAY = 20000
local MIN_AMOUNT = 1000
local HOTLINE = 2500 -- the number of the bank, see phone/s_hotlines.lua
local LOG_TYPE = 25

local loans = {} -- [id] = { id, account, kind, state, amount, weeks, rate, payment, remaining, paidWeeks, late, warnings, object, name, price, next }
local bought = {} -- [player] = { loan, part, price, own }, paid, but the player doesn't have the thing yet

local function getTime()
	return getRealTime().timestamp
end

local function execute(text, ...)
	return dbExec(exports.mysql:getConn("mta"), text, ...)
end

local function log(loan, text)
	exports.logs:dbLog(Bank.getHolder(loan.account) or "SYSTEM", LOG_TYPE, "ch" .. loan.account, "LOAN " .. loan.id .. ": " .. text)
end

-- As an SMS to all phones of a character, and on the screen.
function Bank.message(account, text)
	exports.phone:sendNotice(HOTLINE, account, text)
	local player = Bank.getHolder(account)
	if player then
		Bank.tell(player, text)
	end
end

---- Keeping them

local function readLoan(row)
	return {
		id = tonumber(row.id), account = tonumber(row.account), kind = row.kind, state = row.state, amount = tonumber(row.amount), weeks = tonumber(row.weeks),
		rate = math.floor(tonumber(row.rate) * 100 + 0.5) / 100, payment = tonumber(row.payment), remaining = tonumber(row.remaining), paidWeeks = tonumber(row.paid_weeks), late = tonumber(row.late),
		warnings = tonumber(row.warnings), object = tonumber(row.object), name = row.object_name, price = tonumber(row.price), next = tonumber(row.next_run),
	}
end

local function save(loan)
	execute("UPDATE `bank_loans` SET `state` = ?, `amount` = ?, `payment` = ?, `remaining` = ?, `paid_weeks` = ?, `late` = ?, `warnings` = ?, `object` = ?, `object_name` = ?, `price` = ?, `next_run` = ? WHERE `id` = ?",
		loan.state, loan.amount, loan.payment, loan.remaining, loan.paidWeeks, loan.late, loan.warnings, loan.object, loan.name, loan.price, loan.next, loan.id)
end

local function finish(loan, state)
	loan.state, loan.warnings = state, 0
	save(loan)
	loans[loan.id] = nil
end

local function load()
	Bank.start(function()
		local rows = Bank.query("SELECT * FROM `bank_loans` WHERE `state` IN ('promise', 'open', 'bad')")
		if not rows then
			return setTimer(load, LOAD_TIME, 1) -- the table isn't there yet
		end
		for _, row in ipairs(rows) do
			loans[tonumber(row.id)] = readLoan(row)
		end
	end)
end

local function getLoans(account)
	local list = {}
	for _, loan in pairs(loans) do
		if loan.account == account then
			table.insert(list, loan)
		end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

local function getOwnLoan(account, id)
	local loan = loans[tonumber(id) or 0]
	return loan and loan.account == account and loan or nil
end

-- What the whole loan costs
local function getTotal(loan)
	return math.floor(loan.amount * (1 + loan.rate * loan.weeks / 100) + 0.5)
end

-- The debt without the interest
local function getDebt(loan)
	return loan.remaining * loan.amount / getTotal(loan)
end

-- To pay back everything today: the interest of all later weeks isn't needed.
local function getPayoff(loan)
	return math.min(loan.remaining, math.ceil(getDebt(loan) + loan.amount * loan.rate / 100))
end

---- The credit score

-- Returns the score, and why: a list of { text, points }. Call it only from something that Bank.start runs.
local function getScore(player, account)
	-- next_run stays as it is when a loan ends, so it tells how long that was ago
	local rows = Bank.query("SELECT SUM(`paid_weeks`) AS `paid`, SUM(`state` = 'paid' AND `paid_weeks` * 2 >= `weeks`) AS `done`, SUM(IF(`next_run` > ?, `late`, 0)) AS `late`, SUM(`state` = 'taken' AND `next_run` > ?) AS `taken` FROM `bank_loans` WHERE `account` = ?",
		getTime() - Bank.FORGET_DAYS * DAY, getTime() - Bank.FORGET_DAYS * DAY, account)
	local row = rows and rows[1] or {}
	local function get(key)
		return tonumber(row[key]) or 0
	end
	local wealth = math.max(0, Bank.getWealth(account))
	local hours = isElement(player) and tonumber(getElementData(player, "hoursplayed")) or 0
	local open, debt = 0, 0
	for _, loan in ipairs(getLoans(account)) do
		if loan.state ~= "promise" then
			open, debt = open + 1, debt + (loan.state == "bad" and 60 or 0)
		end
	end
	local reasons = {
		{ "Everybody starts with", 500 },
		{ "Time in the city", math.min(100, math.floor(hours / 2)) },
		{ "Money in the bank", math.floor(100 * math.min(1, math.sqrt(wealth / 1000000))) },
		{ "Payments on time", math.min(150, get("paid") * 6 + get("done") * 15) },
		{ "Late payments", 0 - math.min(150, get("late") * 20) },
		{ "Taken back by the bank", 0 - math.min(240, get("taken") * 120) },
		{ "Open loans", 0 - open * 15 - debt },
	}
	local score = 0
	for _, reason in ipairs(reasons) do
		score = score + reason[2]
	end
	return math.max(Bank.SCORE_MIN, math.min(Bank.SCORE_MAX, score)), reasons
end

---- Paying

-- What is known about the interest goes to the people of the bank.
local function earnInterest(amount, title)
	local faction = Bank.getHolder(-Bank.FACTION)
	amount = math.floor(amount)
	if faction and amount > 0 then
		giveBankMoney(faction, amount)
		addBankTransactionLog(0, -Bank.FACTION, amount, INTEREST, "Interest of a loan", title)
	end
end

local function getTitle(loan)
	return Bank.getLoanKind(loan.kind).name .. " loan"
end

-- Takes a payment from the account and writes it down. left: the debt afterwards. Returns whether it was paid.
local function charge(loan, amount, left, text)
	if not Bank.change(loan.account, -amount) then
		return false
	end
	local before = getDebt(loan)
	loan.remaining = left
	earnInterest(amount - (before - getDebt(loan)), getTitle(loan))
	addBankTransactionLog(loan.account, 0, amount, LOANS, getTitle(loan), text)
	if left <= 0 then
		finish(loan, "paid")
		log(loan, "PAID BACK")
		Bank.message(loan.account, ("Your %s is paid back. Thank you! %s"):format(getTitle(loan):lower(), loan.object > 0 and loan.name .. " is all yours now." or "Your credit score goes up."))
	end
	return true
end

-- One week. Returns whether it was paid.
local function payWeek(loan)
	local now = getTime()
	local due = loan.next - loan.warnings * Bank.WARNING_DAYS * DAY
	local amount = math.min(loan.payment, loan.remaining)
	local isOnTime = now >= due - Bank.WARNING_DAYS * DAY and loan.warnings == 0 -- paying everything on the first day doesn't make a better score
	local week = loan.paidWeeks + (isOnTime and 1 or 0)
	loan.paidWeeks, loan.next = week, math.max(due + Bank.WEEK, now + DAY)
	local warnings = loan.warnings
	loan.warnings = 0
	if not charge(loan, amount, loan.remaining - amount, "Weekly payment") then
		loan.paidWeeks, loan.next, loan.warnings = week - (isOnTime and 1 or 0), due + warnings * Bank.WARNING_DAYS * DAY, warnings
		return false
	end
	if loans[loan.id] then
		save(loan)
	end
	return true
end

---- When somebody doesn't pay

local function takeCar(loan)
	local rows = Bank.query("SELECT `owner`, `faction` FROM `vehicles` WHERE `id` = ?", loan.object)
	if not rows or not rows[1] or tonumber(rows[1].owner) ~= loan.account or tonumber(rows[1].faction) > 0 then
		return false
	end
	Bank.query("UPDATE `vehicles` SET `owner` = -1, `faction` = ? WHERE `id` = ?", Bank.FACTION, loan.object)
	exports["item-system"]:deleteAll(3, loan.object)
	exports.vehicle:reloadVehicle(loan.object)
	exports.vehicle_manager:addVehicleLogs(loan.object, "taken back by the bank, a loan wasn't paid")
	return true
end

local function takeProperty(loan)
	local rows = Bank.query("SELECT `owner`, `faction` FROM `interiors` WHERE `id` = ?", loan.object)
	if not rows or not rows[1] or tonumber(rows[1].owner) ~= loan.account or tonumber(rows[1].faction) > 0 then
		return false
	end
	return exports.interior_system:unownProperty(loan.object, "Taken back by the bank, a loan wasn't paid") and true or false
end

local function takeBack(loan)
	local kind = Bank.getLoanKind(loan.kind)
	local isTaken = loan.object > 0 and (loan.kind == "car" and takeCar or takeProperty)(loan)
	if not isTaken then -- nothing to take, so the bank takes the money, a bit each day
		loan.state, loan.next = "bad", getTime() + DAY
		save(loan)
		log(loan, "NOT PAID, " .. Bank.format(loan.remaining) .. " LEFT")
		return Bank.message(loan.account, ("Your %s wasn't paid. From now on the bank takes up to %s from your account each day, until the whole %s is paid."):format(getTitle(loan):lower(), Bank.format(loan.payment), Bank.format(loan.remaining)))
	end
	local back = math.floor(loan.price * kind.value - getPayoff(loan))
	if back > 0 and Bank.change(loan.account, back) then
		addBankTransactionLog(0, loan.account, back, LOANS, getTitle(loan), "Left over from " .. loan.name)
	else
		back = 0
	end
	finish(loan, "taken")
	log(loan, "TOOK BACK " .. loan.kind .. " " .. loan.object)
	Bank.message(loan.account, ("The bank took %s back, because your loan wasn't paid. %s"):format(loan.name, back > 0 and Bank.format(back) .. " was left over, it's on your account." or "The loan is over, you don't owe anything."))
end

local function warn(loan)
	loan.warnings, loan.late = loan.warnings + 1, loan.late + 1
	if loan.warnings > Bank.WARNINGS then
		return takeBack(loan)
	end
	loan.next = getTime() + Bank.WARNING_DAYS * DAY
	save(loan)
	log(loan, "WARNING " .. loan.warnings)
	local threat = loan.object > 0 and "the bank takes " .. loan.name .. " back" or "the bank takes the money from your account"
	Bank.message(loan.account, ("%s: %s for your %s wasn't paid, there isn't enough money on your account. Pay in the next %d days%s"):format(loan.warnings == 1 and "Warning" or "LAST WARNING",
		Bank.format(math.min(loan.payment, loan.remaining)), getTitle(loan):lower(), Bank.WARNING_DAYS, loan.warnings == 1 and "." or ", or " .. threat .. "."))
end

local function collect(loan)
	loan.next = getTime() + DAY
	local amount = math.min(loan.payment, loan.remaining, math.max(0, Bank.getBalance(loan.account)))
	if amount < 1 or not charge(loan, amount, loan.remaining - amount, "Late payment") or loans[loan.id] then
		save(loan)
	end
end

-- Call it only from something that Bank.start runs.
function Bank.checkLoans()
	local now, due = getTime(), {}
	for _, loan in pairs(loans) do
		if loan.next <= now then
			table.insert(due, loan)
		end
	end
	for _, loan in ipairs(due) do
		if loans[loan.id] ~= loan or loan.next > now or loan.isBusy then
			-- it has changed while the bank worked on another one
		elseif loan.state == "promise" then
			loans[loan.id] = nil
			execute("DELETE FROM `bank_loans` WHERE `id` = ?", loan.id)
			Bank.message(loan.account, ("The promise for your %s has ended, because you didn't buy anything. You can ask for a new one."):format(getTitle(loan):lower()))
		else
			loan.isBusy = true
			if loan.state == "bad" then
				collect(loan)
			elseif not payWeek(loan) then
				warn(loan)
			end
			loan.isBusy = nil
			Bank.refresh(loan.account)
		end
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(load, LOAD_TIME, 1)
	setTimer(function()
		Bank.start(Bank.checkLoans)
	end, CHECK_INTERVAL, 0)
end)

addEventHandler("onCharacterLogin", root, function()
	setTimer(function(player)
		if isElement(player) and getElementData(player, "loggedin") == 1 then
			for _, loan in ipairs(getLoans(tonumber(getElementData(player, "dbid")))) do
				if loan.warnings > 0 or loan.state == "bad" then
					return Bank.tell(player, ("Your %s isn't paid. %s is missing, look into the banking app of your phone."):format(getTitle(loan):lower(), Bank.format(math.min(loan.payment, loan.remaining))))
				end
			end
		end
	end, LOGIN_DELAY, 1, source)
end)

---- The window

local function getView(loan)
	return {
		id = loan.id, kind = loan.kind, state = loan.state, amount = loan.amount, weeks = loan.weeks, rate = loan.rate, payment = math.min(loan.payment, loan.remaining), remaining = loan.remaining,
		total = getTotal(loan), warnings = loan.warnings, name = loan.name, next = loan.next, payoff = loan.state ~= "promise" and getPayoff(loan) or nil,
	}
end

Bank.on("loans", { "counter", "online" }, function(player, _, account)
	if account < 0 then
		return nil, "Only persons can get a loan."
	end
	local score, reasons = getScore(player, account)
	local list = {}
	for index, loan in ipairs(getLoans(account)) do
		list[index] = getView(loan)
	end
	return { score = score, reasons = reasons, loans = list }
end)

Bank.onMoney("loan.take", { "counter" }, function(player, data, account)
	local kind, amount, weeks = Bank.getLoanKind(data.kind), Bank.checkAmount(data.amount), nil
	for _, value in ipairs(kind and kind.weeks or {}) do
		weeks = value == data.weeks and value or weeks
	end
	if account < 0 or not kind or not weeks then
		return nil, "Choose a loan."
	elseif (tonumber(getElementData(player, "hoursplayed")) or 0) < Bank.MIN_HOURS then
		return nil, "The bank gives loans to people who have been in the city for " .. Bank.MIN_HOURS .. " hours."
	elseif not amount or amount < MIN_AMOUNT then
		return nil, "The smallest loan is " .. Bank.format(MIN_AMOUNT) .. "."
	end
	local count = 0
	for _, loan in ipairs(getLoans(account)) do
		count = count + 1
		if loan.kind == kind.id then
			return nil, "You have a " .. getTitle(loan):lower() .. " already."
		elseif loan.warnings > 0 or loan.state == "bad" then
			return nil, "Pay your other loan first, it is late."
		end
	end
	if count >= Bank.MAX_LOANS then
		return nil, "You can have " .. Bank.MAX_LOANS .. " loans at the same time."
	end
	local score = getScore(player, account)
	local limit = Bank.getLoanLimit(kind, score)
	if limit == 0 then
		return nil, ("You need a credit score of %d for this."):format(kind.score)
	elseif amount > limit then
		return nil, "With your score the bank gives you up to " .. Bank.format(limit) .. "."
	end

	local rate, total, payment = Bank.getLoanTerms(kind, score, amount, weeks)
	local loan = {
		account = account, kind = kind.id, state = kind.share and "promise" or "open", amount = amount, weeks = weeks, rate = rate, payment = payment, remaining = total, paidWeeks = 0, late = 0,
		warnings = 0, object = 0, name = "", price = 0, next = getTime() + (kind.share and Bank.PROMISE_DAYS * DAY or Bank.WEEK),
	}
	local _, _, id = Bank.query("INSERT INTO `bank_loans` (`account`, `kind`, `state`, `amount`, `weeks`, `rate`, `payment`, `remaining`, `next_run`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
		account, loan.kind, loan.state, amount, weeks, rate, payment, total, loan.next)
	if not id then
		return nil, "The bank couldn't write the contract. Nothing has changed."
	end
	loan.id = id
	if not kind.share then
		if not Bank.change(account, amount) then
			execute("DELETE FROM `bank_loans` WHERE `id` = ?", id)
			return nil, "The bank couldn't pay the money. Nothing has changed."
		end
		addBankTransactionLog(0, account, amount, LOANS, getTitle(loan), "Paid out")
	end
	loans[id] = loan
	log(loan, ("%s %s OF %s FOR %d WEEKS, SCORE %d"):format(kind.share and "PROMISED" or "PAID OUT", loan.kind, Bank.format(amount), weeks, score))
	return { balance = Bank.getBalance(account) }
end)

-- isAll: everything that is left, or only one week
Bank.onMoney("loan.pay", { "counter", "online" }, function(_, data, account)
	local loan = getOwnLoan(account, data.id)
	if not loan or loan.state == "promise" or loan.isBusy then
		return nil, "This loan isn't open any more."
	end
	loan.isBusy = true
	local isPaid
	if data.isAll then
		isPaid = charge(loan, getPayoff(loan), 0, "Everything at once")
	elseif loan.state == "bad" then
		local amount = math.min(loan.payment, loan.remaining)
		isPaid = charge(loan, amount, loan.remaining - amount, "Late payment")
		save(loan)
	else
		isPaid = payWeek(loan)
	end
	loan.isBusy = nil
	if not isPaid then
		return nil, "There isn't enough money on the account."
	end
	return { balance = Bank.getBalance(account) }
end)

Bank.onMoney("loan.cancel", { "counter", "online" }, function(_, data, account)
	local loan = getOwnLoan(account, data.id)
	if not loan or loan.state ~= "promise" then
		return nil, "This loan can't be given back like that."
	end
	loans[loan.id] = nil
	execute("DELETE FROM `bank_loans` WHERE `id` = ?", loan.id)
	return true
end)

---- For the people of the bank

local function isBanker(player)
	return exports.factions:isPlayerInFaction(player, Bank.FACTION) == true
end

Bank.on("staff", { "counter" }, function(player)
	if not isBanker(player) then
		return nil, "Only for the people of the bank."
	end
	local list = {}
	for _, loan in pairs(loans) do
		local view = getView(loan)
		view.customer = Bank.getName(loan.account) or "Unknown"
		view.isOwn = loan.account == tonumber(getElementData(player, "dbid"))
		table.insert(list, view)
	end
	table.sort(list, function(a, b)
		if (a.state == "promise") ~= (b.state == "promise") then
			return b.state == "promise"
		end
		return a.next < b.next
	end)
	return list
end)

-- One week more to pay. It ends the warnings.
Bank.on("staff.wait", { "counter" }, function(player, data)
	local loan = loans[tonumber(data.id) or 0]
	if not isBanker(player) then
		return nil, "Only for the people of the bank."
	elseif not loan or loan.state ~= "open" or loan.isBusy then
		return nil, "This loan isn't open any more."
	elseif loan.account == tonumber(getElementData(player, "dbid")) then
		return nil, "Somebody else has to decide about your own loan."
	elseif loan.next - getTime() > Bank.WEEK then
		return nil, "This customer has enough time already."
	end
	loan.next, loan.warnings = getTime() + Bank.WEEK + DAY, 0
	save(loan)
	log(loan, "ONE WEEK MORE BY " .. tostring(exports.global:getPlayerName(player)))
	Bank.message(loan.account, ("Good news: the bank waits one week longer for your next payment (%s)."):format(getTitle(loan):lower()))
	return true
end)

---- For shops and houses. kind: "car", "house" or "business"

local function getPromise(player, kind, price)
	local account, product = tonumber(getElementData(player, "dbid")), Bank.getLoanKind(kind)
	for _, loan in pairs(loans) do
		if product and loan.account == account and loan.kind == kind and loan.state == "promise" then
			local part = math.min(loan.amount, math.floor(price * product.share))
			if part >= MIN_AMOUNT then
				return loan, part
			end
		end
	end
	return nil, 0
end

function canPayPurchase(player, kind, price)
	price = math.floor(tonumber(price) or 0)
	local _, part = getPromise(player, kind, price)
	return price > 0 and hasBankMoney(player, price - part)
end

-- Takes the money from the account, without the part that a loan pays. Returns whether it worked, and that part.
-- Call finishPurchase or cancelPurchase afterwards.
function payPurchase(player, kind, price)
	price = math.floor(tonumber(price) or 0)
	local loan, part = getPromise(player, kind, price)
	if price < 1 or not takeBankMoney(player, price - part) then
		return false, part
	end
	bought[player] = { loan = loan, part = part, price = price }
	return true, part
end

-- object: the ID of the car or the property. name: for the letters of the bank
function finishPurchase(player, object, name)
	local entry = bought[player]
	bought[player] = nil
	local loan = entry and entry.loan
	if not loan or loan.state ~= "promise" then
		return false
	end
	loan.state, loan.amount, loan.object, loan.name, loan.price = "open", entry.part, tonumber(object), utf8.sub(tostring(name), 1, 90), entry.price
	loan.remaining = getTotal(loan)
	loan.payment, loan.next = math.ceil(loan.remaining / loan.weeks), getTime() + Bank.WEEK
	loans[loan.id] = loan
	save(loan)
	addBankTransactionLog(0, loan.account, entry.part, LOANS, getTitle(loan), loan.name)
	log(loan, ("PAID %s OF %s FOR %s %d"):format(Bank.format(entry.part), Bank.format(entry.price), loan.kind, loan.object))
	Bank.message(loan.account, ("The bank paid %s of the %s for %s. You pay %s each week, %d times."):format(Bank.format(entry.part), Bank.format(entry.price), loan.name, Bank.format(loan.payment), loan.weeks))
	return true
end

function cancelPurchase(player)
	local entry = bought[player]
	bought[player] = nil
	return entry ~= nil and giveBankMoney(player, entry.price - entry.part)
end

addEventHandler("onPlayerQuit", root, function()
	bought[source] = nil
end)

-- Whether the bank still gets money for this. kind: "car" or "property". Then it can't be sold.
function hasLoan(kind, object)
	object = tonumber(object)
	for _, loan in pairs(loans) do
		if loan.object == object and loan.object ~= 0 and (loan.kind == "car") == (kind == "car") and loan.state == "open" then
			return true
		end
	end
	return false
end
