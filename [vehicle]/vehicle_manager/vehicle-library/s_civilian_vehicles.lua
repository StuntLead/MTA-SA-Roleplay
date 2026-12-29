--[[
	The vehicles of /makecivveh belong to nobody. Each of them is connected to an entry of the library, so it has the name,
	the doors and the handling of this entry. Without one the vehicle is as in the normal game.
]]

local function query(...)
	return dbPoll(dbQuery(exports.mysql:getConn("mta"), ...), -1) or {}
end

-- Exported. The enabled entries of a model of the game, the oldest one first: { { id, name }, ... }
function getLibraryEntries(model)
	local entries = {}
	for index, row in ipairs(query("SELECT `id`, `vehbrand`, `vehmodel` FROM `vehicles_shop` WHERE `vehmtamodel` = ? AND `enabled` = 1 ORDER BY `id`", model)) do
		entries[index] = { id = tonumber(row.id), name = ("%s %s"):format(row.vehbrand or "", row.vehmodel or "") }
	end
	return entries
end

function isCivilianVehicle(vehicle)
	return getElementData(vehicle, "owner") == -2 and getElementData(vehicle, "faction") == -1
end

-- A vehicle without an entry, or with one that was deleted, gets the oldest enabled entry of its model. Those in the world
-- change right away. The queries wait for their answer, so vehicle_load finds the entries when the server starts.
local function connectVehicles()
	local rows = query("SELECT v.`id`, MIN(s.`id`) AS `entry` FROM `vehicles` v JOIN `vehicles_shop` s ON s.`vehmtamodel` = v.`model` AND s.`enabled` = 1 "
		.. "LEFT JOIN `vehicles_shop` old ON old.`id` = v.`vehicle_shop_id` AND old.`vehmtamodel` = v.`model` "
		.. "WHERE v.`owner` = -2 AND v.`faction` = -1 AND v.`deleted` = 0 AND old.`id` IS NULL GROUP BY v.`id`")
	for _, row in ipairs(rows) do
		dbExec(exports.mysql:getConn("mta"), "UPDATE `vehicles` SET `vehicle_shop_id` = ? WHERE `id` = ?", row.entry, row.id)
		local vehicle = exports.pool:getElement("vehicle", row.id)
		if isElement(vehicle) then
			exports.anticheat:setEld(vehicle, "vehicle_shop_id", tonumber(row.entry), "all")
			loadCustomVehProperties(vehicle)
		end
	end
	if #rows > 0 then
		outputServerLog(("[VEHICLE LIBRARY] %d vehicles of /makecivveh are connected to their entry now."):format(#rows))
	end
end
addEventHandler("onResourceStart", resourceRoot, connectVehicles)
addEventHandler("vehlib:changed", resourceRoot, connectVehicles)
