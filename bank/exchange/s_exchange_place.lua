--[[
	The building near Pershing Square: the way in and out, the desks, the opening bell, the bar, and the door to the VIP floor.
	Whether this door is open is in the element data "exchange:door" of this resource.
]]

local REACH = 3
local CLOSE_TIME = 6000
local LUCK_WAIT = 8000
local FORTUNES = {
	"The bull is warm. You feel rich already.", "You feel lucky. The bull doesn't promise anything.", "The bull looks at you. It knows what you paid for those shares.",
	"A bit of gold sticks to your hand. It's paint.", "Buy low, sell high. The bull has nothing to add.", "You hear a quiet 'moo'. It was probably a bus.",
	"The nose is shiny from a million broken dreams.", "Your luck went up by 0.0 %.",
}

local lastRing = -Exchange.BELL_WAIT * 1000
local drinks, touches = {}, {} -- [player] = tick
local closing -- the timer of the door

local function isNear(player, place, reach, isInside)
	local x, y, z = place[1], place[2], place[3]
	if isInside then
		if not Exchange.isInside(player) then
			return false
		end
		x, y, z = Exchange.toWorld(x, y, z)
	elseif getElementDimension(player) ~= 0 or getElementInterior(player) ~= 0 then
		return false
	end
	local playerX, playerY, playerZ = getElementPosition(player)
	return getDistanceBetweenPoints3D(playerX, playerY, playerZ, x, y, z) <= reach
end

local function canAct(player)
	return getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player)
end

local function tell(player, text)
	exports.hud:sendBottomNotification(player, Exchange.NAME, text)
end

local function move(player, x, y, z, rotation, interior, dimension)
	triggerClientEvent(player, "exchange:moved", resourceRoot, dimension ~= 0)
	setElementInterior(player, interior)
	setElementDimension(player, dimension)
	setElementPosition(player, x, y, z, true)
	setElementRotation(player, 0, 0, rotation, "default", true)
end

---- The door to the street

addEvent("exchange:enter", true)
addEventHandler("exchange:enter", resourceRoot, function(isGoingIn)
	local player = client
	if not canAct(player) then
		return
	elseif isGoingIn then
		if isNear(player, Exchange.STREET, REACH + 1) then
			local x, y, z = Exchange.toWorld(unpack(Exchange.ENTRY, 1, 3))
			move(player, x, y, z, Exchange.ENTRY[4], Exchange.INTERIOR, Exchange.DIMENSION)
		end
	elseif Exchange.isInside(player) then
		local _, _, z = getElementPosition(player)
		if isNear(player, Exchange.ENTRY, REACH, true) or z < Exchange.ORIGIN[3] - 3 then -- also who fell through the floor
			move(player, Exchange.STREET[1], Exchange.STREET[2], Exchange.STREET[3], Exchange.STREET[4], 0, 0)
		end
	end
end)

---- The window

local function open(player, session, name)
	local account = tonumber(getElementData(player, "dbid"))
	session.place = "exchange"
	Bank.openSession(player, session)
	triggerClientEvent(player, "exchange:open", resourceRoot, {
		isOnline = session.isOnline, name = name, shares = Exchange.getShares(account),
		accounts = { { id = account, name = Bank.getName(account) or "You", balance = Bank.getBalance(account) } },
	})
end

-- isOnline: with the phone
addEvent("exchange:visit", true)
addEventHandler("exchange:visit", resourceRoot, function(isOnline)
	local player = client
	if getElementData(player, "loggedin") ~= 1 or isPedDead(player) then
		return
	elseif not Exchange.isOpen() then
		return tell(player, "The stock exchange is just opening. Try it again in a moment.")
	elseif isOnline then
		return open(player, { isOnline = true })
	end
	for _, desk in ipairs(Exchange.DESKS) do
		if isNear(player, desk, desk[5] + 1, true) then
			local x, y, z = getElementPosition(player)
			return open(player, { x = x, y = y, z = z, interior = Exchange.INTERIOR, dimension = Exchange.DIMENSION }, desk.name)
		end
	end
end)

---- The VIP floor

local function setDoor(isOpen)
	if isTimer(closing) then
		killTimer(closing)
	end
	setElementData(resourceRoot, "exchange:door", isOpen)
	closing = isOpen and setTimer(setDoor, CLOSE_TIME, 1, false) or nil
end

addEvent("exchange:openDoor", true)
addEventHandler("exchange:openDoor", resourceRoot, function()
	local player = client
	if not canAct(player) or not isNear(player, Exchange.VIP_DOOR, REACH, true) or not Exchange.isOpen() then
		return
	end
	local x = Exchange.toLocal(getElementPosition(player))
	local worth = Exchange.getWorth(tonumber(getElementData(player, "dbid")))
	local isStaff = exports.integration:isPlayerTrialAdmin(player) and getElementData(player, "duty_admin") == 1
	if x > Exchange.VIP_DOOR[1] or worth >= Exchange.VIP or isStaff then
		return setDoor(true)
	end
	tell(player, ("The VIP floor is for traders with %s in shares. Yours are worth %s."):format(Bank.format(Exchange.VIP), Bank.format(worth)))
end)

addEvent("exchange:drink", true)
addEventHandler("exchange:drink", resourceRoot, function(index)
	local player, drink = client, Bank.DRINKS[index]
	if not drink or not canAct(player) or not isNear(player, Exchange.BAR, 6, true) then
		return
	end
	local wait = drinks[player] and Bank.DRINK_MINUTES * 60000 - (getTickCount() - drinks[player]) or 0
	if wait > 0 then
		return tell(player, ("Goldie smiles: the next one in %d minutes."):format(math.ceil(wait / 60000)))
	elseif not exports.global:hasSpaceForItem(player, drink[1], 1) or not exports.global:giveItem(player, drink[1], 1) then
		return tell(player, "You can't carry a drink.")
	end
	drinks[player] = getTickCount()
	triggerEvent("sendAme", player, "takes a " .. drink[2]:lower() .. " from the bar.")
end)

---- The bell and the bull

addEvent("exchange:ring", true)
addEventHandler("exchange:ring", resourceRoot, function()
	local player = client
	if not canAct(player) or not isNear(player, Exchange.BELL_PLACE, REACH, true) then
		return
	end
	local wait = Exchange.BELL_WAIT - (getTickCount() - lastRing) / 1000
	if wait > 0 then
		return tell(player, ("The bell was just rung. Wait %d seconds."):format(math.ceil(wait)))
	end
	lastRing = getTickCount()
	triggerEvent("sendAme", player, "rings the opening bell.")
	local name = tostring(exports.global:getPlayerName(player) or "Somebody"):gsub("_", " ")
	for _, other in ipairs(getElementsByType("player")) do
		if Exchange.isInside(other) then
			triggerClientEvent(other, "exchange:rung", resourceRoot, name)
		end
	end
end)

addEvent("exchange:touch", true)
addEventHandler("exchange:touch", resourceRoot, function()
	local player = client
	if not canAct(player) or not isNear(player, Exchange.BULL, 6) or touches[player] and getTickCount() - touches[player] < LUCK_WAIT then
		return
	end
	touches[player] = getTickCount()
	triggerEvent("sendAme", player, "touches the golden bull for luck.")
	tell(player, FORTUNES[math.random(#FORTUNES)])
end)

addEventHandler("onPlayerQuit", root, function()
	drinks[source], touches[source] = nil, nil
end)
