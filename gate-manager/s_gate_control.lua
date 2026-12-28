--[[
	For other resources: groups of gates, such as all gates of the prison.

	A group is every gate whose note starts with the same text ("Prison: Cell 1A" and "Prison: Main door"). The gates of a
	group can be put on the map together, opened and closed by a script, and locked, so that nobody can open them.
]]

local NEAR_DISTANCE = 1.5 -- metres, a new gate isn't placed where a gate already is

local locks = {} -- the message for who tries to open a gate, by the start of the note

local function getNote(theGate)
	return tostring(getElementData(theGate, "gate:description") or "")
end

local function startsWith(text, start)
	return text:sub(1, #start) == start
end

local function getGatesOf(prefix)
	local found = {}
	for _, theGate in ipairs(getElementsByType("object", resourceRoot)) do
		if getElementData(theGate, "gate") and startsWith(getNote(theGate), prefix) then
			table.insert(found, theGate)
		end
	end
	return found
end

-- The message of the lock on a gate, or nil when it isn't locked.
function getGateLock(theGate)
	local note = getNote(theGate)
	for prefix, text in pairs(locks) do
		if startsWith(note, prefix) then
			return text
		end
	end
end

-- Closes a gate from wherever it is, also while it moves or waits to close by itself.
local function closeNow(theGate)
	local parameters = getElementData(theGate, "gate:parameters")
	if not parameters["state"] then
		return false
	end
	for _, name in ipairs({ "timer", "timerSound" }) do
		if isTimer(parameters[name]) then
			killTimer(parameters[name])
		end
		parameters[name] = false
	end
	resetGateSound(theGate)

	parameters["state"] = false
	exports.anticheat:changeProtectedElementDataEx(theGate, "gate:parameters", parameters, false)
	exports.anticheat:changeProtectedElementDataEx(theGate, "gate:busy", true, false)

	stopObject(theGate)
	local closed = parameters["startPosition"]
	local rx, ry, rz = getElementRotation(theGate)
	local time = parameters["movementTime"] * 100
	moveObject(theGate, time, closed[1], closed[2], closed[3],
		Gates.getTurn(rx, closed[4]), Gates.getTurn(ry, closed[5]), Gates.getTurn(rz, closed[6]))
	setTimer(resetBusyState, time, 1, theGate)
	return true
end

--Exported
-- { note = whether it is open }
function getGateStates(prefix)
	local states = {}
	for _, theGate in ipairs(getGatesOf(prefix)) do
		states[getNote(theGate)] = getElementData(theGate, "gate:parameters")["state"] == true
	end
	return states
end

--Exported
-- Opens or closes all gates of a group. Returns how many gates move because of it.
function setGatesOpen(prefix, isOpen)
	local count = 0
	for _, theGate in ipairs(getGatesOf(prefix)) do
		if not isOpen then
			count = count + (closeNow(theGate) and 1 or 0)
		elseif not getGateLock(theGate) and not getElementData(theGate, "gate:busy") and not getElementData(theGate, "gate:parameters")["state"] then
			moveGate(theGate)
			count = count + 1
		end
	end
	return count
end

--Exported
-- Closes all gates of a group and keeps them closed. Who tries to open one gets the message. Without a message it unlocks them.
function setGatesLocked(prefix, message)
	locks[prefix] = message and tostring(message) or nil
	if message then
		return setGatesOpen(prefix, false)
	end
	return 0
end

local function isNearAnyGate(gate, prefixes)
	for _, theGate in ipairs(getElementsByType("object", resourceRoot)) do
		if getElementData(theGate, "gate") and getElementInterior(theGate) == gate.interior and getElementDimension(theGate) == gate.dimension then
			local isOwn = false
			for _, prefix in ipairs(prefixes) do
				isOwn = isOwn or startsWith(getNote(theGate), prefix)
			end
			local closed = getElementData(theGate, "gate:parameters")["startPosition"]
			if not isOwn and getDistanceBetweenPoints3D(closed[1], closed[2], closed[3], unpack(gate.closed, 1, 3)) < NEAR_DISTANCE then
				return true
			end
		end
	end
	return false
end

--Exported
-- Puts gates on the map and in the database. The gates of these groups that are already there are replaced.
-- A gate is left out where another gate already is. The player hears how it went.
function importGates(prefixes, list, thePlayer)
	local gates, left = {}, 0
	for _, data in ipairs(list) do
		local gate, problem = Gates.clean(data)
		if not gate then
			outputDebugString("[GATEMANAGER] A gate wasn't imported, because " .. problem .. ": " .. tostring(data.note), 2)
			left = left + 1
		elseif isNearAnyGate(gate, prefixes) then
			left = left + 1
		else
			table.insert(gates, gate)
		end
	end

	local connection = exports.mysql:getConn("mta")
	local function answer(isDone, message)
		if isElement(thePlayer) then
			outputChatBox("[GATEMANAGER] " .. message, thePlayer, isDone and 0 or 255, isDone and 255 or 0, 0)
		end
	end
	local creator = isElement(thePlayer) and tostring(getElementData(thePlayer, "account:username") or "unknown") or "unknown"

	for _, prefix in ipairs(prefixes) do
		for _, theGate in ipairs(getGatesOf(prefix)) do
			resetGateSound(theGate)
			destroyElement(theGate)
		end
		dbExec(connection, "DELETE FROM `gates` WHERE LEFT(`adminNote`, ?) = ?", #prefix, prefix)
	end

	-- The queries run in order, so the list of IDs is the one after deleting.
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			answer(false, "The gates couldn't be placed, because the database didn't answer.")
			return
		end
		local isTaken = {}
		for _, row in ipairs(rows) do
			isTaken[tonumber(row.id)] = true
		end

		local id, waiting, failed = 0, #gates, 0
		for _, gate in ipairs(gates) do
			repeat
				id = id + 1
			until not isTaken[id]
			local gateID = id
			local names, values = getGateColumns(gate)
			table.insert(values, creator)
			table.insert(values, gateID)
			dbQuery(function(added)
				if dbPoll(added, 0) then
					loadOneGate(gateID)
				else
					failed = failed + 1
				end
				waiting = waiting - 1
				if waiting == 0 then
					answer(failed == 0, (#gates - failed) .. " gates are in place"
						.. (left > 0 and ", " .. left .. " were left out because there already is a gate" or "")
						.. (failed > 0 and ", " .. failed .. " couldn't be saved" or "") .. ".")
				end
			end, connection, "INSERT INTO `gates` SET `" .. table.concat(names, "` = ?, `") .. "` = ?, `creator` = ?, `id` = ?", unpack(values))
		end
	end, connection, "SELECT `id` FROM `gates`")
	return true
end
