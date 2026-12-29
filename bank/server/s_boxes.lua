--[[
	Deposit boxes in the vault. A box is an element of the type "bank-box" while its owner uses it, so the item-system can
	move things into it. The rent is taken from the account each week. A box that isn't paid stays closed, but nothing
	inside is ever lost.
]]

local BOX_BOOKING = 19
local CHECK_INTERVAL = 10 * 60 * 1000
local BLOCKED = { [Bank.CARD_ITEM] = "Keep your bank card with you.", [134] = "Pay money in at the counter." }

local opened = {} -- [player] = the element of the box

local function getTime()
	return getRealTime().timestamp
end

local function readBox(row)
	return row and { id = tonumber(row.id), account = tonumber(row.account), size = tonumber(row.size), paidUntil = tonumber(row.paid_until) } or nil
end

local function getBox(account)
	local rows = Bank.query("SELECT * FROM `bank_boxes` WHERE `account` = ?", account)
	return rows and readBox(rows[1])
end

local function close(player)
	if isElement(opened[player]) then
		destroyElement(opened[player])
	end
	opened[player] = nil
end
addEventHandler("onPlayerQuit", root, function() close(source) end)

local function open(player, box)
	local element = opened[player]
	if not isElement(element) or getElementData(element, "dbid") ~= box.id then
		close(player)
		element = createElement("bank-box")
		setElementData(element, "dbid", box.id, false)
		opened[player] = element
	end
	setElementData(element, "weight", Bank.BOXES[box.size].weight, false)
	return element
end

local function getContents(element)
	local list = {}
	for slot, item in ipairs(exports["item-system"]:getItems(element) or {}) do
		list[slot] = { item[1], item[2], item[5] }
	end
	return list
end

local function describe(player, account)
	local box = getBox(account)
	if not box then
		return { isInVault = Bank.isInVault(player) }
	end
	local result = { id = box.id, size = box.size, paidUntil = box.paidUntil, isLate = box.paidUntil < getTime(), isInVault = Bank.isInVault(player), balance = Bank.getBalance(account) }
	if not isElement(player) then
		return result
	end
	local element = open(player, box)
	result.weight = exports["item-system"]:getCarriedWeight(element) or 0
	result.count = #(exports["item-system"]:getItems(element) or {})
	if result.isInVault and not result.isLate then
		result.items = getContents(element)
	end
	return result
end

Bank.on("box", { "counter" }, function(player, _, account)
	if account < 0 then
		return nil, "Only persons can rent a box."
	end
	return describe(player, account)
end)

-- The rent goes to the people of the bank.
local function pay(account, amount, reason)
	if not Bank.change(account, -amount) then
		return false
	end
	local faction = Bank.getHolder(-Bank.FACTION)
	if faction then
		giveBankMoney(faction, amount)
	end
	addBankTransactionLog(account, faction and -Bank.FACTION or 0, amount, BOX_BOOKING, "Deposit box", reason)
	return true
end

Bank.onMoney("box.rent", { "counter" }, function(player, data, account)
	local product = Bank.BOXES[tonumber(data.size) or 0]
	if account < 0 or not product then
		return nil, "Choose a box."
	end
	local box = getBox(account)
	if box then
		-- another size: only the difference for the rest of the paid time
		if box.size == tonumber(data.size) then
			return nil, "That is your box already."
		elseif box.paidUntil < getTime() then
			return nil, "Pay the rent of your box first."
		end
		local element = open(player, box)
		if (exports["item-system"]:getCarriedWeight(element) or 0) > product.weight then
			return nil, "Your things don't fit into the smaller box."
		end
		local difference = math.ceil((product.price - Bank.BOXES[box.size].price) * (box.paidUntil - getTime()) / Bank.WEEK)
		if difference > 0 and not pay(account, difference, "Bigger box") then
			return nil, "There isn't enough money on the account."
		end
		Bank.query("UPDATE `bank_boxes` SET `size` = ? WHERE `id` = ?", data.size, box.id)
	else
		if not pay(account, product.price, "First week") then
			return nil, "There isn't enough money on the account."
		end
		local _, count = Bank.query("INSERT INTO `bank_boxes` (`account`, `size`, `paid_until`) VALUES (?, ?, ?)", account, data.size, getTime() + Bank.WEEK)
		if count ~= 1 then
			Bank.change(account, product.price)
			return nil, "The bank couldn't open a box. You have your money back."
		end
	end
	return describe(player, account)
end)

