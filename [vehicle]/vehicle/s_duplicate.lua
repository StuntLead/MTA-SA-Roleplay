-- /dupveh [vehicle ID]: makes a copy of a vehicle next to the admin. Everything is the same, but the number plate is new.

-- Items that belong to the vehicle itself. All other items stay in the first vehicle, or money and weapons would double.
local EQUIPMENT = {
	61, -- Emergency Light Strobes
	84, -- Radar Detector
	85, 261, 269, -- Emergency Sirens
	118, -- Toll Pass
	130, -- Vehicle Alarm System
	139, -- Vehicle Tracker
	140, 144, -- Orange Light Strobes, Yellow Strobe
	143, -- Mobile Data Terminal
	264, -- VMAT ADS-B
	276, -- Dash Cam
	284, -- ANPR System
}

local VEHICLE_KEY = 3

local function getConnection()
	return exports.mysql:getConn("mta")
end

local function query(text, ...)
	local handle = dbQuery(getConnection(), text, ...)
	if not handle then
		return
	end
	local rows, code, reason = dbPoll(handle, 10000)
	if not rows then
		if rows == nil then
			dbFree(handle)
		end
		outputDebugString(("[/dupveh] The database said: %s (%s)"):format(tostring(reason), tostring(code)), 1)
	end
	return rows
end

local function getFreePlate()
	local plate
	for _ = 1, 10 do
		plate = ("%s%s%d %d"):format(string.char(math.random(65, 90)), string.char(math.random(65, 90)), math.random(0, 9), math.random(1000, 9999))
		local rows = query("SELECT `id` FROM `vehicles` WHERE `plate` = ? LIMIT 1", plate)
		if rows and #rows == 0 then
			break
		end
	end
	return plate
end

-- Writes a row with other values in some columns. The names in changes are in small letters, "NOW()" is the time.
local function insertRow(tableName, row, changes)
	local columns, values = {}, {}
	for column, value in pairs(row) do
		local change = changes[column:lower()]
		if change ~= nil then
			value = change
		end
		if value == false then -- how the database sends an empty value
			table.insert(columns, ("`%s` = NULL"):format(column))
		elseif value == "NOW()" then
			table.insert(columns, ("`%s` = NOW()"):format(column))
		else
			table.insert(columns, ("`%s` = ?"):format(column))
			table.insert(values, value)
		end
	end
	return query(("INSERT INTO `%s` SET %s"):format(tableName, table.concat(columns, ", ")), unpack(values))
end

-- The handling and name of this one vehicle, its tuning parts and its equipment.
local function copyExtras(from, to)
	local custom = query("SELECT * FROM `vehicles_custom` WHERE `id` = ?", from)
	if custom and custom[1] then
		query("DELETE FROM `vehicles_custom` WHERE `id` = ?", to)
		insertRow("vehicles_custom", custom[1], { id = to })
	end

	local tuning = query("SELECT * FROM `vehicle_tuning` WHERE `vehicle_id` = ?", from)
	exports.vehicle_manager:setVehicleTuning(to, tuning and tuning[1] or {})

	query("INSERT INTO `items` (`type`, `owner`, `itemID`, `itemValue`, `metadata`) SELECT `type`, ?, `itemID`, `itemValue`, `metadata` FROM `items` "
		.. "WHERE `type` = 2 AND `owner` = ? AND `itemID` IN (" .. table.concat(EQUIPMENT, ", ") .. ")", to, from)
end

-- Returns false if the owner has no space for the key.
local function giveKey(owner, id)
	exports["item-system"]:deleteAll(VEHICLE_KEY, id) -- of a vehicle that had this ID before
	local player = exports.global:getPlayerFromCharacterID(owner)
	if not player then -- not in the game: the key is there at the next login
		return query("INSERT INTO `items` (`type`, `owner`, `itemID`, `itemValue`) VALUES (1, ?, ?, ?)", owner, VEHICLE_KEY, id) and true or false
	end
	return exports.global:giveItem(player, VEHICLE_KEY, id) == true
end

