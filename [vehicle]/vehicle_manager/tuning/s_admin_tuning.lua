--[[
	ADM: Tuning in the right-click menu of a vehicle: staff on duty can put any part on any vehicle, and take it off again.
	Nobody pays for it, and nobody gets GameCoins back for a part that is taken off.
]]

local MAX_DISTANCE = 15

local function canTune(player)
	return exports.global:isStaffOnDuty(player) and (exports.integration:isPlayerTrialAdmin(player) or exports.integration:isPlayerScripter(player))
end

-- Why nobody can change the parts of this vehicle now, or nothing if it is fine.
local function getProblem(player, vehicle)
	local x, y, z = getElementPosition(player)
	if getElementDimension(player) ~= getElementDimension(vehicle) or getElementInterior(player) ~= getElementInterior(vehicle)
		or getDistanceBetweenPoints3D(x, y, z, getElementPosition(vehicle)) > MAX_DISTANCE then
		return "You are too far away from the vehicle."
	elseif getElementData(vehicle, "isTestDriveCar") then
		return "This is a test drive. Use the Tuning tab of the handling editor for it."
	elseif not tonumber(getElementData(vehicle, "dbid")) or not VehicleTuning.isTunable(vehicle) then
		return "This kind of vehicle has no tuning parts."
	elseif VehicleTuning.isEdited(vehicle) then
		return "Someone has this vehicle open in the handling editor."
	end
end

local function getPartName(category, level)
	return category.parts[level] and category.parts[level].name or category.stock
end

-- For example "Engine Stock to V8, Tires Toyo to Stock", and only the parts that really change.
local function readChanges(vehicle, wanted)
	local installed, changes, texts = VehicleTuning.getInstalled(vehicle), {}, {}
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		local level, current = wanted[category.key], installed[category.key] or 0
		if (level == 0 or category.parts[level]) and level ~= current then
			changes[category.key] = level
			table.insert(texts, ("%s %s to %s"):format(category.name, getPartName(category, current), getPartName(category, level)))
		end
	end
	return changes, table.concat(texts, ", ")
end

local function showParts(player, vehicle, message)
	triggerClientEvent(player, "tuning:admin:show", resourceRoot, vehicle, {
		installed = VehicleTuning.getInstalled(vehicle),
		stockLimit = VehicleTuning.getStockLimit(vehicle),
	}, message)
end

addEvent("tuning:admin:open", true)
addEventHandler("tuning:admin:open", resourceRoot, function(vehicle)
	if canTune(client) and isElement(vehicle) and getElementType(vehicle) == "vehicle" then
		local problem = getProblem(client, vehicle)
		if problem then
			exports.hud:sendBottomNotification(client, "Vehicle Tuning", problem)
		else
			showParts(client, vehicle)
		end
	end
end)

-- parts holds the wanted level of one or more categories, 0 is stock.
addEvent("tuning:admin:install", true)
addEventHandler("tuning:admin:install", resourceRoot, function(vehicle, parts)
	if not canTune(client) or not isElement(vehicle) or getElementType(vehicle) ~= "vehicle" or type(parts) ~= "table" then
		return
	end
	local problem = getProblem(client, vehicle)
	if problem then
		showParts(client, vehicle, problem)
		return
	end

	local changes, text = readChanges(vehicle, parts)
	if next(changes) == nil then
		showParts(client, vehicle, "Nothing had to change.")
		return
	end
	VehicleTuning.install(vehicle, changes)

	local id = getElementData(vehicle, "dbid")
	if id > 0 then
		addVehicleLogs(id, "Admin tuning: " .. text, client)
	end
	exports.logs:dbLog(client, 6, vehicle, "ADMIN TUNING " .. text)
	showParts(client, vehicle, "Done: " .. text .. ".")
end)
