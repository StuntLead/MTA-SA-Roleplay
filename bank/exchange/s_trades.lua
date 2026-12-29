--[[
	What players own: shares, and bets on falling prices. Everything is kept in memory and saved after each change. The money
	comes from the bank account of the character, also in the building.

	A bet works like this: somebody puts in the price of ten shares. For each dollar that the price falls, the bet is worth ten
	dollars more, and for each dollar that it rises ten dollars less. When the price has doubled, the money is gone.
]]

local PAYOUT_CHECK = 60000
local FEE_BOOKING = 10 * 60000

local owned = {} -- [account] = { [index of the company] = { count, paid, kept, next, betCount, betPaid } }
local fees = 0 -- since the last booking

local function now()
	return getRealTime().timestamp
end

local function execute(text, ...)
	return dbExec(exports.mysql:getConn("mta"), text, ...)
end

local function tell(account, text)
	local player = Bank.getHolder(account)
	if player then
		exports.hud:sendBottomNotification(player, Exchange.NAME, text)
	end
end

---- Keeping it

-- Called while the exchange opens, inside of Bank.start. Returns whether it worked.
function Exchange.loadShares()
	local rows = Bank.query("SELECT * FROM `stock_shares`")
	for _, row in ipairs(rows or {}) do
		local account, index = tonumber(row.account), Exchange.INDEX[row.brand]
		if index then
			owned[account] = owned[account] or {}
			owned[account][index] = {
				count = tonumber(row.count), paid = tonumber(row.paid), kept = tonumber(row.kept), next = tonumber(row.next_payout),
				betCount = tonumber(row.bet_count), betPaid = tonumber(row.bet_paid),
			}
		end
	end
	return rows ~= nil
end

local function get(account, index)
	return owned[account] and owned[account][index] or { count = 0, paid = 0, kept = 0, next = 0, betCount = 0, betPaid = 0 }
end

local function save(account, index, share)
	local id = Exchange.BRANDS[index].id
	if share.count == 0 and share.betCount == 0 then
		if owned[account] then
			owned[account][index] = nil
		end
		return execute("DELETE FROM `stock_shares` WHERE `account` = ? AND `brand` = ?", account, id)
	end
	owned[account] = owned[account] or {}
	owned[account][index] = share
	execute("REPLACE INTO `stock_shares` (`account`, `brand`, `count`, `paid`, `kept`, `next_payout`, `bet_count`, `bet_paid`) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
		account, id, share.count, share.paid, share.kept, share.next, share.betCount, share.betPaid)
end

-- What the shares and bets of somebody are worth now
function Exchange.getWorth(account)
	local sum = 0
	for index, share in pairs(owned[account] or {}) do
		local price = Exchange.getPrice(index)
		sum = sum + Exchange.getValue(share.count, price) + Exchange.getBetValue(share.betCount, share.betPaid, price)
	end
	return sum
end

-- For the window: a list of { index, count, paid, kept, next, betCount, betPaid }
function Exchange.getShares(account)
	local list = {}
	for index, share in pairs(owned[account] or {}) do
		table.insert(list, { index, share.count, share.paid, share.kept, share.next, share.betCount, share.betPaid })
	end
	return list
end

---- Trading

local function payFee(amount)
	local government = Bank.getHolder(-Exchange.GOVERNMENT)
	if government and amount > 0 then
		giveBankMoney(government, amount)
		fees = fees + amount
	end
end

-- One booking for many small fees
local function bookFees()
	if fees > 0 then
		addBankTransactionLog(0, -Exchange.GOVERNMENT, fees, Exchange.KIND, "Fees of the stock exchange")
		fees = 0
	end
end
setTimer(bookFees, FEE_BOOKING, 0)
addEventHandler("onResourceStop", resourceRoot, bookFees)

-- Takes money out of a part of the shares: how much of "paid" belongs to this many of them
local function getPart(paid, count, all)
	return count == all and paid or math.floor(paid * count / all + 0.5)
end

local ACTIONS = {}

local function putIn(account, share, cost)
	if share.paid + share.betPaid + cost > Exchange.LIMIT then
		return "You can put at most " .. Bank.format(Exchange.LIMIT) .. " into one company."
	elseif not Bank.change(account, -(cost + Exchange.getFee(cost))) then
		return "There isn't enough money on your bank account."
	end
end

-- Each action changes "share" and returns the money that moved, whether it goes out, a text for the bank, and the profit. Or
-- nothing and the problem.
function ACTIONS.buy(account, brand, share, count, price)
	local cost = Exchange.getCost(count, price)
	local problem = putIn(account, share, cost)
	if problem then
		return nil, problem
	end
	if share.count == 0 then
		share.kept, share.next = count, now() + Exchange.WEEK
	end
	share.count, share.paid = share.count + count, share.paid + cost
	return cost, true, "Bought %d shares of %s"
