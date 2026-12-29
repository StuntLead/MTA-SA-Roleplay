local function canManageGates(player)
	return exports.integration:isPlayerTrialAdmin(player) 
		or exports.integration:isPlayerScripter(player) 
		or exports.integration:isPlayerMappingTeamMember(player)
end

local NEAREST_GATE_DISTANCE = 30 -- metres, for /editgate without an ID

function getAllGates(thePlayer, commandName, ...)
	if canManageGates(thePlayer) then
		if table.concat({ ... }, " ") ~= "" then
			outputChatBox("SYNTAX: /" .. commandName .. " - Open Gates Manager", thePlayer, 255, 194, 14)
		else
			local gatesList = {}
			local mQuery1 = mysql:query("SELECT * FROM `gates` ORDER BY `id` ASC")
			while true do
				local row = mysql:fetch_assoc(mQuery1)
				if not row then break end
				table.insert(gatesList, {
					id = tonumber(row["id"]),
					model = tonumber(row["objectID"]),
					type = tonumber(row["gateType"]),
					code = tostring(row["gateSecurityParameters"] or ""),
					creator = tostring(row["creator"] or ""),
					note = tostring(row["adminNote"] or ""),
					interior = tonumber(row["objectInterior"]),
					dimension = tonumber(row["objectDimension"]),
					x = tonumber(row["startX"]),
					y = tonumber(row["startY"]),
					z = tonumber(row["startZ"]),
				})
			end
			mysql:free_result(mQuery1)
			triggerClientEvent(thePlayer, "gates:list", resourceRoot, gatesList)
		end
	end
end
addCommandHandler("gates", getAllGates)

function SmallestID() -- finds the smallest ID in the SQL instead of auto increment
	local result = mysql:query_fetch_assoc("SELECT MIN(e1.id+1) AS nextID FROM gates AS e1 LEFT JOIN gates AS e2 ON e1.id +1 = e2.id WHERE e2.id IS NULL")
	if result then
		local id = tonumber(result["nextID"]) or 1
		return id
	end
	return false
end

-- 3D EDITOR

-- What the editor needs to know about a gate. Times are stored in tenths of a second.
local function describeGate(theGate)
	local parameters = getElementData(theGate, "gate:parameters")
	return {
		id = tonumber(getElementData(theGate, "gate:id")),
		model = getElementModel(theGate),
		interior = getElementInterior(theGate),
		dimension = getElementDimension(theGate),
		closed = parameters["startPosition"],
		open = parameters["endPosition"],
		type = Gates.TYPES[parameters["type"]] and parameters["type"] or 6, -- an unknown type never opens either
		code = tostring(parameters["gateSecurityParameters"] or ""),
		openingTime = parameters["movementTime"] / 10,
		closeAfter = math.max(0, parameters["autocloseTime"] / 10),
		footRange = getElementData(theGate, "gate:triggerDistance") or Gates.DEFAULT_FOOT_RANGE,
		carRange = getElementData(theGate, "gate:triggerDistanceVehicle") or Gates.DEFAULT_CAR_RANGE,
		sound = getElementData(theGate, "gate:sound") or "none",
		note = tostring(getElementData(theGate, "gate:description") or ""),
	}
end

local function getNearestGate(thePlayer)
	local x, y, z = getElementPosition(thePlayer)
	local nearest, nearestDistance = nil, NEAREST_GATE_DISTANCE
	for _, theGate in ipairs(getElementsByType("object", resourceRoot)) do
		local id = tonumber(getElementData(theGate, "gate:id"))
		if id and id > 0 and getElementDimension(theGate) == getElementDimension(thePlayer) and getElementInterior(theGate) == getElementInterior(thePlayer) then
			local distance = getDistanceBetweenPoints3D(x, y, z, getElementPosition(theGate))
			if distance <= nearestDistance then
				nearest, nearestDistance = theGate, distance
			end
		end
	end
	return nearest
end

local function openEditor(thePlayer, theGate)
	if getElementDimension(theGate) ~= getElementDimension(thePlayer) or getElementInterior(theGate) ~= getElementInterior(thePlayer) then
		outputChatBox("[GATEMANAGER] That gate is in another interior or dimension. Go to it first.", thePlayer, 255, 0, 0)
		return
	end
	triggerClientEvent(thePlayer, "gates:openEditor", resourceRoot, describeGate(theGate))
