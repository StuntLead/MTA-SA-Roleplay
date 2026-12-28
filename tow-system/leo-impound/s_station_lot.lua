--[[
	The impound of the LSPD in the yard beside the station. pd-system calls setStationLot when a scripter uses
	/setupstation: then the lanes in the database get the places with the numbers on the ground, and cars that are
	impounded move there. The file FLAG remembers that the impound is there.
]]

local FLAG = "leo-impound/station.txt"
local FACTION = 1

local PLACES = {} -- the numbers 1 to 20 on the ground: x, y, z, rotation
for number = 1, 10 do
	local x = 1540.2 + (number - 0.5) * 3.48
	PLACES[number] = { x, -1605.35, 13.05, 180 }
	PLACES[number + 10] = { x, -1614.8, 13.05, 0 }
end

local RELEASE_POSITIONS = { -- the curb in front of the office
	{ 1533.4, -1619.2, 13.05, 0, 0, 0 },
	{ 1533.4, -1612.2, 13.05, 0, 0, 0 },
	{ 1533.4, -1601.4, 13.05, 0, 0, 0 },
	{ 1541.671875, -1597.798828125, 13.386323928833, 0, 0, 270 },
	{ 1548.384765625, -1597.6689453125, 13.379026412964, 0, 0, 270 },
	{ 1555.10546875, -1597.74609375, 13.390182495117, 0, 0, 270 },
	{ 1561.4736328125, -1597.822265625, 13.377742767334, 0, 0, 270 },
}

-- The number on the ground, or the number in the database for a lane somewhere else.
function getLaneNumber(lane)
	if tonumber(lane.faction) == FACTION and getElementData(resourceRoot, "impound:station") then
		for number, place in ipairs(PLACES) do
			if getDistanceBetweenPoints2D(place[1], place[2], tonumber(lane.x) or 0, tonumber(lane.y) or 0) < 1 then
				return number
			end
		end
	end
	return tonumber(lane.lane)
end

local function useStation()
	setElementData(resourceRoot, "impound:station", true)
	if isElement(impounderCol[FACTION]) then
		destroyElement(impounderCol[FACTION])
	end
	impounderCol[FACTION] = createColCuboid(unpack(STATION_LOT.DROP_OFF))
	releasePositions[FACTION] = RELEASE_POSITIONS
end

addEventHandler("onResourceStart", resourceRoot, function()
	if fileExists(FLAG) then
		useStation()
	end
end)

local function moveVehicle(connection, id, place)
	local x, y, z, rotation = unpack(place)
	dbExec(connection, "UPDATE vehicles SET x = ?, y = ?, z = ?, rotx = 0, roty = 0, rotz = ?, currx = ?, curry = ?, currz = ?, currrx = 0, currry = 0, currrz = ?, "
		.. "interior = 0, currinterior = 0, dimension = 0, currdimension = 0 WHERE id = ?", x, y, z, rotation, x, y, z, rotation, id)
	local vehicle = exports.pool:getElement("vehicle", id)
	if not vehicle then
		return
	end
	for _, occupant in pairs(getVehicleOccupants(vehicle) or {}) do
		removePedFromVehicle(occupant)
	end
	if isElementAttached(vehicle) then
		detachElements(vehicle)
		setElementCollisionsEnabled(vehicle, true)
	end
	setElementInterior(vehicle, 0)
	setElementDimension(vehicle, 0)
	setElementPosition(vehicle, x, y, z)
	setElementRotation(vehicle, 0, 0, rotation)
	setElementFrozen(vehicle, true)
	setVehicleRespawnPosition(vehicle, x, y, z, 0, 0, rotation)
	exports.anticheat:changeProtectedElementDataEx(vehicle, "respawnposition", { x, y, z, 0, 0, rotation }, false)
	exports.anticheat:changeProtectedElementDataEx(vehicle, "interior", 0)
	exports.anticheat:changeProtectedElementDataEx(vehicle, "dimension", 0)
end

--Exported
-- Moves the impound of the LSPD to the station. The player hears how it went.
function setStationLot(player)
	if not fileExists(FLAG) then
		local file = fileCreate(FLAG)
		if file then
			fileWrite(file, "The impound of the LSPD is at the station since /setupstation.")
			fileClose(file)
		end
	end
	useStation()

	local connection = exports.mysql:getConn("mta")
	dbQuery(function(query)
		local lanes = dbPoll(query, 0)
		if not lanes then
			if isElement(player) then
				outputChatBox("The places of the impound couldn't be read, because the database didn't answer. Use /setupstation reset later.", player, 255, 0, 0)
			end
			return
		end
		for index = #lanes, 1, -1 do -- there were more places before: the empty ones go
			if #lanes > #PLACES and tonumber(lanes[index].veh) == 0 then
				dbExec(connection, "DELETE FROM leo_impound_lot WHERE lane = ? AND veh = 0", lanes[index].lane)
				table.remove(lanes, index)
			end
		end
		local moved, left = 0, 0
		for number = 1, math.max(#lanes, #PLACES) do
			local lane, place = lanes[number], PLACES[number]
			if lane and place then
				dbExec(connection, "UPDATE leo_impound_lot SET x = ?, y = ?, z = ?, rx = 0, ry = 0, rz = ?, `int` = 0, dim = 0 WHERE lane = ?",
					place[1], place[2], place[3], place[4], lane.lane)
				if tonumber(lane.veh) ~= 0 then
					moveVehicle(connection, tonumber(lane.veh), place)
					moved = moved + 1
				end
			elseif place then
				dbExec(connection, "INSERT INTO leo_impound_lot SET x = ?, y = ?, z = ?, rx = 0, ry = 0, rz = ?, `int` = 0, dim = 0, veh = 0, fine = 0, faction = ?",
					place[1], place[2], place[3], place[4], FACTION)
			else
				left = left + 1
			end
		end
		if isElement(player) then
			outputChatBox("The impound is in the yard beside the station, with " .. #PLACES .. " places. " .. moved .. " impounded vehicles moved there"
				.. (left > 0 and ", " .. left .. " more stay where they were, because the yard is full" or "") .. ".", player, 0, 255, 0)
		end
	end, connection, "SELECT lane, veh FROM leo_impound_lot WHERE faction = ? ORDER BY lane", FACTION)
	return true
end
