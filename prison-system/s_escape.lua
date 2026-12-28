--[[
	Outside the cell: where a prisoner may be, what happens when they get away, the two doors between the inside and the
	outside of the prison, and the visiting room.
]]

local CHECK_INTERVAL = 5000
local CHECKS_TO_ESCAPE = 2 -- in a row, so that a teleport of a moment isn't an escape
local ESCORT_DISTANCE = 15 -- metres to an officer or a staff member on duty

local missed = {} -- how many checks in a row a prisoner wasn't where they have to be

-- ESCAPE

local function isInside(area, x, y)
	return x >= area[1] and x <= area[3] and y >= area[2] and y <= area[4]
end

local function isWherePrisonersMayBe(player)
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	if interior == PRISON.interior and dimension == PRISON.dimension or interior == LSPD.interior and dimension == LSPD.dimension then
		return true
	end
	local x, y, z = getElementPosition(player)
	return interior == 0 and dimension == 0 and z < 90 and isInside(PRISON.yard, x, y)
end

local function isEscorted(player)
	local x, y, z = getElementPosition(player)
	for _, officer in ipairs(getElementsByType("player")) do
		if officer ~= player and getElementDimension(officer) == getElementDimension(player) and getElementInterior(officer) == getElementInterior(player)
			and not isPedDead(officer) and getDistanceBetweenPoints3D(x, y, z, getElementPosition(officer)) <= ESCORT_DISTANCE
			and getElementData(officer, "loggedin") == 1 and (isLawOnDuty(officer) or exports.global:isStaffOnDuty(officer)) then
			return true
		end
	end
	return false
end

local function escape(player, prisoner)
	prisoner.left = math.max(60, getTimeLeft(prisoner))
	execute("REPLACE INTO prison_escapes (charid, remaining) VALUES (?, ?)", prisoner.charid, prisoner.left)
	hideSentence(player)

	local name = prisoner.name:gsub("_", " ")
	local place = getElementInterior(player) == 0 and getZoneName(getElementPosition(player)) or "a building"
	sendPrisonMsg("ESCAPE: " .. name .. " (cell " .. prisoner.cell .. ") got away and was last seen at " .. place .. ". Bring them back with /arrest.")
	for _, officer in ipairs(getElementsByType("player")) do
		if getElementData(officer, "loggedin") == 1 and isLawOnDuty(officer) then
			triggerClientEvent(officer, "prison:escape", resourceRoot, { getElementPosition(player) }, getElementInterior(player) == 0 and getElementDimension(player) == 0)
		end
	end
	outputChatBox("You escaped, and the LSPD knows it. Your time stopped: when they catch you, you have " .. formatTime(prisoner.left) .. " left to serve.", player, 255, 194, 14)
	exports.logs:dbLog(player, 35, player, "Escaped from jail cell " .. prisoner.cell .. ", time left: " .. formatTime(prisoner.left))
end

setTimer(function()
	for _, player in ipairs(getElementsByType("player")) do
		local prisoner = getElementData(player, "loggedin") == 1 and getPrisoner(player)
		if prisoner and not prisoner.left and not getElementData(player, "adminjailed") and not isPedDead(player)
			and not isWherePrisonersMayBe(player) and not isEscorted(player) then
			missed[player] = (missed[player] or 0) + 1
			if missed[player] >= CHECKS_TO_ESCAPE then
				missed[player] = nil
				escape(player, prisoner)
			end
		else
			missed[player] = nil
		end
	end
end, CHECK_INTERVAL, 0)

-- THE DOORS TO THE OUTSIDE

local otherSide = {} -- the marker behind a marker
local arrived = {} -- the marker a player came out of, until they walk off it

local function enterDoor(player, matchingDimension)
	local target = otherSide[source]
	if not target or getElementType(player) ~= "player" or not matchingDimension or getElementInterior(player) ~= getElementInterior(source)
		or isPedInVehicle(player) or isPedDead(player) or arrived[player] == source then
		return
	end
	if isAlarmOn() and not isLawOnDuty(player) then
		outputChatBox("The prison is in lockdown. This door is closed.", player, 255, 0, 0)
		return
	end
	arrived[player] = target
	local x, y, z = getElementPosition(target)
	movePlayer(player, x, y, z + 1, getElementInterior(target), getElementDimension(target), getElementData(target, "rotation"))
end

local function leaveDoor(player)
	if arrived[player] == source then
		arrived[player] = nil
	end
end

local function createDoor(place)
	local marker = createMarker(place[1], place[2], place[3] - 1, "cylinder", 1, 255, 194, 14, 60)
	setElementInterior(marker, place[4])
	setElementDimension(marker, place[5])
	setElementData(marker, "rotation", place[6], false)
	addEventHandler("onMarkerHit", marker, enterDoor)
	addEventHandler("onMarkerLeave", marker, leaveDoor)
	return marker
end

for _, door in ipairs(DOORS) do
	local inside, outside = createDoor(door.inside), createDoor(door.outside)
	otherSide[inside], otherSide[outside] = outside, inside
end

addEventHandler("onPlayerQuit", root, function()
	arrived[source], missed[source] = nil, nil
end)

-- THE VISITING ROOM

--Exported
-- Whether this player is in the visiting room, where nobody but the officers can hand over or put down anything.
function isVisiting(player)
	if getElementInterior(player) ~= PRISON.interior or getElementDimension(player) ~= PRISON.dimension then
		return false
	end
	local x, y, z = getElementPosition(player)
	local area = PRISON.visiting
	return isInside(area, x, y) and z >= area[5] and z <= area[6] and not isLawOnDuty(player) and not exports.global:isStaffOnDuty(player)
end
