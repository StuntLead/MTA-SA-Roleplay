-- Stevie: sells packages with a gun by phone. Nobody knows what is in a package until they have picked it up.
-- He hides it somewhere in the city, and the customer leaves the money there.

local BAG_MODEL = 2919
local CHECK_INTERVAL = 5000

local orders = {} -- [player] = { id = character, package, prize, spot, bag, expires }
local lastSpot

local function formatDuration(seconds)
	local minutes = math.ceil(seconds / 60)
	if minutes < 60 then
		return minutes == 1 and "1 minute" or minutes .. " minutes"
	end
	local hours = math.floor(minutes / 60)
	minutes = minutes % 60
	return (hours == 1 and "1 hour" or hours .. " hours") .. (minutes > 0 and " and " .. (minutes == 1 and "1 minute" or minutes .. " minutes") or "")
end

local function isCustomer(player, package)
	if package.customers == "everyone" then
		return true
	end
	for faction, member in pairs(getElementData(player, "faction") or {}) do
		local factionType = exports.factions:getFactionType(faction)
		if (factionType == 0 or factionType == 1) and (package.customers == "gang" or member.leader) then
			return true
		end
	end
	return false
end

---- What is in a package

-- After too many common prizes in a row, a common one isn't possible.
local function rollPrize(package, badLuck)
	local possible, total = {}, 0
	for rarity = badLuck >= Dealers.BAD_LUCK and 2 or 1, #package.prizes do
		for _, prize in ipairs(package.prizes[rarity]) do
			table.insert(possible, prize)
			total = total + prize.chance
		end
	end
	local number = math.random() * total
	for _, prize in ipairs(possible) do
		number = number - prize.chance
		if number < 0 then
			return prize
		end
	end
	return possible[#possible]
end

-- Where a prize is in the list of its package.
local function findPrize(package, wanted)
	for rarity, prizes in ipairs(package.prizes) do
		for index, prize in ipairs(prizes) do
			if prize == wanted then
				return rarity, index
			end
		end
	end
end

-- The items of a prize: { { item, value }, ... }
local function getItems(player, prize)
	local character = getElementData(player, "dbid")
	local items = {}
	if prize.weapon then
		local serial = exports.global:createWeaponSerial(5, character, character)
		table.insert(items, { 115, prize.weapon .. ":" .. serial .. ":" .. Dealers.WEAPONS[prize.weapon] .. ":0" })
		for _ = 1, prize.boxes or 0 do
			local ammo, ammoId = exports.weapon:getAmmoForWeapon(prize.weapon)
			local boxSerial = exports.global:createWeaponSerial(5, character, character)
			table.insert(items, { 116, ammoId .. ":" .. ammo.rounds .. ":" .. boxSerial })
		end
	end
	for _, name in ipairs(prize.gear or {}) do
		local gear = Dealers.GEAR[name]
		local value = gear.value and gear.value:gsub("00000", tostring(math.random(10000, 99999))) or 1
		table.insert(items, { gear.item, value })
	end
	return items
end

local function hasSpace(player, items)
	local weight = exports["item-system"]:getCarriedWeight(player)
	for _, item in ipairs(items) do
		weight = weight + exports["item-system"]:getItemWeight(item[1], item[2])
	end
	return weight <= exports["item-system"]:getMaxWeight(player)
end

---- Orders

local function showOrder(player)
	local order = orders[player]
	triggerClientEvent(player, "dealers:order", resourceRoot, order and {
		name = order.package.name, price = order.package.price, area = order.area, bag = order.bag,
		seconds = order.expires - Dealers.getTime(),
	})
end

local function endOrder(player)
	if isElement(orders[player].bag) then
		destroyElement(orders[player].bag)
	end
	orders[player] = nil
	if isElement(player) then
		showOrder(player)
	end
end

local function pickSpot()
	local free = {}
	for index in ipairs(Dealers.SPOTS) do
		local isUsed = index == lastSpot
		for _, order in pairs(orders) do
			isUsed = isUsed or order.spot == index
		end
		if not isUsed then
			free[#free + 1] = index
		end
	end
	lastSpot = free[math.random(math.max(1, #free))]
	return lastSpot
end

local function placeOrder(player, package)
	local spot = pickSpot()
	if not spot then
		return false
	end
	local x, y, z = unpack(Dealers.SPOTS[spot])
	-- The game of every player puts it on the ground when they come close.
	local bag = createObject(BAG_MODEL, x, y, z - 0.5, 0, 0, math.random(360))
	setElementCollisionsEnabled(bag, false)
	setElementFrozen(bag, true)
	orders[player] = {
		id = getElementData(player, "dbid"), package = package, prize = rollPrize(package, Dealers.getRecord(player, "stevie").badLuck),
		spot = spot, bag = bag, area = getZoneName(x, y, z), expires = Dealers.getTime() + Dealers.ORDER_TIME,
	}
	showOrder(player)
	return orders[player]
end

local function missOrder(player)
	local record = Dealers.getRecord(player, "stevie")
	record.deals = math.max(0, record.deals - 1)
	record.nextOrder = Dealers.getTime() + Dealers.WAIT_MISSED
	Dealers.save(player, "stevie")
	endOrder(player)
	outputChatBox("You didn't pick up the package in time. Stevie trusts you less now.", player, 255, 194, 14)
end

setTimer(function()
	for player, order in pairs(orders) do
		if getElementData(player, "loggedin") ~= 1 or getElementData(player, "dbid") ~= order.id then
			endOrder(player) -- playing another character now
		elseif Dealers.getTime() >= order.expires then
			missOrder(player)
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	if orders[source] then
		endOrder(source)
	end
end)

---- The phone call. phone asks this for every call to his number.

local function getOffer(player)
	local offers, words = {}, {}
	for _, package in ipairs(Dealers.PACKAGES) do
		if isCustomer(player, package) then
			table.insert(offers, package.name .. ", $" .. exports.global:formatMoney(package.price))
			table.insert(words, "/p " .. package.say)
		end
	end
	return table.concat(offers, ". "), table.concat(words, ", ")
end

local function findPackage(message)
	message = message:lower()
	for index = #Dealers.PACKAGES, 1, -1 do -- backwards, because "gang leader" means the one for leaders
		local package = Dealers.PACKAGES[index]
		if message:find(package.say, 1, true) or message:gsub("[,%.%s]", ""):find(tostring(package.price), 1, true) then
			return package
		end
	end
end

-- message is false when the call starts. Returns what Stevie says, whether he stays on the phone, and a hint for the player.
function answerStevieCall(player, message)
	local record = Dealers.getRecord(player, "stevie")
	if not Dealers.isReady() then
		return "Not now. Try again later.", false
	elseif not record or Dealers.isPolice(player) then
		return "Wrong number, pal.", false
	elseif orders[player] then
		return "Why are you still talking to me? Your bag is in " .. orders[player].area .. ". Go!", false
	end
	local wait = record.nextOrder - Dealers.getTime()
	if wait > 0 then
		return "I've got nothing for you right now. Try me again in " .. formatDuration(wait) .. ".", false
	end

	local offer, words = getOffer(player)
	if not message then
		return "Yeah, it's Stevie. Here's what I've got. " .. offer .. ". Which one?", true, "Say which package you want: " .. words
	end
	local package = findPackage(message)
	if not package then
		return "Speak clearly. " .. offer .. ".", true, "Say which package you want: " .. words
	elseif not isCustomer(player, package) then
		return "That one's not for you. " .. offer .. ".", true, "Say which package you want: " .. words
	end
	local order = placeOrder(player, package)
	if not order then
		return "All my spots are taken. Try me again later.", false
	end
	exports.logs:dbLog(player, 36, player, "ordered a " .. package.name .. " from Stevie")
	return "Alright. Look for a bag in " .. order.area .. ". Bring cash and leave it there. You've got " .. formatDuration(Dealers.ORDER_TIME) .. ", then it's gone.", false,
		"The place is on your map. Leave $" .. exports.global:formatMoney(package.price) .. " there and take the bag."
end

---- Picking it up

addEvent("dealers:take", true)
addEventHandler("dealers:take", resourceRoot, function()
	local player = client
	local order = player and orders[player]
	if not order or getElementData(player, "dbid") ~= order.id or not Dealers.canDeal(player) then
		return
	end
	local x, y, z = getElementPosition(player)
	local spot = Dealers.SPOTS[order.spot]
	if getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 or math.abs(z - spot[3]) > 5
		or getDistanceBetweenPoints2D(x, y, spot[1], spot[2]) > Dealers.TAKE_DISTANCE + 1 then
		return
	elseif Dealers.isPolice(player) then
		outputChatBox("Not while you are on duty.", player, 255, 0, 0)
		return
	end

	local package = order.package
	local rarity, index = findPrize(package, order.prize)
	local items = getItems(player, order.prize)
	if not exports.global:hasMoney(player, package.price) then
		outputChatBox("You need $" .. exports.global:formatMoney(package.price) .. " in cash to leave here.", player, 255, 0, 0)
		return
	elseif not hasSpace(player, items) then
		outputChatBox("You can't carry the bag, your inventory is too full.", player, 255, 0, 0)
		return
	elseif not exports.global:takeMoney(player, package.price) then
		return
	end

	local record = Dealers.getRecord(player, "stevie")
	local wasTrusted = record.deals >= Dealers.TRUSTED
	record.deals = record.deals + 1
	record.badLuck = rarity == 1 and record.badLuck + 1 or 0
	record.lastDeal = Dealers.getTime()
	local isTrusted = record.deals >= Dealers.TRUSTED
	record.nextOrder = record.lastDeal + (isTrusted and Dealers.WAIT_TRUSTED or Dealers.WAIT)
	Dealers.save(player, "stevie")
	endOrder(player)

	for _, item in ipairs(items) do
		local isGiven, reason = exports["item-system"]:giveItem(player, item[1], item[2])
		if not isGiven then
			outputDebugString("[Illegal NPCs] " .. getPlayerName(player) .. " didn't get item " .. item[1] .. " of a package: " .. tostring(reason), 1)
		end
		exports.logs:dbLog(player, 36, player, "got from Stevie (" .. package.name .. ") - item " .. item[1] .. ": " .. item[2])
	end

	setPedAnimation(player, "BOMBER", "BOM_Plant", 2000, false, false, false, false)
	exports.global:sendLocalMeAction(player, "leaves some cash on the ground and takes a bag.")
	triggerClientEvent(player, "dealers:reveal", resourceRoot, package.say, rarity, index)
	if isTrusted and not wasTrusted then
		outputChatBox("Stevie trusts you now. He'll have a package for you every " .. formatDuration(Dealers.WAIT_TRUSTED) .. ".", player, 0, 255, 0)
	end
	Dealers.maybeTip(package.tip, "an illegal gun deal", order.area)
end)
