-- Vehicles, properties, warrants, APBs, plates for the ANPR, the impound and the accounts.

-- Rows of { person or plate, description, officer, id, organization, time }. pd-system reads the plates for its ANPR.
local apbs, plates = {}, {}
local stolen = {} -- [ID of a vehicle] = true if it's reported as stolen

---- Vehicles

local function getColor(text)
	local color = type(text) == "string" and fromJSON(text)
	if type(color) == "table" and tonumber(color[1]) then
		return { tonumber(color[1]), tonumber(color[2]) or 0, tonumber(color[3]) or 0 }
	end
end

local function getPlateEntry(plate)
	for _, row in ipairs(plates) do
		if row[1] == plate then
			return { id = row[4], text = row[2], officer = row[3] }
		end
	end
end

Mdc.on("vehicle", "canSeeVehicles", function(_, data, access)
	local rows = Mdc.query([[
		SELECT v.*, s.`vehyear`, s.`vehbrand`, s.`vehmodel`, c.`charactername`, f.`name` AS `faction_name`
		FROM `vehicles` v LEFT JOIN `vehicles_shop` s ON s.`id` = v.`vehicle_shop_id`
		LEFT JOIN `characters` c ON c.`id` = v.`owner` LEFT JOIN `factions` f ON f.`id` = v.`faction`
		WHERE v.`id` = ? AND v.`deleted` = 0 AND v.`registered` = 1
	]], tonumber(data.id) or 0)
	local row = rows and rows[1]
	if not row or not Mdc.isVisibleVehicle(row, access) then
		return nil, "This vehicle is not registered."
	end

	local vehicle = {
		id = row.id, plate = row.plate, name = Mdc.getVehicleName(row), model = tonumber(row.model) and getVehicleNameFromModel(tonumber(row.model)),
		color1 = getColor(row.color1), color2 = getColor(row.color2), isStolen = tonumber(row.stolen) == 1,
		owner = Mdc.getName(row.charactername), ownerID = row.charactername and row.owner, faction = row.faction_name,
		plateEntry = getPlateEntry(row.plate), speeding = {}, reports = {},
	}
	local element = exports.pool:getElement("vehicle", row.id)
	if element and (tonumber(getElementData(element, "Impounded")) or 0) ~= 0 then
		local impounder = tonumber(getElementData(element, "impounder"))
		vehicle.impound = {
			name = impounder and exports.factions:getFactionName(impounder) or "the impound",
			canRelease = access.group.impound_can_see and impounder == access.faction,
		}
	end
	for _, entry in ipairs(Mdc.query([[
		SELECT s.*, c.`charactername` FROM `speedingviolations` s LEFT JOIN `characters` c ON c.`id` = s.`personVisible`
		WHERE s.`carID` = ? ORDER BY s.`id` DESC LIMIT 100
	]], row.id) or {}) do
		table.insert(vehicle.speeding, { time = entry.time, speed = entry.speed, area = entry.area, driver = Mdc.getName(entry.charactername) })
	end
	for _, entry in ipairs(Mdc.query("SELECT * FROM `mdc_impounds` WHERE `veh` = ? ORDER BY `id` DESC LIMIT 100", row.id) or {}) do
		table.insert(vehicle.reports, { id = entry.id, officer = Mdc.getName(entry.reporter), time = entry.date, text = entry.content })
	end
	return vehicle
end)

Mdc.on("setStolen", "canSeeVehicles", function(player, data)
	local id, isStolen = tonumber(data.id) or 0, data.isStolen == true
	if not Mdc.query("UPDATE `vehicles` SET `stolen` = ? WHERE `id` = ?", isStolen and 1 or 0, id) then
		return nil, "The database did not accept it."
	end
	stolen[id] = isStolen or nil
	Mdc.log(player, "vehicle " .. id .. (isStolen and " reported as stolen" or " no longer reported as stolen"))
	return true
end)

-- For the ANPR of pd-system
function isReportedStolen(id)
	return stolen[tonumber(id)] == true
end

addEventHandler("onResourceStart", resourceRoot, function()
	dbQuery(function(query)
		for _, row in ipairs(dbPoll(query, 0) or {}) do
			stolen[tonumber(row.id)] = true
		end
	end, exports.mysql:getConn("mta"), "SELECT `id` FROM `vehicles` WHERE `stolen` = 1 AND `deleted` = 0")
end)

---- Properties