end

addCommandHandler("newgate", function(thePlayer)
	if canManageGates(thePlayer) then
		triggerClientEvent(thePlayer, "gates:openEditor", resourceRoot, false)
	end
end)

addCommandHandler("editgate", function(thePlayer, commandName, gateID)
	if not canManageGates(thePlayer) then
		return
	end

	local theGate
	if gateID then
		theGate = tonumber(gateID) and tonumber(gateID) > 0 and getGateElementFromID(gateID)
	else
		theGate = getNearestGate(thePlayer)
	end
	if theGate then
		openEditor(thePlayer, theGate)
	else
		outputChatBox(gateID and "[GATEMANAGER] Gate doesn't exist." or "[GATEMANAGER] There is no gate near you. SYNTAX: /" .. commandName .. " [Gate ID]", thePlayer, 255, 0, 0)
	end
end)

addEvent("gates:edit", true)
addEventHandler("gates:edit", resourceRoot, function(gateID)
	if not client or not canManageGates(client) then
		return
	end
	if not gateID then
		triggerClientEvent(client, "gates:openEditor", resourceRoot, false)
		return
	end

	local theGate = getGateElementFromID(gateID)
	if theGate then
		openEditor(client, theGate)
	else
		outputChatBox("[GATEMANAGER] Gate doesn't exist.", client, 255, 0, 0)
	end
end)

-- Opens the editor with a new gate that has the same settings. It is saved like any other new gate.
addEvent("gates:duplicate", true)
addEventHandler("gates:duplicate", resourceRoot, function(gateID)
	if not client or not canManageGates(client) then
		return
	end

	local theGate = tonumber(gateID) and tonumber(gateID) > 0 and getGateElementFromID(gateID)
	if theGate then
		local copy = describeGate(theGate)
		copy.copyOf, copy.id = copy.id, nil
		triggerClientEvent(client, "gates:openEditor", resourceRoot, copy)
	else
		outputChatBox("[GATEMANAGER] Gate doesn't exist.", client, 255, 0, 0)
	end
end)

local function doesModelExist(model)
	local object = createObject(model, 0, 0, -100)
	if object then
		destroyElement(object)
	end
	return object ~= false
end

-- What to save of a gate: the part of the query after SET, and its values.
function getGateAssignments(gate)
	local names = {
		"objectID", "startX", "startY", "startZ", "startRX", "startRY", "startRZ", "endX", "endY", "endZ", "endRX", "endRY", "endRZ",
		"gateType", "gateSecurityParameters", "autocloseTime", "movementTime", "objectInterior", "objectDimension",
		"adminNote", "triggerDistance", "triggerDistanceVehicle", "mirroredTurn",
	}
	local closed, open = gate.closed, gate.open
	local values = {
		gate.model, closed[1], closed[2], closed[3], closed[4], closed[5], closed[6], open[1], open[2], open[3], open[4], open[5], open[6],
		gate.type, gate.code, math.floor(gate.closeAfter * 10 + 0.5), math.floor(gate.openingTime * 10 + 0.5), gate.interior, gate.dimension,
		gate.note, gate.footRange, gate.carRange, 0,
	}
	local assignments = "`" .. table.concat(names, "` = ?, `") .. "` = ?"
	-- Left out, the database would fill in a sound of its own.
	if gate.sound == "none" then
		return assignments .. ", `sound` = NULL", values
	end
	table.insert(values, gate.sound)
	return assignments .. ", `sound` = ?", values
end

local function finishSaving(thePlayer, gateID, isNew, saved)
	if saved then
		delOneGate(gateID)
		loadOneGate(gateID)
		if isNew then
			local who = "A hidden admin"
			if isElement(thePlayer) and getElementData(thePlayer, "hiddenadmin") == 0 then
				who = exports.global:getPlayerAdminTitle(thePlayer) .. " " .. getPlayerName(thePlayer):gsub("_", " ")
			end
			exports.global:sendMessageToAdmins("[GATEMANAGER]: " .. who .. " created a new gate (#" .. gateID .. ").")
		end
	end
	if isElement(thePlayer) then
		if saved then
			outputChatBox("[GATEMANAGER] Gate #" .. gateID .. " saved.", thePlayer, 0, 255, 0)
		else
			outputChatBox("[GATEMANAGER] The gate could not be saved to the database.", thePlayer, 255, 0, 0)
		end
		triggerClientEvent(thePlayer, "gates:saveResult", resourceRoot, saved)
	end
