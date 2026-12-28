--[[
	Keeps the parts of every vehicle and puts them on it.

	The parts change the handling only while the vehicle is on the map. The database keeps the handling without them, so
	the handling editor always has to see a vehicle without parts: startEditing takes them off and stopEditing puts them
	on again. In the editor, parts can be tried on the vehicle. They are gone when it is closed.

	Temporary vehicles have an id below 0. Their parts are not in the database and are gone with the vehicle.
]]

local installedParts = {} -- [vehicle id] = { engine = level, turbo = level, brakes = level, tires = level }
local stockHandling = {} -- [vehicle] = the values that the parts have changed, as they were before
local editors = {} -- [vehicle] = the player who has it open in the handling editor
local triedParts = {} -- [vehicle] = the parts that this player tries on it, like in installedParts

local function writeHandling(vehicle, values)
	for _, property in ipairs(VehicleTuning.HANDLING) do
		setVehicleHandling(vehicle, property, values[property])
	end
end

local function readHandling(vehicle)
	local handling, values = getVehicleHandling(vehicle), {}
	for _, property in ipairs(VehicleTuning.HANDLING) do
		values[property] = handling[property]
	end
	return values
end

-- Takes the effect of the parts off the vehicle. They are still installed.
function VehicleTuning.release(vehicle)
	if stockHandling[vehicle] then
		writeHandling(vehicle, stockHandling[vehicle])
		stockHandling[vehicle] = nil
	end
end

-- Has to be called again after the handling of the vehicle was loaded.
function VehicleTuning.apply(vehicle)
	VehicleTuning.release(vehicle)
	if not VehicleTuning.isTunable(vehicle) then
		return
	end

	local installed = installedParts[getElementData(vehicle, "dbid")]
	if installed then
		-- For the vehicle information.
		local names = {}
		for _, category in ipairs(VehicleTuning.CATEGORIES) do
			local part = category.parts[installed[category.key]]
			names[category.key] = part and part.name
		end
		exports.anticheat:setEld(vehicle, "tuning", names, "all")
	end

	local parts = installed
	if editors[vehicle] then
		parts = triedParts[vehicle]
	end
	if parts and VehicleTuning.hasParts(parts) then
		local handling = readHandling(vehicle)
		stockHandling[vehicle] = handling
		writeHandling(vehicle, VehicleTuning.calculate(handling, parts, getVehicleType(vehicle)))
	end
end

-- Changes handling values, no matter if there are parts on the vehicle. They come on top of the new values.
function VehicleTuning.changeHandling(vehicle, changes)
	VehicleTuning.release(vehicle)
	Handling.write(vehicle, changes)
	VehicleTuning.apply(vehicle)
end

function VehicleTuning.getInstalled(vehicle)
	return installedParts[getElementData(vehicle, "dbid")] or {}
end

-- The speed limit without an engine from the shop.
function VehicleTuning.getStockLimit(vehicle)
	return VehicleTuning.getLimit(stockHandling[vehicle] or getVehicleHandling(vehicle))
end

-- parts holds the new level of each category that changes, 0 is stock.
function VehicleTuning.install(vehicle, parts)
	local id = getElementData(vehicle, "dbid")
	local installed = installedParts[id] or {}
	installedParts[id] = installed
	for category, level in pairs(parts) do
		installed[category] = level
	end
	if id > 0 then
		dbExec(exports.mysql:getConn("mta"), "REPLACE INTO vehicle_tuning SET vehicle_id=?, engine=?, turbo=?, brakes=?, tires=?",
			id, installed.engine or 0, installed.turbo or 0, installed.brakes or 0, installed.tires or 0)
	end
	VehicleTuning.apply(vehicle)
end

-- Exported. The parts of a vehicle that is on the map.
function installVehicleTuning(vehicle, parts)
	VehicleTuning.install(vehicle, parts)
end

-- Exported. The parts of a new vehicle that isn't loaded yet.
function setVehicleTuning(id, parts)
	id = tonumber(id)
	installedParts[id] = { engine = parts.engine or 0, turbo = parts.turbo or 0, brakes = parts.brakes or 0, tires = parts.tires or 0 }
	local installed = installedParts[id]
	dbExec(exports.mysql:getConn("mta"), "REPLACE INTO vehicle_tuning SET vehicle_id=?, engine=?, turbo=?, brakes=?, tires=?",
		id, installed.engine, installed.turbo, installed.brakes, installed.tires)
