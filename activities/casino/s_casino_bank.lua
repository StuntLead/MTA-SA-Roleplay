-- The money of the casino. Bets are paid in cash, the Government is the bank.

Bank = {}

local FLUSH_INTERVAL = 10 * 60 * 1000 -- one line in the finances of the Government for all bets of ten minutes
local TRANSACTION_TYPE = 6

local pending = 0 -- not yet in the bank account of the Government
local reserved = {} -- [game ID] = the most that this table may have to pay
local total = { bets = 0, wins = 0 } -- since the start of the resource

Bank.isOpen = true

local function getGovernment()
	return exports.factions:getFactionFromID(Casino.BANK_FACTION) or nil
end

local function getBalance()
	local government = getGovernment()
	return government and (tonumber(getElementData(government, "money")) or 0) + pending or 0
end

-- Random numbers that can't be guessed from the ones before
local seed = hash("sha256", getTickCount() .. getRealTime().timestamp .. math.random())
function Bank.random(highest)
	seed = hash("sha256", seed .. getTickCount() .. math.random())
	return tonumber(seed:sub(1, 8), 16) % highest + 1
end

-- Keeps the money for the most that a table may have to pay. Fails when the bank couldn't pay all tables then.
-- stake: what the player pays for it, isForced: for a hand that is already being played
function Bank.reserve(gameID, highestPayout, stake, isForced)
	local sum = highestPayout
	for id, amount in pairs(reserved) do
		if id ~= gameID then
			sum = sum + amount
		end
	end
	if not isForced and highestPayout > (reserved[gameID] or 0) and getBalance() + (stake or 0) < sum then
		return false
	end
	reserved[gameID] = highestPayout > 0 and highestPayout or nil
	return true
end

function Bank.getReserved(gameID)
	return reserved[gameID] or 0
end

function Bank.takeBet(player, amount)
	if not exports.global:hasMoney(player, amount) or not exports.global:takeMoney(player, amount) then
		return false
	end
	pending = pending + amount
	total.bets = total.bets + amount
	return true
end

-- Pays the character that made the bet, also when the player has left in the meantime.
function Bank.pay(player, characterID, amount, isRefund)
	if amount <= 0 then
		return
	end
	if isElement(player) and getElementData(player, "loggedin") == 1 and getElementData(player, "dbid") == characterID then
		exports.global:giveMoney(player, amount)
	else
		exports.mysql:query_free("UPDATE characters SET money = money + " .. math.floor(amount) .. " WHERE id = " .. tonumber(characterID))
	end
	pending = pending - amount
	if isRefund then
		total.bets = total.bets - amount
	else
		total.wins = total.wins + amount
	end
end

function Bank.flush()
	local government = getGovernment()
	if pending == 0 or not government then
		return
	end
	local account = -Casino.BANK_FACTION
	if pending > 0 then
		exports.bank:giveBankMoney(government, pending)
		exports.bank:addBankTransactionLog(nil, account, pending, TRANSACTION_TYPE, "Casino", "Income of the casino")
	else
		exports.bank:takeBankMoney(government, -pending, true) -- true: winners were paid already, so it always goes through
		exports.bank:addBankTransactionLog(account, nil, -pending, TRANSACTION_TYPE, "Casino", "Loss of the casino")
	end
	pending = 0
end
setTimer(Bank.flush, FLUSH_INTERVAL, 0)

---- /casino, for the leaders of the Government and higher staff

local LEADER_RANK = 15 -- the same as for /settax and /setbudget

local function canManage(player)
	local isMember, rank = exports.factions:isPlayerInFaction(player, Casino.BANK_FACTION)
	return isMember and (tonumber(rank) or 0) >= LEADER_RANK
		or exports.integration:isPlayerLeadAdmin(player) or exports.integration:isPlayerLeadScripter(player)
end

addCommandHandler("casino", function(player, _, action)
	if getElementData(player, "loggedin") ~= 1 or not canManage(player) then
		return
	end
	if action == "open" or action == "close" then
		Bank.isOpen = action == "open"
		exports.logs:dbLog(player, 25, player, "CASINO " .. action:upper())
	elseif action then
		outputChatBox("SYNTAX: /casino [open or close]", player, 255, 194, 14)
		return
	end
	local function format(amount)
		return "$" .. exports.global:formatMoney(amount)
	end
	local profit = total.bets - total.wins
	outputChatBox("The casino is " .. (Bank.isOpen and "open." or "closed. Rounds that already started are finished."), player, 255, 194, 14)
	outputChatBox("Since the last restart: " .. format(total.bets) .. " in bets, " .. format(total.wins) .. " paid to winners, "
		.. (profit >= 0 and format(profit) .. " profit." or format(-profit) .. " loss."), player, 255, 255, 255)
end)