function duplicateVehicle(player, command, text)
	if not hasCreatePermission(player) then
		return
	end
	local from = tonumber(text)
	if not from then
		outputChatBox("SYNTAX: /" .. command .. " [vehicle ID]", player, 255, 194, 14)
		outputChatBox("Makes a copy of a vehicle next to you, with a new number plate.", player, 255, 194, 14)
		return
	elseif from < 1 then
		outputChatBox("A temporary vehicle can't be copied.", player, 255, 100, 100)
		return
	end

	local original = exports.pool:getElement("vehicle", from)
	if original then
		saveVehicle(original) -- so the copy has the fuel, the damage and the distance it has now
	end
	local rows = query("SELECT * FROM `vehicles` WHERE `id` = ? AND `deleted` = 0", from)
	local row = rows and rows[1]
	if not row then
		outputChatBox(rows and "There is no vehicle with the ID " .. from .. "." or "The database doesn't answer. Try it again.", player, 255, 100, 100)
		return
	end

	local owner = tonumber(row.owner) or -1
	local ownerPlayer = owner > 0 and exports.global:getPlayerFromCharacterID(owner)
	if ownerPlayer and not exports.global:canPlayerBuyVehicle(ownerPlayer) then
		outputChatBox("The owner, " .. getPlayerName(ownerPlayer):gsub("_", " ") .. ", can't have more vehicles.", player, 255, 100, 100)
		return
	end

	local free = query("SELECT " .. exports.mysql:getSmallestID("vehicles") .. " AS `id`")
	local id = free and free[1] and tonumber(free[1].id)
	local _, _, rotation = getElementRotation(player)
	local x, y, z = getElementPosition(player)
	x, y = x + math.cos(math.rad(rotation)) * 5, y + math.sin(math.rad(rotation)) * 5
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	local plate = getFreePlate()
	local isDone = id and insertRow("vehicles", row, {
		id = id, plate = plate,
		x = x, y = y, z = z, rotx = 0, roty = 0, rotz = rotation, interior = interior, dimension = dimension,
		currx = x, curry = y, currz = z, currrx = 0, currry = 0, currrz = rotation, currinterior = interior, currdimension = dimension,
		engine = 0, lights = 0, sirens = 0, locked = 1, handbrake = 0, hotwired = 0, impounded = 0, stolen = 0,
		creationdate = "NOW()", lastused = "NOW()", deleteddate = false, createdby = tonumber(getElementData(player, "account:id")) or 0,
	})
	if not isDone then
		outputChatBox("The copy could not be saved in the database.", player, 255, 100, 100)
		return
	end
	copyExtras(from, id)
	local hasKey = owner < 1 or giveKey(owner, id)
	reloadVehicle(id)

	local name = original and getVehicleName(original) or getVehicleNameFromModel(tonumber(row.model) or 0) or "vehicle"
	outputChatBox(("Vehicle #%d (%s) is copied. The copy has the ID %d and the plate %s."):format(from, name, id, plate), player, 0, 255, 0)
	outputChatBox("It is next to you, locked. Sirens, strobes and other equipment are copied, all other items are not.", player, 0, 255, 0)
	if not hasKey then
		outputChatBox("The owner didn't get the key. Give it with /giveitem [player] " .. VEHICLE_KEY .. " " .. id .. ".", player, 255, 194, 14)
	elseif ownerPlayer and ownerPlayer ~= player then
		outputChatBox(("You got a new vehicle: %s (ID #%d, plate %s). The key is in your inventory."):format(name, id, plate), ownerPlayer, 255, 194, 14)
	end

	exports.vehicle_manager:addVehicleLogs(id, command .. " of vehicle #" .. from, player)
	exports.logs:dbLog(player, 6, { "ve" .. id, "ve" .. from }, ("DUPVEH '%s' #%d -> #%d"):format(name, from, id))
	local isHidden = (tonumber(getElementData(player, "hiddenadmin")) or 0) ~= 0
	local admin = isHidden and "A Hidden Admin" or ("%s %s (%s)"):format(tostring(exports.global:getPlayerAdminTitle(player)), getPlayerName(player), tostring(getElementData(player, "account:username")))
	exports.global:sendMessageToAdmins(("AdmCmd: %s has copied the %s #%d. The new vehicle is #%d."):format(admin, name, from, id))
end
addCommandHandler("dupveh", duplicateVehicle, false, false)
