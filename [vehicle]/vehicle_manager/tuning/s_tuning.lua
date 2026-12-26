--[[
	Keeps the parts of every vehicle and puts them on it.

	The parts change the handling only while the vehicle is on the map. The database keeps the handling without them, so
	the handling editor always has to see a vehicle without parts: startEditing takes them off and stopEditing puts them
	on again.
]]

local installedParts = {} -- [vehicle id] = { engine = level, turbo = level, brakes = level, tires = level }
local stockHandling = {} -- [vehicle] = the values that the parts have changed, as they were before
local editors = {} -- [vehicle] = the player who has it open in the handling editor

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
	local installed = installedParts[getElementData(vehicle, "dbid")]
	if not installed or not VehicleTuning.isTunable(vehicle) then
		return
	end

	-- For the vehicle information.
	local names = {}
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		local part = category.parts[installed[category.key]]
		names[category.key] = part and part.name
	end
	exports.anticheat:setEld(vehicle, "tuning", names, "all")

	if not editors[vehicle] then
		local handling = readHandling(vehicle)
		stockHandling[vehicle] = handling
		writeHandling(vehicle, VehicleTuning.calculate(handling, installed, getVehicleType(vehicle)))
	end
end

function VehicleTuning.getInstalled(vehicle)
	return installedParts[getElementData(vehicle, "dbid")] or {}
end

-- The speed limit without an engine from the shop.
function VehicleTuning.getStockLimit(vehicle)
	return VehicleTuning.getLimit(stockHandling[vehicle] or getVehicleHandling(vehicle))
end

function VehicleTuning.install(vehicle, category, level)
	local id = getElementData(vehicle, "dbid")
	local installed = installedParts[id] or {}
	installedParts[id] = installed
	installed[category] = level
	dbExec(exports.mysql:getConn("mta"), "REPLACE INTO vehicle_tuning SET vehicle_id=?, engine=?, turbo=?, brakes=?, tires=?",
		id, installed.engine or 0, installed.turbo or 0, installed.brakes or 0, installed.tires or 0)
	VehicleTuning.apply(vehicle)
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
		VehicleTuning.apply(vehicle)
	end
end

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
