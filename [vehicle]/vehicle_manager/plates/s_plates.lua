--[[
	Keeps where the number plates are on the vehicle models, and tells every player.
]]

local FIRST_MODEL, LAST_MODEL = 400, 611

local places = {} -- by model
local readyPlayers = {}
local isLoaded = false

local function getName(model)
	return ("%s (%d)"):format(getVehicleNameFromModel(model) or "vehicle", model)
end

addEvent("vehlib:plates:ready", true)
addEventHandler("vehlib:plates:ready", resourceRoot, function()
	readyPlayers[client] = true
	if isLoaded then
		triggerClientEvent(client, "vehlib:plates:all", resourceRoot, places)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	readyPlayers[source] = nil
end)

local function answer(player, isSaved, text)
	if isElement(player) then
		triggerClientEvent(player, "vehlib:plates:saved", resourceRoot, isSaved, text)
	end
end

-- Without a rear and a front plate, the model has none any more.
addEvent("vehlib:plates:save", true)
addEventHandler("vehlib:plates:save", resourceRoot, function(model, newPlaces)
	local player, integration = client, exports.integration
	if not integration:isPlayerVehicleConsultant(player) and not integration:isPlayerLeadAdmin(player) then
		return
	end
	newPlaces = VehiclePlates.clean(newPlaces)
	if not isLoaded or not newPlaces or type(model) ~= "number" or not (model >= FIRST_MODEL and model <= LAST_MODEL) or model ~= math.floor(model)
		or not exports.vehicle:hasVehiclePlates(model) then
		return answer(player, false, "This can't be saved.")
	end

	newPlaces.isModded = getModdedVehicles()[model] == true
	local isEmpty = not newPlaces.rear and not newPlaces.front
	local function finish(query)
		if not dbPoll(query, 0) then
			return answer(player, false, "The database didn't save it.")
		end
		places[model] = not isEmpty and newPlaces or nil
		for other in pairs(readyPlayers) do
			triggerClientEvent(other, "vehlib:plates:changed", resourceRoot, model, places[model])
		end
		answer(player, true, isEmpty and getName(model) .. " has no placed plates any more." or ("Saved. Every %s shows its number now."):format(getName(model)))
		if isElement(player) then
			exports.logs:dbLog(player, 4, player, "NUMBER PLATES " .. (isEmpty and "REMOVED FROM" or "PLACED ON") .. " MODEL " .. model)
		end
	end
	local connection = mysql:getConn("mta")
	if isEmpty then
		dbQuery(finish, connection, "DELETE FROM `vehicle_plates` WHERE `model` = ?", model)
	else
		dbQuery(finish, connection, "INSERT INTO `vehicle_plates` (`model`, `places`, `updated_by`) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE `places` = VALUES(`places`), `updated_by` = VALUES(`updated_by`)",
			model, toJSON(newPlaces, true), tonumber(getElementData(player, "account:id")) or 0)
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	local connection = mysql:getConn("mta")
	dbExec(connection, [[
		CREATE TABLE IF NOT EXISTS `vehicle_plates` (
			`model` INT NOT NULL PRIMARY KEY,
			`places` TEXT NOT NULL,
			`updated_by` INT NOT NULL DEFAULT 0,
			`updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
		)
	]])
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			return outputDebugString("[Number plates] Could not load the places from the database.", 1)
		end
		for _, row in ipairs(rows) do
			places[tonumber(row.model)] = VehiclePlates.clean(fromJSON(row.places))
		end
		isLoaded = true
		for player in pairs(readyPlayers) do
			triggerClientEvent(player, "vehlib:plates:all", resourceRoot, places)
		end
	end, connection, "SELECT `model`, `places` FROM `vehicle_plates`")
end)
