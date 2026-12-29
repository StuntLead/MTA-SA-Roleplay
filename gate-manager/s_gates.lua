--MAXIME
mysql = exports.mysql
gates = { }

-- Normal doors (1523 and 1569) that a setup command placed got the metal sound, although they should have none.
local SILENT_DOORS = "UPDATE `gates` SET `sound` = NULL WHERE `sound` = 'metalgate' AND `objectID` IN (1523, 1569)"

-- Gates saved before the 3D editor existed turn the opposite way of the opened rotation saved with them.
-- They are marked in the database, so that they keep opening the way they always did.
local migrations = {
	"ALTER TABLE `gates` ADD `mirroredTurn` TINYINT NOT NULL DEFAULT 1;",
	SILENT_DOORS,
}

-- The migrations run after the gates are loaded, so the first time the doors have to become silent here.
local function silenceDoors(resourceName)
	local connection = exports.mysql:getConn("mta")
	local done = dbPoll(dbQuery(connection, "SELECT `migration` FROM `migrations` WHERE `resource` = ?", resourceName), -1)
	if done and #done < #migrations then
		dbPoll(dbQuery(connection, SILENT_DOORS), -1)
	end
end

local function getMirroredRotation(closed, opened)
	local turn = closed - opened
	while turn < -360 do
		turn = turn + 360
	end
	while turn > 360 do
		turn = turn - 360
	end
	if turn > 180 then
		turn = 180 - turn
	elseif turn < -180 then
		turn = -180 - turn
	end
	return closed + turn
end

function startGateSystem(res)
	local resourceName = getResourceName(getThisResource())
	silenceDoors(resourceName)
	exports.mysql:createMigrations(resourceName, migrations)

	local result = mysql:query("SELECT `id` FROM `gates` ORDER BY `id` ASC")
	if (result) then
		while true do
			row = mysql:fetch_assoc(result)
			if not row then break end

			local co = coroutine.create(loadOneGate)
			coroutine.resume(co, tonumber(row.id), false)
		end
	end
	mysql:free_result(result)
end
addEventHandler("onResourceStart", getResourceRootElement(), startGateSystem)

function loadOneGate(gateID)
	local row = mysql:query_fetch_assoc("SELECT * FROM `gates` WHERE `id`='"..tostring(gateID).."'")
	if row then
		local tempObject = createObject(row["objectID"], row["startX"], row["startY"], row["startZ"], row["startRX"], row["startRY"], row["startRZ"])
		if tempObject then
			local tempTable = { }
			tempTable["startPosition"] = { tonumber(row["startX"]), tonumber(row["startY"]), tonumber(row["startZ"]), tonumber(row["startRX"]), tonumber(row["startRY"]), tonumber(row["startRZ"]) }
			tempTable["endPosition"] = { tonumber(row["endX"]), tonumber(row["endY"]), tonumber(row["endZ"]), tonumber(row["endRX"]), tonumber(row["endRY"]), tonumber(row["endRZ"]) }
			if tonumber(row["mirroredTurn"]) ~= 0 then
				for index = 4, 6 do
					tempTable["endPosition"][index] = getMirroredRotation(tempTable["startPosition"][index], tempTable["endPosition"][index])
				end
			end
			tempTable["state"] = false -- false is closed, true is opened
			tempTable["timer"] = false
			tempTable["type"] = tonumber(row["gateType"])
			tempTable["autocloseTime"] = tonumber(row["autocloseTime"])
			tempTable["movementTime"] = tonumber(row["movementTime"])
			tempTable["gateSecurityParameters"] = row["gateSecurityParameters"]
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:parameters", tempTable, false)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:closed", tempTable["startPosition"], true)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:id", row["id"], true)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:description", row["adminNote"], true)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:edit", false, false)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:busy", false, false)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate", true, true)

			--Exciter 2014.07.12: Support for custom trigger distances and sounds
			local triggerDistance, triggerDistanceVehicle, gateSound
			--outputDebugString("row['triggerDistanceVehicle']="..tostring(row['triggerDistanceVehicle'])..", row['triggerDistance']="..tostring(row['triggerDistance']))
			if row["triggerDistance"] == mysql_null() then triggerDistance = false else triggerDistance = tonumber(row["triggerDistance"]) or 35 end
			if row["triggerDistanceVehicle"] == mysql_null() then triggerDistanceVehicle = false else triggerDistanceVehicle = tonumber(row["triggerDistanceVehicle"]) or 35 end
			if row["sound"] == mysql_null() then gateSound = false else gateSound = tostring(row["sound"]) end
			--outputDebugString("triggerDistanceVehicle="..tostring(triggerDistanceVehicle)..", triggerDistance="..tostring(triggerDistance))
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:triggerDistance", triggerDistance, true)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:triggerDistanceVehicle", triggerDistanceVehicle, true)
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:sound", gateSound, true)

			setElementDimension(tempObject, tonumber(row["objectDimension"]))
			setElementInterior(tempObject, tonumber(row["objectInterior"]))
			setElementFrozen(tempObject, true)
			table.insert(gates, tempObject)
			--exports.pool:allocateElement(tempObject, false, true)
		end
	end
