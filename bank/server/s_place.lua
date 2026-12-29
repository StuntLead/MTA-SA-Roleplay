--[[
	The building in Rodeo: its door to the street, the doors inside, the bar of the lounge and the three ATMs.

	The doors that are open are in the element data "bank:doors" of this resource, so every client sees the same.
]]

local REACH = 3
local CLOSE_TIME = 7000
local ATM_PLACES = { { 18.5, -8.5 }, { 19.85, -8.5 }, { 21.2, -8.5 } }
local ATM_HEIGHT = 0.65
local READY_TIME = 4000 -- until the tables are there after the first start

local doors = { vault = true }
local timers = {} -- [name] = closes the door
local drinks = {} -- [player] = the tick of the last drink

local function publish()
	setElementData(resourceRoot, "bank:doors", doors)
end
addEventHandler("onResourceStart", resourceRoot, publish)

local function isNear(player, x, y, z, reach)
	local playerX, playerY, playerZ = getElementPosition(player)
	return getDistanceBetweenPoints3D(playerX, playerY, playerZ, x, y, z) <= (reach or REACH)
end

local function isStaff(player)
	return exports.factions:isPlayerInFaction(player, Bank.FACTION) == true or exports.integration:isPlayerTrialAdmin(player) and getElementData(player, "duty_admin") == 1
end

---- The door to the street

addEvent("bank:door", true)
addEventHandler("bank:door", resourceRoot, function(isGoingIn)
	local player = client
	if getElementData(player, "loggedin") ~= 1 or isPedDead(player) or getPedOccupiedVehicle(player) then
		return
	end
	local entryX, entryY, entryZ = Bank.toWorld(unpack(Bank.ENTRY))
	if isGoingIn then
		if getElementDimension(player) == 0 and getElementInterior(player) == 0 and isNear(player, Bank.STREET[1], Bank.STREET[2], Bank.STREET[3]) then
			triggerClientEvent(player, "bank:moved", resourceRoot, true)
			setElementInterior(player, Bank.INTERIOR)
			setElementDimension(player, Bank.DIMENSION)
			setElementPosition(player, entryX, entryY, entryZ, true)
			setElementRotation(player, 0, 0, Bank.ENTRY[4], "default", true)
		end
	elseif Bank.isInside(player) then
		local _, _, z = getElementPosition(player)
		if isNear(player, entryX, entryY, entryZ) or z < Bank.ORIGIN[3] - 3 then -- also who fell through the floor
			triggerClientEvent(player, "bank:moved", resourceRoot, false)
			setElementInterior(player, 0)
			setElementDimension(player, 0)
			setElementPosition(player, Bank.STREET[1], Bank.STREET[2], Bank.STREET[3], true)
			setElementRotation(player, 0, 0, Bank.STREET[4], "default", true)
		end
	end
end)

---- The doors inside

local function setOpen(name, isOpen)
	if isTimer(timers[name]) then
		killTimer(timers[name])
	end
	timers[name] = nil
	doors[name] = isOpen or nil
	publish()
	if isOpen and not Bank.DOORS[name].stays then
		timers[name] = setTimer(setOpen, CLOSE_TIME, 1, name, false)
	end
end

local function hasBlackCard(player)
	local card = Bank.getCard(tonumber(getElementData(player, "dbid")))
	return card ~= nil and card.kind == Bank.BLACK and not card.isLocked
end

-- Whether the player may open it, and why not
local function mayOpen(player, name)
	local x, y = Bank.toLocal(getElementPosition(player))
	if isStaff(player) then
		return true
	elseif name == "lounge" then
		if y > Bank.DOORS.lounge.y or hasBlackCard(player) then
			return true
		end
		return false, "The lounge is only for guests with a black card. You get one with " .. Bank.format(Bank.WEALTH) .. " in the bank."
	elseif name == "staff" then
		return x > Bank.DOORS.staff.x or exports.factions:isPlayerInFaction(player, 1) == true, "Only the bank and the police may go in here."
	elseif name == "grille" and x > Bank.DOORS.grille.x then
		return true
	end
	return false, "Only the people of the bank can open this."
end

addEvent("bank:openDoor", true)
addEventHandler("bank:openDoor", resourceRoot, function(name)
	local player, door = client, Bank.DOORS[name]
	if not door or not Bank.isInside(player) or isPedDead(player) then
		return
	end
	local x, y, z = Bank.toWorld(door.x, door.y, door.z)
	if not isNear(player, x, y, z) then
		return
	end
	Bank.start(function()
		local isAllowed, problem = mayOpen(player, name)
		if not isElement(player) then
			return
		elseif not isAllowed then
			return Bank.tell(player, problem)
		end
		setOpen(name, not doors[name])
	end)
end)

---- The bar

addEvent("bank:drink", true)
addEventHandler("bank:drink", resourceRoot, function(index)
	local player, drink = client, Bank.DRINKS[index]
	local x, y, z = Bank.toWorld(unpack(Bank.BAR))
	if not drink or not Bank.isInside(player) or not isNear(player, x, y, z, 6) or isPedDead(player) then
		return
	end
	local wait = drinks[player] and Bank.DRINK_MINUTES * 60000 - (getTickCount() - drinks[player]) or 0
	if wait > 0 then
		return Bank.tell(player, ("Oscar smiles: the next one in %d minutes."):format(math.ceil(wait / 60000)))
	elseif not exports.global:hasSpaceForItem(player, drink[1], 1) or not exports.global:giveItem(player, drink[1], 1) then
		return Bank.tell(player, "You can't carry a drink.")
	end
	drinks[player] = getTickCount()
	triggerEvent("sendAme", player, "takes a " .. drink[2]:lower() .. " from the bar.")
end)

addEventHandler("onPlayerQuit", root, function()
	drinks[source] = nil
end)

---- The ATMs in the hall are normal ones, so /delatm and the others work with them. They come back when all three are gone.

local function placeATMs()
	Bank.start(function()
		local rows = Bank.query("SELECT `id` FROM `atms` WHERE `dimension` = ?", Bank.DIMENSION)
		if not rows or #rows > 0 then
			return
		end
		for _, place in ipairs(ATM_PLACES) do
			local x, y, z = Bank.toWorld(place[1], place[2], ATM_HEIGHT)
			local _, _, id = Bank.query("INSERT INTO `atms` SET `x` = ?, `y` = ?, `z` = ?, `rotation` = 0, `dimension` = ?, `interior` = ?, `deposit` = 1, `limit` = 0", x, y, z, Bank.DIMENSION, Bank.INTERIOR)
			if id then
				createATMObject(id, x, y, z, 0, Bank.INTERIOR, Bank.DIMENSION, 1, 0)
			end
		end
	end)
end

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(placeATMs, READY_TIME, 1)
end)
