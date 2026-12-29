--[[
	The handling history of the vehicle library: who changed which value, and when. It remembers the handling of an entry
	in /vehlib, and the handling of single vehicles that belong to the entry (/editveh).

	local record = HandlingHistory.start(vehicle, isUnique)
	-- the handling is saved in the database here
	HandlingHistory.finish(record, player)
]]

HandlingHistory = {}

local LIMIT = 100 -- so many changes are shown
local PRECISION = 0.0006 -- of the value: smaller differences only come from saving it as text
local IGNORED = { modelFlags = true } -- it's never loaded into a vehicle
local NAMES = {
	turnMass = "Turn Mass", percentSubmerged = "Percent Submerged", numberOfGears = "Number of Gears", engineType = "Engine Type", ABS = "ABS",
	suspensionHighSpeedDamping = "Suspension High Speed Damping", suspensionUpperLimit = "Suspension Upper Limit", seatOffsetDistance = "Seat Offset",
	collisionDamageMultiplier = "Collision Damage", monetary = "Monetary", handlingFlags = "Handling Flags", headLight = "Head Light", tailLight = "Tail Light",
	animGroup = "Animation Group",
}

---- What a vehicle has

-- By name, with the three parts of centerOfMass on their own like in the editor. values: from the game or from the database
local function toNames(values, isFromDatabase)
	local named = {}
	for index, handling in ipairs(handlings) do
		local ref = handling[1]
		local value = values[ref]
		if isFromDatabase then
			value = values[index]
			if value == nil then
				value = values[tostring(index)]
			end
		end
		if ref == "centerOfMass" and type(value) == "table" then
			named.centerOfMassX, named.centerOfMassY, named.centerOfMassZ = value[1] or value["1"], value[2] or value["2"], value[3] or value["3"]
		elseif not IGNORED[ref] and type(value) ~= "table" then
			named[ref] = value
		end
	end
	return named
end

local function decode(text)
	local values = type(text) == "string" and text ~= "" and fromJSON(text)
	return type(values) == "table" and toNames(values, true) or nil
end

local function select(query)
	return mysql:query_fetch_assoc(query .. " LIMIT 1") or nil
end

-- As it is in the database now. Without a saved handling it's the one of the model
local function read(record)
	local row
	if record.vehicle > 0 then
		row = select("SELECT `handling` FROM `vehicles_custom` WHERE `id` = " .. record.vehicle)
	end
	row = row or select("SELECT `handling` FROM `vehicles_shop` WHERE `id` = " .. record.shop .. (record.vehicle > 0 and " AND `enabled` = 1" or ""))
	return row and decode(row.handling) or toNames(getModelHandling(record.model))
end

---- Remember

-- isUnique: only this vehicle is changed, not all of its kind. Returns nothing if the vehicle has no entry
function HandlingHistory.start(vehicle, isUnique)
	local shop, id = tonumber(getElementData(vehicle, "vehicle_shop_id")), tonumber(getElementData(vehicle, "dbid"))
	if not shop or shop < 1 or isUnique and (not id or id < 1) then
		return nil
	end
	local record = { shop = math.floor(shop), vehicle = isUnique and math.floor(id) or 0, model = getElementModel(vehicle) }
	record.before = read(record)
	return record
end

local function isSame(old, new)
	if type(old) == "number" and type(new) == "number" then
		return math.abs(old - new) <= math.max(math.abs(old), math.abs(new), 0.01) * PRECISION
	end
	return tostring(old) == tostring(new)
end

function HandlingHistory.finish(record, player)
	if not record then
		return
	end
	local changes, isChanged = {}, false
	for ref, value in pairs(read(record)) do
		local old = record.before[ref]
		if old ~= nil and not isSame(old, value) then
			changes[ref] = { old, value }
			isChanged = true
		end
	end
	if isChanged then
		dbExec(mysql:getConn("mta"), "INSERT INTO `vehicle_handling_history` (`shop_id`, `vehicle_id`, `account`, `changes`, `changed_at`) VALUES (?, ?, ?, ?, NOW())",
			record.shop, record.vehicle, tonumber(getElementData(player, "account:id")) or 0, toJSON(changes, true))
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	dbExec(mysql:getConn("mta"), [[
		CREATE TABLE IF NOT EXISTS `vehicle_handling_history` (
			`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
			`shop_id` INT NOT NULL,
			`vehicle_id` INT NOT NULL DEFAULT 0,
			`account` INT NOT NULL DEFAULT 0,
			`changes` TEXT NOT NULL,
			`changed_at` DATETIME NOT NULL,
			INDEX (`shop_id`)
		)
	]])
end)

---- Show

-- In the order of the editor, then what is not in it
local function getOrder()
	local order = { "driveType" }
	for _, value in ipairs(handlingValues) do
		table.insert(order, value.ref)
	end
	for _, handling in ipairs(handlings) do
		if NAMES[handling[1]] then
			table.insert(order, handling[1])
		end
	end
	return order
end

local function toText(ref, value)
	if type(value) ~= "number" then
		return tostring(value)
	elseif ref == "handlingFlags" then
		return ("0x%X"):format(value)
	end
	return tostring(tonumber(("%.5g"):format(value)))
end

addEvent("vehlib:handlingHistory", true)
addEventHandler("vehlib:handlingHistory", resourceRoot, function(id)
	local player = client
	if type(id) ~= "number" or id < 1 or id ~= math.floor(id) or not canOpenLibrary(player) then
		return
	end
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not isElement(player) then
			return
		end
		local list, order = rows and {}, getOrder()
		for _, row in ipairs(rows or {}) do
			local changes, values = fromJSON(row.changes) or {}, {}
			for _, ref in ipairs(order) do
				local change = changes[ref]
				if change then
					table.insert(values, { Handling.getName(ref) or NAMES[ref], toText(ref, change[1]), toText(ref, change[2]) })
				end
			end
			table.insert(list, { account = tonumber(row.account), vehicle = tonumber(row.vehicle_id), time = tostring(row.changed_at), values = values })
		end
		triggerClientEvent(player, "vehlib:handlingHistory", resourceRoot, id, list or false)
	end, mysql:getConn("mta"), "SELECT `vehicle_id`, `account`, `changes`, `changed_at` FROM `vehicle_handling_history` WHERE `shop_id` = ? ORDER BY `id` DESC LIMIT " .. LIMIT, id)
end)