local PROPERTY_KINDS = { [0] = "House", [1] = "Business", [2] = "Government", [4] = "House" }

Mdc.on("property", "canSeeProperties", function(_, data)
	local rows = Mdc.query([[
		SELECT i.*, c.`charactername`, f.`name` AS `faction_name` FROM `interiors` i
		LEFT JOIN `characters` c ON c.`id` = i.`owner` LEFT JOIN `factions` f ON f.`id` = i.`faction` WHERE i.`id` = ?
	]], tonumber(data.id) or 0)
	local row = rows and rows[1]
	if not row then
		return nil, "There is no property with this ZIP code."
	end
	local x, y, z = tonumber(row.x) or 0, tonumber(row.y) or 0, tonumber(row.z) or 0
	local within = tonumber(row.dimensionwithin) or 0
	local property = {
		id = row.id, name = row.name, kind = PROPERTY_KINDS[tonumber(row.type)] or "Apartment", cost = tonumber(row.cost) or 0, address = row.address,
		owner = Mdc.getName(row.charactername) or row.faction_name, ownerID = row.charactername and row.owner,
	}
	if within > 0 then
		property.within = within
	else
		property.area, property.x, property.y = getZoneName(x, y, z) .. ", " .. getZoneName(x, y, z, true), x, y
	end
	return property
end)

---- Warrants

function Mdc.getWarrants(access, limit)
	local list = {}
	for _, row in ipairs(Mdc.query([[
		SELECT m.`character` AS `id`, m.`photo`, m.`wanted_details`, c.`charactername`, c.`skin`, w.`charactername` AS `officer`
		FROM `mdc_criminals` m JOIN `characters` c ON c.`id` = m.`character` LEFT JOIN `characters` w ON w.`id` = m.`wanted_by`
		WHERE m.`wanted` = 1 ORDER BY c.`charactername` LIMIT ?
	]], limit) or {}) do
		local photo = tonumber(row.photo)
		table.insert(list, {
			id = row.id, name = Mdc.getName(row.charactername), text = row.wanted_details, officer = Mdc.getOfficer(row.officer, access),
			skin = photo and photo > 0 and photo or tonumber(row.skin) or 0, hasPhoto = Mdc.hasPhoto(row.id),
		})
	end
	return list
end

Mdc.on("warrants", "canSeeWarrants", function(_, _, access)
	return Mdc.getWarrants(access, 100)
end)

---- APBs and plates

local function getShortName(name)
	name = Mdc.getName(name)
	return name and (name:gsub("^(%S)%S* ", "%1")) or "Unknown"
end

local function loadEntries(list, sql, field)
	dbQuery(function(query)
		for _, row in ipairs(dbPoll(query, 0) or {}) do
			table.insert(list, { row[field], row.description or "Unknown", getShortName(row.charactername), tonumber(row.id), row.organization or "Unknown", row.time })
		end
		updateClientAPB()
	end, exports.mysql:getConn("mta"), sql)
end

addEventHandler("onResourceStart", resourceRoot, function()
	loadEntries(apbs, "SELECT a.*, c.`charactername` FROM `mdc_apb` a LEFT JOIN `characters` c ON c.`id` = a.`doneby` ORDER BY a.`time`", "person_involved")
	loadEntries(plates, "SELECT a.*, c.`charactername` FROM `mdc_anpr` a LEFT JOIN `characters` c ON c.`id` = a.`doneby` ORDER BY a.`time`", "vehicle_plate")
end)

function getANPRTable()
	return plates
end

-- For apbbox/, which shows the last ones in police cars
function getAPBTable()
	return apbs
end

-- The newest ones first
local function getEntries(list)
	local entries = {}
	for index = #list, 1, -1 do
		local row = list[index]
		table.insert(entries, { id = row[4], name = Mdc.getName(row[1]), text = row[2], officer = row[3], organization = row[5], time = row[6] })
	end
	return entries
end

Mdc.on("apbs", nil, function()
	return getEntries(apbs)
end)

Mdc.on("plates", "canSeeWarrants", function()
	return getEntries(plates)
end)

function Mdc.countAPBs()
	return #apbs
end

local function add(player, list, sql, name, text, access)
	local time = Mdc.getTime()
	local rows, id = Mdc.query(sql, name, text, tonumber(getElementData(player, "dbid")) or 0, time, tostring(access.group.name))
	if not rows then
		return nil, "The database did not accept it."
	end
	table.insert(list, { name, text, getShortName(getPlayerName(player)), tonumber(id), access.group.name, time })
	Mdc.changed("wanted")
	return true