end

-- When a vehicle is deleted for good, because the next new vehicle gets its id.
function VehicleTuning.forget(id)
	installedParts[tonumber(id)] = nil
	dbExec(exports.mysql:getConn("mta"), "DELETE FROM vehicle_tuning WHERE vehicle_id=?", id)
end

---- The handling editor

function VehicleTuning.startEditing(vehicle, player)
	editors[vehicle] = player
	VehicleTuning.release(vehicle)
end

function VehicleTuning.isEdited(vehicle)
	return editors[vehicle] ~= nil
end

local function stopEditing(vehicle, player)
	if isElement(vehicle) and editors[vehicle] == player then
		editors[vehicle] = nil
		triedParts[vehicle] = nil
		VehicleTuning.apply(vehicle)
	end
end

-- Puts parts on a vehicle that is open in the handling editor, only to try them. Without parts it takes them off again.
addEvent("tuning:try", true)
addEventHandler("tuning:try", resourceRoot, function(vehicle, parts)
	if not isElement(vehicle) or type(parts) ~= "table" or getPedOccupiedVehicle(client) ~= vehicle or getVehicleController(vehicle) ~= client then
		return
	elseif getElementData(vehicle, "isTestDriveCar") == client and (canAccessVehicleManager(client) or exports.integration:isPlayerSupporter(client)) then
		editors[vehicle] = client -- a test drive from the vehicle library, not one from a car shop
	elseif editors[vehicle] ~= client then
		return
	end

	triedParts[vehicle] = {}
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		triedParts[vehicle][category.key] = category.parts[parts[category.key]] and parts[category.key]
	end
	VehicleTuning.apply(vehicle)
end)

addEvent("handlingSystem:closed", true)
addEventHandler("handlingSystem:closed", root, function(vehicle)
	stopEditing(vehicle, client)
end)

addEventHandler("onVehicleExit", root, function(player)
	stopEditing(source, player)
end)

addEventHandler("onPlayerQuit", root, function()
	for vehicle, player in pairs(editors) do
		if player == source then
			stopEditing(vehicle, player)
		end
	end
end)

---- Loading

addEventHandler("onElementDestroy", root, function()
	stockHandling[source] = nil
	editors[source] = nil
	triedParts[source] = nil
	if getElementType(source) == "vehicle" then
		local id = tonumber(getElementData(source, "dbid"))
		if id and id < 0 then
			installedParts[id] = nil
		end
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	local connection = exports.mysql:getConn("mta")
	dbExec(connection, [[
		CREATE TABLE IF NOT EXISTS `vehicle_tuning` (
			`vehicle_id` INT NOT NULL PRIMARY KEY,
			`engine` TINYINT NOT NULL DEFAULT 0,
			`turbo` TINYINT NOT NULL DEFAULT 0,
			`brakes` TINYINT NOT NULL DEFAULT 0,
			`tires` TINYINT NOT NULL DEFAULT 0
		)
	]])
	-- Vehicles that were deleted directly in the database.
	dbExec(connection, "DELETE FROM vehicle_tuning WHERE vehicle_id NOT IN (SELECT id FROM vehicles)")
	dbQuery(function(query)
		for _, row in ipairs(dbPoll(query, 0) or {}) do
			installedParts[tonumber(row.vehicle_id)] = {
				engine = tonumber(row.engine), turbo = tonumber(row.turbo), brakes = tonumber(row.brakes), tires = tonumber(row.tires),
			}
		end
		-- The ones that are on the map already. All others get their parts when they are loaded.
		for _, vehicle in ipairs(getElementsByType("vehicle")) do
			VehicleTuning.apply(vehicle)
		end
	end, connection, "SELECT * FROM vehicle_tuning")
end)

-- Otherwise the next start would take the tuned handling for the normal one.
addEventHandler("onResourceStop", resourceRoot, function()
	for vehicle in pairs(stockHandling) do
		VehicleTuning.release(vehicle)
	end
end)
