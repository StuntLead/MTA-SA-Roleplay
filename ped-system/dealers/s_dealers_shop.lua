-- The illegal NPCs: talking to them in person. Hunter and Rook sell right away, Stevie only gives his phone number.

local TALK_DISTANCE = 4
local BUSINESS_CARD = 55

local function getDealer(ped)
	if not isElement(ped) or getElementType(ped) ~= "ped" then
		return
	end
	local key, dealer = Dealers.getByType(getElementData(ped, "rpp.npc.type"))
	if key then
		return key, dealer
	end
	-- The older NPCs of gatekeepers-system only have a name.
	for otherKey, otherDealer in pairs(Dealers.LIST) do
		if getElementData(ped, "talk") and getElementData(ped, "name") == otherDealer.name then
			return otherKey, otherDealer
		end
	end
end

local function isClose(player, ped)
	local x, y, z = getElementPosition(player)
	return getElementInterior(player) == getElementInterior(ped) and getElementDimension(player) == getElementDimension(ped)
		and getDistanceBetweenPoints3D(x, y, z, getElementPosition(ped)) <= TALK_DISTANCE
end

-- The checks for everything that a player does with an NPC. Returns nothing if they can't deal now.
local function start(player, ped)
	local key, dealer = getDealer(ped)
	if not player or not key or not isClose(player, ped) or not Dealers.canDeal(player) then
		return
	elseif not Dealers.isReady() then
		Dealers.say(ped, "Not now. Come back later.")
		return
	elseif Dealers.isPolice(player) then
		Dealers.say(ped, dealer.police)
		triggerClientEvent(player, "dealers:close", resourceRoot)
		return
	end
	return key, dealer
end

local function getCard()
	return "Stevie, phone number " .. exports.phone:getSecretLine("stevie")
end

local function giveCard(player, ped)
	if exports["item-system"]:hasItem(player, BUSINESS_CARD, getCard()) then
		return
	elseif exports.global:hasSpaceForItem(player, BUSINESS_CARD, getCard()) and exports["item-system"]:giveItem(player, BUSINESS_CARD, getCard()) then
		exports.global:sendLocalMeAction(player, "takes a small card from " .. (getElementData(ped, "rpp.npc.name") or "Stevie") .. ".")
	end
	outputChatBox("Stevie's number is " .. exports.phone:getSecretLine("stevie") .. ". Call him with your phone when you want a package.", player, 255, 194, 14)
end

local function showGoods(player, ped, key, line)
	triggerClientEvent(player, "dealers:goods", ped, key, line, Dealers.getRecord(player, key).deals)
end

addEvent("dealers:talk", true)
addEventHandler("dealers:talk", root, function()
	local key, dealer = start(client, source)
	if not key then
		return
	end
	if not Dealers.getRecord(client, key) then
		triggerClientEvent(client, "dealers:introduce", source, key)
	elseif key == "stevie" then
		Dealers.say(source, "Not here. You've got my number, so use it.")
		giveCard(client, source) -- only if they have lost it
	else
		showGoods(client, source, key, dealer.greeting)
	end
end)

-- The player has said the right things in the first talk.
addEvent("dealers:meet", true)
addEventHandler("dealers:meet", root, function()
	local key, dealer = start(client, source)
	if not key or Dealers.getRecord(client, key) then
		return
	end
	Dealers.meet(client, key)
	if key == "stevie" then
		Dealers.say(source, "Fine. Here's my number. You call, you say what you want, and I tell you where to find it.")
		giveCard(client, source)
	else
		showGoods(client, source, key, "Alright. Here's what I've got. Cash only.")
	end
end)

local function getArea(ped)
	if getElementInterior(ped) ~= 0 or getElementDimension(ped) ~= 0 then
		return "the city"
	end
	return getZoneName(getElementPosition(ped))
end

addEvent("dealers:buy", true)
addEventHandler("dealers:buy", root, function(index)
	local key, dealer = start(client, source)
	local record = key and Dealers.getRecord(client, key)
	local good = record and dealer.goods and dealer.goods[index]
	if not good then
		return
	elseif record.deals < good.trust then
		showGoods(client, source, key, "I don't know you well enough for that.")
		return
	elseif not exports.global:hasMoney(client, good.price) then
		showGoods(client, source, key, "Come back when you have the cash.")
		return
	elseif not exports.global:hasSpaceForItem(client, good.item, 1) then
		showGoods(client, source, key, "Your pockets are full. Get rid of something first.")
		return
	elseif not exports.global:takeMoney(client, good.price) then
		return
	end
	local isGiven = exports["item-system"]:giveItem(client, good.item, 1)
	if not isGiven then
		exports.global:giveMoney(client, good.price)
		showGoods(client, source, key, "Something's wrong. Try again.")
		return
	end

	exports.global:sendLocalMeAction(client, "quickly takes something from " .. (getElementData(source, "rpp.npc.name") or dealer.name) .. ".")
	outputChatBox("You bought " .. good.name .. " for $" .. exports.global:formatMoney(good.price) .. ".", client, 0, 255, 0)
	exports.logs:dbLog(client, 36, client, "bought from " .. dealer.name .. " - " .. good.name)

	local now = Dealers.getTime()
	if now - record.lastDeal >= Dealers.DEAL_PAUSE then
		record.deals = record.deals + 1
		record.lastDeal = now
		Dealers.save(client, key)
		for _, other in ipairs(dealer.goods) do
			if other.trust == record.deals then
				outputChatBox(dealer.name .. " trusts you more now. He also sells you " .. other.name .. ".", client, 0, 255, 0)
			end
		end
	end
	showGoods(client, source, key, dealer.thanks)
	Dealers.maybeTip(dealer.tip, key == "rook" and "a drug deal" or "somebody selling tools for burglars", getArea(source))
end)