end

function ACTIONS.sell(account, brand, share, count, price)
	if count > share.count then
		return nil, "You don't have so many shares."
	end
	local value, paid = Exchange.getValue(count, price), getPart(share.paid, count, share.count)
	share.count, share.paid = share.count - count, share.paid - paid
	share.kept = math.min(share.kept, share.count)
	return value, false, "Sold %d shares of %s", value - Exchange.getFee(value) - paid
end

function ACTIONS.bet(account, brand, share, count, price)
	local cost = Exchange.getCost(count, price)
	local problem = putIn(account, share, cost)
	if problem then
		return nil, problem
	end
	share.betCount, share.betPaid = share.betCount + count, share.betPaid + cost
	return cost, true, "Bet on a falling price, %d x %s"
end

function ACTIONS.close(account, brand, share, count, price)
	if count > share.betCount then
		return nil, "Your bet isn't so big."
	end
	local paid = getPart(share.betPaid, count, share.betCount)
	local value = Exchange.getBetValue(count, paid, price)
	share.betCount, share.betPaid = share.betCount - count, share.betPaid - paid
	return value, false, "Ended a bet, %d x %s", value - Exchange.getFee(value) - paid
end

Bank.onMoney("stock.trade", { "exchange" }, function(player, data, account)
	local brand, action = Exchange.BRANDS[data.brand], ACTIONS[data.action]
	local count = tonumber(data.count)
	if account ~= tonumber(getElementData(player, "dbid")) or not brand or not action then
		return nil, "This isn't possible."
	elseif not Exchange.isOpen() then
		return nil, "The stock exchange is just opening. Try it again in a moment."
	elseif not count or count < 1 or count > Exchange.MAX_COUNT or count ~= math.floor(count) then
		return nil, "How many shares?"
	end
	local price, share = Exchange.getPrice(data.brand), get(account, data.brand)
	local amount, isOut, text, profit = action(account, brand, share, count, price)
	if not amount then
		return nil, isOut
	end
	save(account, data.brand, share)
	local fee = Exchange.getFee(amount)
	payFee(fee)
	local title = text:format(count, brand.name)
	local details = ("%s each, fee %s"):format(Exchange.formatPrice(price), Bank.format(fee))
	if isOut then
		addBankTransactionLog(account, 0, amount + fee, Exchange.KIND, title, details)
	elseif amount - fee > 0 then
		Bank.change(account, amount - fee)
		addBankTransactionLog(0, account, amount - fee, Exchange.KIND, title, details)
	end
	exports.logs:dbLog(player, 25, player, "STOCKS " .. title .. " for " .. Bank.format(amount) .. " (" .. details .. ")")
	return { shares = Exchange.getShares(account), price = price, money = isOut and amount + fee or amount - fee, profit = profit }
end)

Bank.on("stock.mine", { "exchange" }, function(player, data, account)
	return { shares = Exchange.getShares(account) }
end)

Bank.on("stock.chart", { "exchange" }, function(player, data)
	if not Exchange.BRANDS[data.brand] or not Exchange.isOpen() then
		return nil, "The stock exchange is just opening. Try it again in a moment."
	end
	return Exchange.getChart(data.brand, data.range)
end)

---- What happens by itself

-- After each move of the prices: a bet is over when its money is gone.
function Exchange.checkBets()
	for account, shares in pairs(owned) do
		for index, share in pairs(shares) do
			if share.betCount > 0 and Exchange.getBetValue(share.betCount, share.betPaid, Exchange.getPrice(index)) == 0 then
				local lost = share.betPaid
				share.betCount, share.betPaid = 0, 0
				save(account, index, share)
				tell(account, ("The price of %s has doubled, so your bet is over. The %s are gone."):format(Exchange.BRANDS[index].name, Bank.format(lost)))
			end
		end
	end
end

local function payOut(account, index, share)
	local brand = Exchange.BRANDS[index]
	local amount = math.floor(share.kept * Exchange.getPrice(index) * brand.payout / 100)
	share.kept, share.next = share.count, now() + Exchange.WEEK
	save(account, index, share)
	if amount > 0 and Bank.change(account, amount) then
		addBankTransactionLog(0, account, amount, Exchange.KIND, "Weekly payout of " .. brand.name)
		tell(account, ("%s pays you %s for your shares."):format(brand.name, Bank.format(amount)))
	end
end

setTimer(function()
	if not Exchange.isOpen() then
		return
	end
	local due, time = {}, now()
	for account, shares in pairs(owned) do
		for index, share in pairs(shares) do
			if share.count > 0 and share.next <= time then
				table.insert(due, { account, index, share })
			end
		end
	end
	for _, item in ipairs(due) do
		Bank.start(function()
			payOut(unpack(item))
		end)
	end
end, PAYOUT_CHECK, 0)