end

addEvent("gates:save", true)
addEventHandler("gates:save", resourceRoot, function(data)
	local thePlayer = client
	if not thePlayer or not canManageGates(thePlayer) then
		return
	end

	local gate, problem = Gates.clean(data)
	if gate and not doesModelExist(gate.model) then
		gate, problem = nil, "the model does not exist"
	elseif gate and gate.id and not (gate.id > 0 and getGateElementFromID(gate.id)) then
		gate, problem = nil, "it has been deleted"
	end
	if not gate then
		outputChatBox("[GATEMANAGER] The gate was not saved: " .. problem .. ".", thePlayer, 255, 0, 0)
		triggerClientEvent(thePlayer, "gates:saveResult", resourceRoot, false)
		return
	end

	local assignments, values = getGateAssignments(gate)
	local isNew = not gate.id
	local sql
	if isNew then
		gate.id = SmallestID()
		table.insert(values, tostring(getElementData(thePlayer, "account:username") or "unknown"))
		sql = "INSERT INTO `gates` SET " .. assignments .. ", `creator` = ?, `id` = ?"
	else
		sql = "UPDATE `gates` SET " .. assignments .. " WHERE `id` = ?"
	end
	table.insert(values, gate.id)

	local query = dbQuery(function(query)
		finishSaving(thePlayer, gate.id, isNew, dbPoll(query, 0) ~= false)
	end, exports.mysql:getConn("mta"), sql, unpack(values))
	if not query then
		finishSaving(thePlayer, gate.id, isNew, false)
	end
end)

function delGate(thePlayer, commandName, gateID)
	if client and client ~= thePlayer then return end

	if canManageGates(thePlayer) then
		if not tonumber(gateID) then
			outputChatBox("SYNTAX: /" .. commandName .. " [Gate ID]", thePlayer, 255, 194, 14)
		else
			local mQuery1 = nil
			mQuery1 = mysql:query("DELETE FROM `gates` WHERE `id` = '" .. mysql:escape_string(gateID) .. "'")

			if mQuery1 then
				outputChatBox("[GATEMANAGER] Sucessfully deleted gate!", thePlayer, 0, 255, 0)
				local hiddenAdmin = getElementData(thePlayer, "hiddenadmin")
				local adminTitle = exports.global:getPlayerAdminTitle(thePlayer)
				delOneGate(tonumber(gateID))
				if string.lower(commandName) ~= "delgate" then
					getAllGates(thePlayer, "gates")
				end
			else
				outputChatBox("[GATEMANAGER] Gate doesn't exist.", thePlayer, 255, 0, 0)
			end
		end
	end
end

addEvent("delGate", true)
addEventHandler("delGate", getRootElement(), delGate)
addCommandHandler("delgate", delGate)

function reloadGates(thePlayer)
	if not canManageGates(client) then return end

	local hiddenAdmin = getElementData(thePlayer, "hiddenadmin")
	local adminTitle = exports.global:getPlayerAdminTitle(thePlayer)
	local theResource = getThisResource()
	if restartResource(theResource) then
		outputChatBox("[GATEMANAGER] All gates have been reloaded successfully!", thePlayer, 0, 255, 0)
		if hiddenAdmin == 0 then
			exports.global:sendMessageToAdmins("[GATEMANAGER]: " .. adminTitle .. " " .. getPlayerName(thePlayer):gsub("_", " ") .. " has reloaded all gates.")
		else
			exports.global:sendMessageToAdmins("[GATEMANAGER]: A hidden admin has has reloaded all gates.")
		end
		--getAllGates(thePlayer, "gates")
	else
		outputChatBox("[GATEMANAGER]: Error! Failed to restart resource. Please notify scripters!", thePlayer, 255, 0, 0)
	end
end

addEvent("reloadGates", true)
addEventHandler("reloadGates", getRootElement(), reloadGates)