-- Pays one more week in advance, or everything that is late.
Bank.onMoney("box.pay", { "counter" }, function(player, _, account)
	local box = getBox(account)
	if not box then
		return nil, "You have no box."
	end
	local price, now = Bank.BOXES[box.size].price, getTime()
	if box.paidUntil + Bank.WEEK > now + Bank.BOX_WEEKS * Bank.WEEK then
		return nil, "You can pay " .. Bank.BOX_WEEKS .. " weeks in advance."
	elseif not pay(account, price, "One week") then
		return nil, "There isn't enough money on the account."
	end
	Bank.query("UPDATE `bank_boxes` SET `paid_until` = ? WHERE `id` = ?", math.max(box.paidUntil, now) + Bank.WEEK, box.id)
	return describe(player, account)
end)

Bank.onMoney("box.leave", { "counter" }, function(player, _, account)
	local box = getBox(account)
	if not box then
		return nil, "You have no box."
	elseif #(exports["item-system"]:getItems(open(player, box)) or {}) > 0 then
		return nil, "Take your things out first."
	end
	close(player)
	Bank.query("DELETE FROM `bank_boxes` WHERE `id` = ?", box.id)
	return describe(player, account)
end)

-- slot, item, value: what the player has seen, so that nothing else is moved by accident. isIn: into the box
Bank.onMoney("box.move", { "counter" }, function(player, data, account)
	local box = getBox(account)
	if not box or not Bank.isInVault(player) then
		return nil, "Go into the vault to open your box."
	elseif box.paidUntil < getTime() then
		return nil, "Your box is closed until the rent is paid."
	end
	local element = open(player, box)
	local from, to = data.isIn and player or element, data.isIn and element or player
	local slot = tonumber(data.slot) or 0
	local item = (exports["item-system"]:getItems(from) or {})[slot]
	if not item or item[1] ~= data.item or tostring(item[2]) ~= tostring(data.value) then
		return nil, "This has just changed. Look again."
	elseif data.isIn and BLOCKED[item[1]] then
		return nil, BLOCKED[item[1]]
	elseif not exports["item-system"]:hasSpaceForItem(to, item[1], item[2], item[5]) then
		return nil, data.isIn and "Your box is full." or "You can't carry that much."
	end
	local isMoved, problem = exports["item-system"]:moveItem(from, to, slot)
	if isMoved == false then
		return nil, type(problem) == "string" and problem or "This can't be moved."
	end
	exports.logs:dbLog(player, 25, player, ("%s BOX %d: %s (%s)"):format(data.isIn and "PUT INTO" or "TOOK FROM", box.id, exports["item-system"]:getItemName(item[1], item[2], item[5]) or item[1], tostring(item[2])))
	return describe(player, account)
end)

---- Rent

-- Call it only from something that Bank.start runs.
function Bank.collectRent()
	local now = getTime()
	for _, row in ipairs(Bank.query("SELECT * FROM `bank_boxes` WHERE `paid_until` < ?", now) or {}) do
		local box = readBox(row)
		local price = Bank.BOXES[box.size].price
		if pay(box.account, price, "One week") then
			Bank.query("UPDATE `bank_boxes` SET `paid_until` = ? WHERE `id` = ?", now + Bank.WEEK, box.id)
		elseif now - box.paidUntil < CHECK_INTERVAL / 1000 * 1.5 then
			Bank.message(box.account, ("The rent of your deposit box %d (%s) wasn't paid, there isn't enough money on your account. The box stays closed until it is paid. Nothing inside is lost."):format(box.id, Bank.format(price)))
		end
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(function()
		Bank.start(Bank.collectRent)
	end, CHECK_INTERVAL, 0)
end)
