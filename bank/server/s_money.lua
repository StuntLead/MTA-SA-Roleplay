--[[
	The money on the accounts. The exported functions work with the element of a player or a faction (a team), and
	Bank.change with every account, also when its owner is offline.

	The money of a player is in the element data "bankmoney", the one of a faction in "money".
]]

mysql = exports.mysql -- also for s_atm_management.lua

function setElementDataEx(element, key, value, isSynced, isNeverSynced)
	exports.anticheat:changeProtectedElementDataEx(element, key, tonumber(value) or value, isSynced or false, isNeverSynced or false)
	return true
end

local function execute(text, ...)
	return dbExec(exports.mysql:getConn("mta"), text, ...)
end

addEventHandler("onResourceStart", resourceRoot, function()
	execute("DELETE FROM `wiretransfers` WHERE `time` < NOW() - INTERVAL ? DAY", Bank.DAYS)
end)

---- With elements

local function readAmount(amount)
	return math.floor(math.abs(tonumber(amount) or 0))
end

-- Changes the money of a player or a faction by this much, or sets it.
local function store(holder, amount, isSet)
	local isPlayer = getElementType(holder) == "player"
	local key = isPlayer and "bankmoney" or "money"
	local value = isSet and amount or (tonumber(getElementData(holder, key)) or 0) + amount
	setElementDataEx(holder, key, value, true)
	local id = getElementData(holder, isPlayer and "dbid" or "id")
	local change = isSet and "= ?" or (isPlayer and "= `bankmoney` + ?" or "= `bankbalance` + ?")
	return execute(isPlayer and "UPDATE `characters` SET `bankmoney` " .. change .. " WHERE `id` = ?" or "UPDATE `factions` SET `bankbalance` " .. change .. " WHERE `id` = ?", amount, id)
end

function hasBankMoney(holder, amount)
	return (tonumber(getElementData(holder, getElementType(holder) == "player" and "bankmoney" or "money")) or 0) >= readAmount(amount)
end

-- isForced: also when there isn't enough
function takeBankMoney(holder, amount, isForced)
	if not isForced and not hasBankMoney(holder, amount) then
		return false, "Lack of money in bank"
	end
	return store(holder, -readAmount(amount))
end

function giveBankMoney(holder, amount)
	if isElement(holder) then
		return store(holder, readAmount(amount))
	end
end

function setBankMoney(holder, amount)
	return store(holder, readAmount(amount), true)
end

---- With accounts

-- The player or the faction of an account, or nothing when the owner is offline
function Bank.getHolder(account)
	if account < 0 then
		return exports.pool:getElement("team", -account) or nil
	end
	local player = exports.global:getPlayerFromCharacterID(account)
	return player and getElementData(player, "loggedin") == 1 and player or nil
end

function Bank.getName(account)
	account = tonumber(account)
	if not account or account == 0 then
		return
	elseif account < 0 then
		return exports.factions:getFactionName(-account) or nil
	end
	local name = exports.cache:getCharacterNameFromID(account)
	return name and tostring(name):gsub("_", " ") or nil
end

-- change: "plus", "minus" or nothing to set it. The first value was the player who does it.
function updateBankMoney(_, account, amount, change)
	account = tonumber(account)
	if not account or not tonumber(amount) then
		return false
	end
	amount = readAmount(amount)
	local holder = Bank.getHolder(account)
	if holder then
		if not change then
			return setBankMoney(holder, amount)
		end
		return (change == "minus" and takeBankMoney or giveBankMoney)(holder, amount)
	elseif account < 0 then
		return false
	elseif not change then
		return execute("UPDATE `characters` SET `bankmoney` = ? WHERE `id` = ?", amount, account)
	end
	return execute("UPDATE `characters` SET `bankmoney` = `bankmoney` + ? WHERE `id` = ?", change == "minus" and -amount or amount, account)
end

-- Adds this much, or takes it when it's negative. Returns whether it worked, taking needs enough money.
-- Uses Bank.query, so call it only from something that Bank.start runs.
function Bank.change(account, amount)
	local holder = Bank.getHolder(account)
	if holder then
		return (amount < 0 and takeBankMoney or giveBankMoney)(holder, amount) and true or false
	elseif account < 0 then
		return false
	end
	local _, count = Bank.query("UPDATE `characters` SET `bankmoney` = `bankmoney` + ? WHERE `id` = ? AND `bankmoney` + ? >= 0", amount, account, amount)
	return count == 1
end

-- The same rule as for Bank.change
function Bank.getBalance(account)
	local holder = Bank.getHolder(account)
	if holder then
		return tonumber(getElementData(holder, account < 0 and "money" or "bankmoney")) or 0
	end
	local rows = Bank.query("SELECT `bankmoney` FROM `characters` WHERE `id` = ?", account)
	return rows and rows[1] and tonumber(rows[1].bankmoney) or 0
end

-- Money for the bank itself
function Bank.earn(account, amount, reason)
	local faction = Bank.getHolder(-Bank.FACTION)
	if faction and amount > 0 then
		giveBankMoney(faction, amount)
		addBankTransactionLog(account, -Bank.FACTION, amount, 2, reason)
	end
end

---- Bookings

--[[
	Accounts are IDs of characters, or negative IDs of factions. The types are in g_bank.lua, and the amount should be
	positive. Everything after "kind" can be left out.
]]
function addBankTransactionLog(from, to, amount, kind, reason, details, fromCard, toCard)
	amount, kind = tonumber(amount), tonumber(kind)
	if not amount or not kind or from == to then
		return false
	end
	local columns, marks, values = { "`amount`", "`type`" }, { "?", "?" }, { amount, kind }
	local function add(column, value)
		if value then
			table.insert(columns, "`" .. column .. "`")
			table.insert(marks, "?")
			table.insert(values, value)
		end
	end
	add("from", from)
	add("to", to)
	add("reason", reason)
	add("details", details)
	add("from_card", fromCard)
	add("to_card", toCard)
	return execute("INSERT INTO `wiretransfers` (" .. table.concat(columns, ", ") .. ") VALUES (" .. table.concat(marks, ", ") .. ")", unpack(values))
end