function gotoGate(thePlayer, commandName, gateID, x, y, z, rot, int, dim)
	if client and thePlayer ~= client then return end

	if canManageGates(thePlayer) then
		if not tonumber(gateID) then
			outputChatBox("SYNTAX: /" .. commandName .. " [Gate ID]", thePlayer, 255, 194, 14)
		else
			local gateID1, x1, y1, z1, rot1, int1, dim1 = nil
			if not tonumber(dim) then
				local mQuery1 = mysql:query("SELECT `startX` , `startY`, `startZ` , `startRX`, `objectInterior`, `objectDimension` FROM `gates` WHERE `id` = '" .. mysql:escape_string(gateID) .. "'")
				local row = mysql:fetch_assoc(mQuery1)
				if not row then
					outputChatBox("[GATEMANAGER]: Gate doesn't exist.", thePlayer, 255, 0, 0)
					return
				else
					x1 = row["startX"]
					y1 = row["startY"]
					z1 = row["startZ"]
					rot1 = row["startRX"]
					int1 = row["objectInterior"]
					dim1 = row["objectDimension"]
					startGoingToGate(thePlayer, x1, y1, z1, rot1, int1, dim1, gateID)
					mysql:free_result(mQuery1)
				end
			else
				--To be continued.
			end
		end
	end
end

addEvent("gotoGate", true)
addEventHandler("gotoGate", getRootElement(), gotoGate)
addCommandHandler("gotogate", gotoGate)

function startGoingToGate(thePlayer, x, y, z, r, interior, dimension, gateID)
	-- Maths calculations to stop the player being stuck in the target
	x = x + ((math.cos(math.rad(r))) * 2)
	y = y + ((math.sin(math.rad(r))) * 2)

	setCameraInterior(thePlayer, interior)

	if (isPedInVehicle(thePlayer)) then
		local veh = getPedOccupiedVehicle(thePlayer)
		setElementAngularVelocity(veh, 0, 0, 0)
		setElementInterior(thePlayer, interior)
		setElementDimension(thePlayer, dimension)
		setElementInterior(veh, interior)
		setElementDimension(veh, dimension)
		setElementPosition(veh, x, y, z + 1)
		warpPedIntoVehicle(thePlayer, veh)
		setTimer(setElementAngularVelocity, 50, 20, veh, 0, 0, 0)
	else
		setElementPosition(thePlayer, x, y, z)
		setElementInterior(thePlayer, interior)
		setElementDimension(thePlayer, dimension)
	end
	outputChatBox(" You have teleported to gate ID#" .. gateID, thePlayer)
end

function getNearByGates(thePlayer)
	if not canManageGates(thePlayer) then
		return false
	end

	local posX, posY, posZ = getElementPosition(thePlayer)
	outputChatBox("Nearby Gates:", thePlayer, 255, 126, 0)
	local count = 0

	local dimension = getElementDimension(thePlayer)
	for k, theGate in ipairs(getElementsByType("object", getResourceRootElement(getThisResource()))) do
		local x, y = getElementPosition(theGate)
		local distance = getDistanceBetweenPoints2D(posX, posY, x, y)
		local cdimension = getElementDimension(theGate)
		if (distance <= 10) and (dimension == cdimension) then
			local dbid = tonumber(getElementData(theGate, "gate:id"))
			local desc = getElementData(theGate, "gate:description") or "No Description"
			outputChatBox("   Gate ID #" .. dbid .. " - " .. desc, thePlayer, 255, 126, 0)
			count = count + 1
		end
	end

	if (count == 0) then
		outputChatBox("   None.", thePlayer, 255, 126, 0)
	end
end
addCommandHandler("nearbygates", getNearByGates)

function delOneGate(gateID)
	local theGate = getGateElementFromID(gateID)
	if theGate then
		resetGateSound(theGate)
		destroyElement(theGate)
	end
end

function getGateElementFromID(id)
	id = tonumber(id)
	if not id then return false end
	for _, theGate in ipairs(getElementsByType("object", getResourceRootElement(getThisResource()))) do
		local dbid = tonumber(getElementData(theGate, "gate:id"))
		if (dbid == id) then
			return theGate
		end
	end
	return false
end
