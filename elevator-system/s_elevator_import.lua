--[[
	For setup commands of other resources: puts elevators in the database and on the map.

	importLift replaces the lift that was made with the same name. importElevators only adds the elevators that don't
	exist yet, so running a setup command twice doesn't make them twice.
]]

local SAME_PLACE = 2 -- metres

local usedFloorIDs = {} -- several lifts are saved at the same moment, so the database doesn't know all of these yet

local function answer(player, isDone, message)
	if isElement(player) then
		outputChatBox("[ELEVATOR] " .. message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
	end
end

-- used: IDs that were given away before. The new ones are added to it.
local function getFreeIDs(rows, count, used)
	local isTaken, free, id = {}, {}, 0
	for _, row in ipairs(rows) do
		isTaken[tonumber(row.id)] = true
	end
	while #free < count do
		id = id + 1
		if not isTaken[id] and not used[id] then
			used[id] = true
			table.insert(free, id)
		end
	end
	return free
end

local function saveFloors(connection, liftID, name, floors, player)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			answer(player, false, name .. " couldn't be placed, because the database didn't answer.")
			return
		end
		local waiting = #floors
		for index, floorID in ipairs(getFreeIDs(rows, #floors, usedFloorIDs)) do
			local floor = floors[index]
			dbQuery(function(added)
				if dbPoll(added, 0) then
					loadOneLiftFloor(floorID)
				else
					answer(player, false, "The floor " .. floor.name .. " of " .. name .. " couldn't be saved.")
				end
				waiting = waiting - 1
				if waiting == 0 then
					answer(player, true, name .. " is in place, with " .. #floors .. " floors.")
				end
			end, connection, "INSERT INTO lift_floors SET id = ?, lift = ?, x = ?, y = ?, z = ?, dimension = ?, interior = ?, floor = ?, name = ?",
				floorID, liftID, floor.x, floor.y, floor.z, floor.dimension, floor.interior, floor.floor, floor.name)
		end
	end, connection, "SELECT id FROM lift_floors")
end

--Exported
-- floors: { { floor = "G", name = , x = , y = , z = , interior = , dimension = }, ... }
function importLift(name, floors, player)
	local connection = exports.mysql:getConn("mta")
	dbQuery(function(query)
		local lifts = dbPoll(query, 0)
		if not lifts then
			answer(player, false, name .. " couldn't be placed, because the database didn't answer.")
			return
		end
		for _, lift in ipairs(lifts) do
			if lift.comment == name then
				local element = findLiftElement(lift.id)
				if element then
					destroyElement(element)
				end
				dbExec(connection, "DELETE FROM lift_floors WHERE lift = ?", lift.id)
				dbExec(connection, "DELETE FROM lifts WHERE id = ?", lift.id)
			end
		end
		dbQuery(function(added)
			local result, _, liftID = dbPoll(added, 0)
			if result and tonumber(liftID) then
				saveFloors(connection, liftID, name, floors, player)
			else
				answer(player, false, name .. " couldn't be saved.")
			end
		end, connection, "INSERT INTO lifts SET comment = ?", name)
	end, connection, "SELECT id, comment FROM lifts")
	return true
end

local function isSamePlace(row, elevator)
	local function isNear(x, y, z, dimension, point)
		return tonumber(dimension) == point.dimension and getDistanceBetweenPoints3D(x, y, z, point.x, point.y, point.z) <= SAME_PLACE
	end
	local from, to = elevator.from, elevator.to
	return (isNear(row.x, row.y, row.z, row.dimensionwithin, from) and isNear(row.tpx, row.tpy, row.tpz, row.dimension, to))
		or (isNear(row.x, row.y, row.z, row.dimensionwithin, to) and isNear(row.tpx, row.tpy, row.tpz, row.dimension, from))
end

--Exported
-- list: { { name = , from = point, to = point, isForVehicles = }, ... }, a point is { x = , y = , z = , rotation = , interior = , dimension = }.
-- The rotation is where a player looks who comes out there. The points are one metre above the ground.
function importElevators(list, player)
	local connection = exports.mysql:getConn("mta")
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			answer(player, false, "The elevators couldn't be placed, because the database didn't answer.")
			return
		end
		local missing = {}
		for _, elevator in ipairs(list) do
			local isThere = false
			for _, row in ipairs(rows) do
				isThere = isThere or isSamePlace(row, elevator)
			end
			if not isThere then
				table.insert(missing, elevator)
			end
		end
		for index, id in ipairs(getFreeIDs(rows, #missing, {})) do
			local elevator = missing[index]
			local from, to = elevator.from, elevator.to
			local turn = elevator.isForVehicles and 180 or 0 -- vehicles come out turned around, see warpVehicleIntoInteriorfunction
			dbQuery(function(added)
				local isDone = dbPoll(added, 0)
				if isDone then
					loadOneElevator(id)
				end
				answer(player, isDone, elevator.name .. (isDone and " is in place (elevator #" .. id .. ")." or " couldn't be saved."))
			end, connection, "INSERT INTO elevators SET id = ?, x = ?, y = ?, z = ?, rot = ?, interiorwithin = ?, dimensionwithin = ?, "
				.. "tpx = ?, tpy = ?, tpz = ?, tprot = ?, interior = ?, dimension = ?, car = ?, oneway = 0",
				id, from.x, from.y, from.z, (from.rotation + turn) % 360, from.interior, from.dimension,
				to.x, to.y, to.z, (to.rotation + turn) % 360, to.interior, to.dimension, elevator.isForVehicles and 2 or 0)
		end
	end, connection, "SELECT id, x, y, z, tpx, tpy, tpz, dimensionwithin, dimension FROM elevators")
	return true
end
