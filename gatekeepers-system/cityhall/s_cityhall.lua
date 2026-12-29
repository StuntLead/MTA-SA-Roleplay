--[[
	Which property is the City Hall, its doors, the gavel of the judge, and the numbers on the screen of the council.

	The element data "cityhall:property" and "cityhall:doors" of this resource show every client the same.
]]

local REACH = 3
local CLOSE_TIME = 6000
local GAVEL_PAUSE, GAVEL_RANGE = 1500, 45
local NUMBERS_AGE = 20000 -- how old the numbers may be
local RETRY = 3000

local open = {}
local timers = {} -- [name] = closes the door
local numbers, numbersTick
local lastKnock = 0

local function getConnection()
	local resource = getResourceFromName("mysql")
	return resource and getResourceState(resource) == "running" and exports.mysql:getConn("mta") or nil
end

local function isPlaying(player)
	return getElementData(player, "loggedin") == 1 and not isPedDead(player)
end

local function isStaff(player)
	return exports.integration:isPlayerTrialAdmin(player) and getElementData(player, "duty_admin") == 1
end

local function isInGovernment(player)
	return exports.factions:isPlayerInFaction(player, CityHall.GOVERNMENT) == true or isStaff(player)
end

local function isNear(player, x, y, z, reach)
	local playerX, playerY, playerZ = CityHall.toLocal(getElementPosition(player))
	return getDistanceBetweenPoints3D(playerX, playerY, playerZ, x, y, z) <= reach
end

---- The property

-- The government property with this interior, the nearest one to the building if there are more
function CityHall.findProperty()
	local connection = getConnection()
	if not connection then
		setTimer(CityHall.findProperty, RETRY, 1)
		return
	end
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if rows then
			local id = rows[1] and tonumber(rows[1].id) or false
			if id ~= (CityHall.getProperty() or false) then
				setElementData(resourceRoot, "cityhall:property", id)
			end
		end
	end, connection, "SELECT id FROM interiors WHERE deleted = '0' AND interior_id = ? AND type = 2 ORDER BY POW(x - ?, 2) + POW(y - ?, 2), id LIMIT 1",
		CityHall.INTERIOR_ID, CityHall.STREET[1], CityHall.STREET[2])
end

addEventHandler("onResourceStart", resourceRoot, function()
	setElementData(resourceRoot, "cityhall:doors", open)
	CityHall.findProperty()
end)

---- Doors

local function setOpen(name, isOpen)
	if isTimer(timers[name]) then
		killTimer(timers[name])
	end
	timers[name] = isOpen and setTimer(setOpen, CLOSE_TIME, 1, name, false) or nil
	open[name] = isOpen or nil
	setElementData(resourceRoot, "cityhall:doors", open)
end

-- From the inside everybody can open a door.
local function isInRoom(player, door)
	local x, y = CityHall.toLocal(getElementPosition(player))
	return ((door.axis == "x" and x - door.x or y - door.y) * door.side) > 0
end

addEvent("cityhall:openDoor", true)
addEventHandler("cityhall:openDoor", resourceRoot, function(name)
	local player, door = client, CityHall.DOORS[name]
	if not door or not isPlaying(player) or not CityHall.isInCityHall(player) or not isNear(player, door.x, door.y, door.z, REACH) then
		return
	end
	if not door.isPublic and not isInRoom(player, door) and not isInGovernment(player) then
		outputChatBox("The door is locked. Only people of the Government can open it.", player, 255, 194, 14)
		return
	end
	setOpen(name, true)
end)

---- The judge

addEvent("cityhall:gavel", true)
addEventHandler("cityhall:gavel", resourceRoot, function()
	local player, now = client, getTickCount()
	local x, y, z = unpack(CityHall.JUDGE)
	if now - lastKnock < GAVEL_PAUSE or not isPlaying(player) or not CityHall.isInCityHall(player) or not isNear(player, x, y, z, REACH)
		or not isInGovernment(player) and exports.factions:isPlayerInFaction(player, CityHall.COURT) ~= true then
		return
	end
	lastKnock = now
	local list = {}
	for _, listener in ipairs(getElementsByType("player")) do
		if CityHall.isInCityHall(listener) and isNear(listener, x, y, z, GAVEL_RANGE) then
			table.insert(list, listener)
		end
	end
	triggerClientEvent(list, "cityhall:gavel", resourceRoot)
	exports.global:sendLocalMeAction(player, "knocks on the bench with the gavel.")
end)

---- The numbers of the city

local function readNumbers(callback)
	local connection, government = getConnection(), exports.factions:getFactionFromID(CityHall.GOVERNMENT)
	if not connection or not government then
		return
	end
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		numbers = {
			money = exports.global:getMoney(government) or 0,
			tax = math.floor(exports.global:getTaxAmount() * 100 + 0.5),
			wageTax = math.floor(exports.global:getIncomeTaxAmount() * 100 + 0.5),
			welfare = rows and rows[1] and tonumber(rows[1].value) or 0,
		}
		numbersTick = getTickCount()
		callback()
	end, connection, "SELECT value FROM settings WHERE name = 'welfare'")
end

addEvent("cityhall:askNumbers", true)
addEventHandler("cityhall:askNumbers", resourceRoot, function()
	local player = client
	if not CityHall.isInside(player) then
		return
	end
	if not CityHall.getProperty() then -- it was made with /addint
		CityHall.findProperty()
	end
	local function answer()
		if isElement(player) then
			triggerClientEvent(player, "cityhall:numbers", resourceRoot, numbers)
		end
	end
	if numbers and getTickCount() - numbersTick < NUMBERS_AGE then
		answer()
	else
		readNumbers(answer)
	end
end)

---- Who fell through the floor

addEvent("cityhall:fell", true)
addEventHandler("cityhall:fell", resourceRoot, function()
	if not CityHall.isInside(client) then
		return
	end
	local _, _, z = CityHall.toLocal(getElementPosition(client))
	if z < -3 then
		local x, y, floor = CityHall.toWorld(unpack(CityHall.ENTRY))
		setElementPosition(client, x, y, floor, true)
		setElementRotation(client, 0, 0, CityHall.ENTRY[4], "default", true)
	end
end)
