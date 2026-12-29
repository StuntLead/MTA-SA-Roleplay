--[[
	Beds, seats, hot tubs, the gym and the bars of the mansion, and the safe in the office.
	Element data of a player: "mansion:spot", the number in Mansion.SPOTS where they are.
]]

local REACH = 3.2
local CHECK_INTERVAL = 1000
local MAX_DRIFT = 1.5 -- somebody has moved them, for example an admin
local DRINK_INTERVAL, DRINK_TIME, DRINK_THIRST = 45000, 6000, 12
local SAFE = { 2332, 1350.75, -729, 92.613, 270 }

local users = {} -- [player] = { number =, spot =, x =, y =, z = } with the place where they stood before
local lastDrink = {}

local function isTaken(number)
	for player, use in pairs(users) do
		if use.number == number and isElement(player) then
			return true
		end
	end
	return false
end

local function leave(player, isMoved)
	local use = users[player]
	if not use then
		return
	end
	users[player] = nil
	removeElementData(player, "mansion:spot")
	setElementFrozen(player, false)
	if not isPedDead(player) then
		setPedAnimation(player)
		if not isMoved then
			setElementPosition(player, use.x, use.y, use.z)
		end
	end
end

addEvent("mansion:spot", true)
addEventHandler("mansion:spot", resourceRoot, function(number)
	if users[client] then
		leave(client)
		return
	end
	local spot = type(number) == "number" and Mansion.SPOTS[number]
	if not spot or isTaken(number) or not Mansion.isNear(client, spot.x, spot.y, spot.z, REACH) or isPedDead(client) or getPedOccupiedVehicle(client)
		or getElementData(client, "restrain") == 1 or isElementFrozen(client) then
		return
	end
	local x, y, z = getElementPosition(client)
	users[client] = { number = number, spot = spot, x = x, y = y, z = z }
	setElementData(client, "mansion:spot", number)
	setElementFrozen(client, true)
	setElementPosition(client, spot.x, spot.y, spot.z, false)
	setElementRotation(client, 0, 0, spot.rotation, "default", true)
	local animation = Mansion.ANIMATIONS[spot.kind]
	setPedAnimation(client, animation[1], animation[2], -1, true, false, false, true)
end)

setTimer(function()
	for player, use in pairs(users) do
		local x, y, z = getElementPosition(player)
		if getElementData(player, "loggedin") ~= 1 or isPedDead(player) or not Mansion.isInWorld(player)
			or getDistanceBetweenPoints3D(x, y, z, use.spot.x, use.spot.y, use.spot.z) > MAX_DRIFT then
			leave(player, true)
		end
	end
end, CHECK_INTERVAL, 0)

---- Drinks

addEvent("mansion:drink", true)
addEventHandler("mansion:drink", resourceRoot, function(number)
	local bar = type(number) == "number" and Mansion.BARS[number]
	local now = getTickCount()
	if not bar or not Mansion.isNear(client, bar[1], bar[2], bar[3], 4) or isPedDead(client) or users[client] or getElementData(client, "restrain") == 1 then
		return
	end
	if lastDrink[client] and now - lastDrink[client] < DRINK_INTERVAL then
		Mansion.tell(client, "Finish your drink first.")
		return
	end
	lastDrink[client] = now
	exports.realism:addNeeds(client, 0, DRINK_THIRST)
	exports.global:sendLocalMeAction(client, "takes a drink from the bar.")
	setPedAnimation(client, "BAR", "dnk_stndM_loop", DRINK_TIME, true, false, true, false)
end)

---- The safe. It opens with a key of the property, like the safes in other houses

local safe = createObject(SAFE[1], SAFE[2], SAFE[3], SAFE[4], 0, 0, SAFE[5])
setElementFrozen(safe, true)

local function connectSafe()
	local house = Mansion.getHouse()
	local id = house and getElementData(house, "dbid") or nil
	if id and getElementData(safe, "safe:property") ~= id then
		exports.anticheat:changeProtectedElementDataEx(safe, "safe:property", id, true)
	end
end
setTimer(connectSafe, 10000, 0)

---- Who leaves

addEventHandler("onPlayerQuit", root, function()
	users[source], lastDrink[source] = nil, nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(users) do
		leave(player)
	end
end)
