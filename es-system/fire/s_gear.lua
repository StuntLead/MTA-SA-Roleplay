--[[
	The equipment of the firefighters. The fire suit, the mask, the axe and the fire extinguisher come from /duty: a skin,
	two items and a weapon, see FireGear in g_fire.lua. Only the hose and the ladder are taken from a fire truck.
]]

local AXE_SECONDS = 8
local DOOR_DISTANCE = 2.5

local isBreaking = {}

function hasFireSuit(player)
	return FireGear.SUIT_SKINS[getElementModel(player)] == true
end

local function hasAxe(player)
	return exports.global:hasItem(player, FireGear.AXE_ITEM) == true
end

addEvent("fire:truck", true)
addEventHandler("fire:truck", resourceRoot, function()
	if getElementData(client, "loggedin") ~= 1 or isPedDead(client) or getPedOccupiedVehicle(client) or not LSES.isFirefighter(client) then
		return
	end
	local truck, what = FireGear.findTruck(client)
	if what == "hose" then
		toggleHose(client, truck)
	elseif what == "ladder" then
		toggleLadder(client)
	end
end)

-- THE AXE

local function findBurningDoor(player)
	local x, y, z = getElementPosition(player)
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	for _, property in ipairs(getElementsByType("interior")) do
		local entrance, status = getElementData(property, "entrance"), getElementData(property, "status")
		if entrance and status and status.locked and entrance.int == interior and entrance.dim == dimension
			and getDistanceBetweenPoints3D(x, y, z, entrance.x, entrance.y, entrance.z) <= DOOR_DISTANCE then
			local id = tonumber(getElementData(property, "dbid"))
			if id and isPropertyInFire(id, entrance) then
				return property, id, status
			end
		end
	end
end

local function stopBreaking(player)
	isBreaking[player] = nil
	if isElement(player) and not isPedDead(player) then
		setPedAnimation(player)
	end
end

addEvent("fire:breakDoor", true)
addEventHandler("fire:breakDoor", resourceRoot, function()
	local player = client
	if not LSES.isFirefighter(player) or isBreaking[player] or isPedDead(player) or not findBurningDoor(player) or not hasAxe(player) then
		return
	end
	isBreaking[player] = true
	setPedAnimation(player, "BASEBALL", "Bat_1", -1, true, false, false, false)
	triggerEvent("sendAme", player, "starts to break the door open with an axe.")
	local x, y, z = getElementPosition(player)
	for _, other in ipairs(getElementsWithinRange(x, y, z, 50, "player", getElementInterior(player), getElementDimension(player))) do
		triggerClientEvent(other, "fire:axeSound", resourceRoot, player, AXE_SECONDS)
	end
	setTimer(function()
		if not isBreaking[player] then
			return
		end
		stopBreaking(player)
		if not isElement(player) or isPedDead(player) then
			return
		end
		local property, id, status = findBurningDoor(player)
		if property then
			dbExec(exports.mysql:getConn("mta"), "UPDATE `interiors` SET `locked` = 0 WHERE `id` = ?", id)
			status.locked = false
			exports.anticheat:changeProtectedElementDataEx(property, "status", status, true)
			triggerEvent("sendAme", player, "breaks the door open.")
			outputChatBox("The door is open.", player, 0, 255, 0)
			exports.logs:dbLog(player, 31, { "in" .. id }, "BROKE THE DOOR OPEN WITH A FIRE AXE")
		end
	end, AXE_SECONDS * 1000, 1)
end)

-- LEAVING

addEventHandler("onPlayerWasted", root, function()
	isBreaking[source] = nil
end)

addEventHandler("onPlayerQuit", root, function()
	isBreaking[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		for _, key in ipairs({ "fire:hose", "fire:spray", "fire:ladder" }) do
			if getElementData(player, key) then
				setElementData(player, key, false)
			end
		end
	end
end)