end

--Exported (Exciter 2014.07.12: Exported functions for creating/destroying non-db gates, for use by other scripts)
function createGate(model,x,y,z,rx,ry,rz,x2,y2,z2,rx2,ry2,rz2,int,dim,autocloseTime,movementTime,gateType,securityParameters,triggerDistance,triggerDistanceVehicle,sound)
	local tempObject = createObject(model, x, y, z, rx, ry, rz)
	if tempObject then
		local tempTable = { }
		tempTable["startPosition"] = { x, y, z, rx, ry, rz }
		tempTable["endPosition"] = { x2, y2, z2, rx2, ry2, rz2 }
		tempTable["state"] = false
		tempTable["timer"] = false
		tempTable["type"] = gateType or 1
		tempTable["autocloseTime"] = autocloseTime or -1
		tempTable["movementTime"] = movementTime or 3500
		tempTable["gateSecurityParameters"] = securityParameters or ""
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:parameters", tempTable, false)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:closed", tempTable["startPosition"], true)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:id", -1, false)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:edit", false, false)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:busy", false, false)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate", true, true)
		if not triggerDistance then triggerDistance = false else triggerDistance = tonumber(triggerDistance) or 35 end
		if not triggerDistanceVehicle then triggerDistanceVehicle = false else triggerDistanceVehicle = tonumber(triggerDistanceVehicle) or 35 end
		if not sound then sound = false else sound = tostring(sound) end
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:triggerDistance", triggerDistance, true)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:triggerDistanceVehicle", triggerDistanceVehicle, true)
		exports.anticheat:changeProtectedElementDataEx(tempObject, "gate:sound", sound, false)
		setElementDimension(tempObject, dim)
		setElementInterior(tempObject, int)
		if triggerDistance then
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate.triggerdistance", triggerDistance, true)
		end
		if sound then
			exports.anticheat:changeProtectedElementDataEx(tempObject, "gate.sound", sound, false)
		end
		table.insert(gates, tempObject)
		return tempObject
	else
		return false
	end
end

function removeGate(element)
	if not isElement(element) then return end
	local position
	for k,v in ipairs(gates) do
		if(v == element) then
			position = k
			break
		end
	end
	if position then
		table.remove(gates, position)
	end
	destroyElement(element)
end

--[[
Gate types:
1. /gate for everyone
2. /gate for everyone with password
3. /gate with item
4. /gate with item and itemvalue ending on *
5. open with /gate and keypad
6. colsphere trigger
7. /gate for person in faction
8. query string which allows a variety of conditionals (ex: 170=mansion gate AND 168 OR PILOT) //Exciter
9. for person with access to given vehicle ID (vehicle key, member of vehicles faction, or admin on duty) //Exciter
10. gate that only work with the keycard item, whereas the item value and gate password need to be a exact match //Exciter
]]