end

local function remove(list, sql, id)
	for index, row in ipairs(list) do
		if row[4] == tonumber(id) then
			table.remove(list, index)
			Mdc.query(sql, row[4])
			Mdc.changed("wanted")
			return row
		end
	end
end

local EDITORS = { "canAddAPB", "canSeeWarrants" }

Mdc.on("addAPB", EDITORS, function(player, data, access)
	local person, text = Mdc.clean(data.person, 60), Mdc.clean(data.text, 250)
	if text == "" then
		return nil, "Write what happened."
	end
	local isDone, problem = add(player, apbs, "INSERT INTO `mdc_apb` (`person_involved`, `description`, `doneby`, `time`, `organization`) VALUES (?, ?, ?, ?, ?)", person, text, access)
	if isDone then
		updateClientAPB()
		Mdc.log(player, "added the APB " .. person .. ": " .. text)
	end
	return isDone, problem
end)

Mdc.on("removeAPB", EDITORS, function(player, data)
	local row = remove(apbs, "DELETE FROM `mdc_apb` WHERE `id` = ?", data.id)
	if row then
		updateClientAPB()
		Mdc.log(player, "removed the APB " .. tostring(row[1]) .. ": " .. tostring(row[2]))
	end
	return true
end)

Mdc.on("addPlate", EDITORS, function(player, data, access)
	local plate, text = Mdc.clean(data.plate, 20), Mdc.clean(data.text, 250)
	if plate == "" or text == "" then
		return nil, "Write the plate and what the vehicle is wanted for."
	end
	Mdc.log(player, "added the plate " .. plate .. ": " .. text)
	return add(player, plates, "INSERT INTO `mdc_anpr` (`vehicle_plate`, `description`, `doneby`, `time`, `organization`) VALUES (?, ?, ?, ?, ?)", plate, text, access)
end)

Mdc.on("removePlate", EDITORS, function(player, data)
	local row = remove(plates, "DELETE FROM `mdc_anpr` WHERE `id` = ?", data.id)
	if row then
		Mdc.log(player, "removed the plate " .. tostring(row[1]))
	end
	return true
end)

---- Impound

Mdc.on("impound", "impound_can_see", function(_, _, access)
	local lanes = {}
	for _, lane in pairs(exports["tow-system"]:getImpoundLanes(access.faction) or {}) do
		local entry = { lane = tonumber(lane.lane) or 0 }
		local id = tonumber(lane.veh) or 0
		if id ~= 0 then
			local vehicle = exports.pool:getElement("vehicle", id)
			if vehicle and tonumber(getElementData(vehicle, "impounder")) == access.faction and (tonumber(getElementData(vehicle, "Impounded")) or 0) ~= 0 then
				entry.id = id
				entry.hasVIN = tonumber(getElementData(vehicle, "show_vin")) == 1
				entry.plate = tonumber(getElementData(vehicle, "show_plate")) == 1 and getElementData(vehicle, "plate") or nil
				entry.name = exports.global:getVehicleName(vehicle)
				entry.release, entry.fine = lane.release_date, tonumber(lane.fine) or 0
			else -- it's not there anymore
				Mdc.query("UPDATE `leo_impound_lot` SET `veh` = 0, `release_date` = NULL, `fine` = 0 WHERE `veh` = ?", id)
			end
		end
		table.insert(lanes, entry)
	end
	table.sort(lanes, function(a, b) return a.lane < b.lane end)
	return lanes
end)

---- Accounts

local function getAccount(data, access)
	local rows = Mdc.query("SELECT u.*, c.`charactername` FROM `mdc_users` u LEFT JOIN `characters` c ON c.`id` = u.`charid` WHERE u.`id` = ? AND u.`organization` = ?", tonumber(data.id) or 0, access.faction)
	return rows and rows[1]
end

Mdc.on("accounts", "admin", function(_, _, access)
	local list = {}
	for _, row in ipairs(Mdc.query([[
		SELECT u.`id`, u.`charid`, u.`level`, c.`charactername` FROM `mdc_users` u LEFT JOIN `characters` c ON c.`id` = u.`charid`
		WHERE u.`organization` = ? ORDER BY u.`level` DESC, c.`charactername`
	]], access.faction) or {}) do
		table.insert(list, { id = row.id, character = row.charid, name = Mdc.getName(row.charactername) or "Unknown", level = tonumber(row.level) or 1 })
	end
	return list
end)

Mdc.on("addAccount", "admin", function(player, data, access)
	local name = Mdc.clean(data.name, 60)
	local rows = Mdc.query("SELECT `id` FROM `characters` WHERE `charactername` = ?", (name:gsub(" ", "_")))
	local character = rows and rows[1] and rows[1].id
	if not character then
		return nil, "There is no character with this name."
	end
	rows = Mdc.query("SELECT `id` FROM `mdc_users` WHERE `charid` = ? AND `organization` = ?", character, access.faction)
	if not rows or rows[1] then
		return nil, "This person already has an account."
	elseif not Mdc.query("INSERT INTO `mdc_users` (`charid`, `level`, `organization`) VALUES (?, ?, ?)", character, data.isAdmin and 2 or 1, access.faction) then
		return nil, "The database did not accept it."
	end
	Mdc.reloadAccounts(character)
	Mdc.log(player, "made an account for " .. name)
	return true
end)

Mdc.on("saveAccount", "admin", function(player, data, access)
	local account = getAccount(data, access)
	if not account then
		return nil, "This account is already gone."
	elseif tonumber(account.charid) == tonumber(getElementData(player, "dbid")) then
		return nil, "You can't change your own account."
	end
	Mdc.query("UPDATE `mdc_users` SET `level` = ? WHERE `id` = ?", data.isAdmin and 2 or 1, account.id)
	Mdc.reloadAccounts(account.charid)
	Mdc.log(player, "changed the account of " .. tostring(account.charactername) .. " to level " .. (data.isAdmin and 2 or 1))
	return true
end)

Mdc.on("removeAccount", "admin", function(player, data, access)
	local account = getAccount(data, access)
	if not account then
		return nil, "This account is already gone."
	elseif tonumber(account.charid) == tonumber(getElementData(player, "dbid")) then
		return nil, "You can't delete your own account."
	end
	Mdc.query("DELETE FROM `mdc_users` WHERE `id` = ?", account.id)
	Mdc.reloadAccounts(account.charid)
	Mdc.log(player, "deleted the account of " .. tostring(account.charactername))
	return true
end)

addCommandHandler("makemdcaccount", function(player, command, target, faction, level)
	if not exports.integration:isPlayerScripter(player) and not exports.integration:isPlayerLeadAdmin(player) then
		return
	end
	faction, level = tonumber(faction), tonumber(level)
	if not target or not faction or not level or level ~= 0 and level ~= 1 and level ~= 2 then
		return outputChatBox("SYNTAX: /" .. command .. " [Partial player name or ID] [faction ID] [level; 0=delete account, 1=normal, 2=admin]", player, 255, 194, 14)
	elseif not exports.factions:getFactionFromID(faction) then
		return outputChatBox("Faction ID " .. faction .. " not found. See /showfactions.", player, 255, 0, 0)
	end
	local targetPlayer, name = exports.global:findPlayerByPartialNick(player, target)
	if not targetPlayer then
		return
	end
	local character = tonumber(getElementData(targetPlayer, "dbid")) or 0
	Mdc.start(function()
		local function tell(text, isBad)
			if isElement(player) then
				outputChatBox(text, player, isBad and 255 or 0, isBad and 0 or 255, 0)
			end
		end
		local rows = Mdc.query("SELECT `id`, `level` FROM `mdc_users` WHERE `charid` = ? AND `organization` = ?", character, faction)
		local account = rows and rows[1]
		if not rows then
			return tell("The database has an error.", true)
		elseif level == 0 then
			if not account then
				return tell("MDC account for " .. name .. " was not found.", true)
			end
			Mdc.query("DELETE FROM `mdc_users` WHERE `id` = ?", account.id)
			tell("MDC account for " .. name .. " has been deleted.")
		elseif account then
			Mdc.query("UPDATE `mdc_users` SET `level` = ? WHERE `id` = ?", level, account.id)
			tell("The MDC account of " .. name .. " has level " .. level .. " now.")
		else
			Mdc.query("INSERT INTO `mdc_users` (`charid`, `level`, `organization`) VALUES (?, ?, ?)", character, level, faction)
			tell("MDC account for " .. name .. " has been created.")
		end
		Mdc.reloadAccounts(character)
	end)
end, false, false)
