-- The files of people: the search, everything that is known about somebody, crimes, warrants and pilot licenses.

local MAX_RESULTS = 30
local AUTOMATIC_OFFICER = 532 -- Sergeant Stone, who writes the tickets of the speedcams and of the prison
local PILOT_FACTION = 47 -- only sees aircraft
local TYPE_RATING = 7

local LICENSES = {
	{ "car_license", "Car" }, { "bike_license", "Motorbike" }, { "boat_license", "Boat" }, { "fish_license", "Fishing" },
	{ "gun_license", "Firearms, tier 1" }, { "gun2_license", "Firearms, tier 2" },
}

local pilotLicenses = {} -- all rows of the table mdc_faa_licenses
local pilotLicenseNames = { "ARC", "Airport Driving Permit", "ROT", "SER", "MER", "TER", "Typerating", "CFI", "CPL" }

---- Pilot licenses, which other resources need at once

local function loadPilotLicenses(onLoaded)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if rows then
			pilotLicenses = rows
		else
			outputDebugString("[MDC] Could not load the pilot licenses.", 1)
		end
		if onLoaded then
			onLoaded(rows and #rows)
		end
	end, exports.mysql:getConn("mta"), "SELECT * FROM `mdc_faa_licenses` ORDER BY `id`")
end

addEventHandler("onResourceStart", resourceRoot, function()
	loadPilotLicenses()
end)

local function getPilotLicenseName(license, value)
	if license == TYPE_RATING then
		local aircraft = tonumber(value) and getVehicleNameFromModel(tonumber(value))
		return aircraft and "Typerating: " .. aircraft or nil
	end
	return pilotLicenseNames[license]
end

-- A list of { number, value, name }
function getPlayerPilotLicenses(player)
	local licenses = {}
	local character = tonumber(getElementData(player, "dbid"))
	for _, row in ipairs(pilotLicenses) do
		local license = tonumber(row.license)
		if character and license and tonumber(row.character) == character then
			table.insert(licenses, { license, tonumber(row.value) or false, getPilotLicenseName(license, row.value) or false })
		end
	end
	return licenses
end

addCommandHandler("refreshpilotlicenses", function(player)
	local isLeader = exports.factions:isPlayerInFaction(player, PILOT_FACTION) and exports.factions:hasMemberPermissionTo(player, PILOT_FACTION, "add_member")
	if isLeader or exports.integration:isPlayerTrialAdmin(player) or exports.integration:isPlayerScripter(player) then
		loadPilotLicenses(function(count)
			if isElement(player) then
				outputChatBox(count and "Loaded " .. count .. " pilot licenses." or "The pilot licenses could not be loaded.", player, 255, 194, 14)
			end
		end)
	end
end, false, false)

---- Tools

-- For LIKE. A space is any letter, because names have a "_" in the database.
local function getPattern(text)
	return "%" .. text:gsub("[%%\\]", ""):gsub(" ", "_") .. "%"
end

local function getVehicleName(row)
	if row.vehbrand and row.vehmodel and row.vehyear then
		return row.vehyear .. " " .. row.vehbrand .. " " .. row.vehmodel
	end
	return tonumber(row.model) and getVehicleNameFromModel(tonumber(row.model)) or "Unknown vehicle"
end
Mdc.getVehicleName = getVehicleName

local function isVisibleVehicle(row, access)
	if access.faction ~= PILOT_FACTION then
		return true
	end
	local kind = tonumber(row.model) and getVehicleType(tonumber(row.model))
	return kind == "Plane" or kind == "Helicopter"
end
Mdc.isVisibleVehicle = isVisibleVehicle

-- The number of the picture: the skin that an officer chose, or the one of now, like on a driver's license
local function getSkin(photo, skin)
	photo = tonumber(photo)
	return photo and photo > 0 and photo or tonumber(skin) or 0
end

local function getPhoto(row)
	return getSkin(row.photo, row.skin), Mdc.hasPhoto(row.id)
end

---- Search

Mdc.on("search", nil, function(_, data, access)
	local text = Mdc.clean(data.text, 60)
	if utf8.len(text) < 2 then
		return nil, "Type at least 2 letters."
	end
	local number = tonumber(text) or -1
	local result = { people = {}, vehicles = {}, properties = {} }

	for _, row in ipairs(Mdc.query([[
		SELECT c.`id`, c.`charactername`, c.`age`, c.`gender`, c.`skin`, m.`photo`, m.`wanted`, m.`phone`
		FROM `characters` c LEFT JOIN `mdc_criminals` m ON m.`character` = c.`id`
		WHERE c.`charactername` LIKE ? OR m.`phone` = ?
		ORDER BY c.`charactername` LIMIT ?
	]], getPattern(text), text, MAX_RESULTS) or {}) do
		local skin, hasPhoto = getPhoto(row)
		table.insert(result.people, {
			id = row.id, name = Mdc.getName(row.charactername), age = row.age, isWoman = tonumber(row.gender) == 1,
			phone = row.phone, isWanted = tonumber(row.wanted) == 1, skin = skin, hasPhoto = hasPhoto,
		})
	end

	if access.group.canSeeVehicles then
		for _, row in ipairs(Mdc.query([[
			SELECT v.`id`, v.`model`, v.`plate`, v.`stolen`, s.`vehyear`, s.`vehbrand`, s.`vehmodel`, c.`charactername`
			FROM `vehicles` v LEFT JOIN `vehicles_shop` s ON s.`id` = v.`vehicle_shop_id` LEFT JOIN `characters` c ON c.`id` = v.`owner`
			WHERE v.`deleted` = 0 AND v.`registered` = 1 AND (v.`plate` LIKE ? OR v.`id` = ?) ORDER BY v.`plate` LIMIT ?
		]], getPattern(text), number, MAX_RESULTS) or {}) do
			if isVisibleVehicle(row, access) then
				table.insert(result.vehicles, {
					id = row.id, name = getVehicleName(row), plate = row.plate, isStolen = tonumber(row.stolen) == 1, owner = Mdc.getName(row.charactername),
				})
			end
		end
	end

	if access.group.canSeeProperties then
		for _, row in ipairs(Mdc.query([[
			SELECT i.`id`, i.`name`, c.`charactername`, f.`name` AS `faction_name`
			FROM `interiors` i LEFT JOIN `characters` c ON c.`id` = i.`owner` LEFT JOIN `factions` f ON f.`id` = i.`faction`
			WHERE i.`deleted` = 0 AND (i.`id` = ? OR i.`name` LIKE ?) ORDER BY i.`id` = ? DESC, i.`name` LIMIT ?
		]], number, getPattern(text), number, MAX_RESULTS) or {}) do
			table.insert(result.properties, { id = row.id, name = row.name, owner = Mdc.getName(row.charactername) or row.faction_name })
		end
	end
	return result
end)

---- The file of a person

local function getPersonRow(id)
	local rows = Mdc.query("SELECT * FROM `characters` WHERE `id` = ?", tonumber(id) or 0)
	return rows and rows[1]
end

-- What the police knows about somebody. It's made when somebody opens their file for the first time.
local function getRecord(id)
	local text = [[
		SELECT m.*, w.`charactername` AS `wanted_name` FROM `mdc_criminals` m LEFT JOIN `characters` w ON w.`id` = m.`wanted_by`
		WHERE m.`character` = ? LIMIT 1
	]]
	local rows = Mdc.query(text, id)
	if rows and not rows[1] then
		Mdc.query("INSERT INTO `mdc_criminals` (`character`) VALUES (?)", id)
		rows = Mdc.query(text, id)
	end
	return rows and rows[1]
end

local function getCrimes(player, id, access)
	local crimes = {}
	for _, row in ipairs(Mdc.query([[
		SELECT r.*, o.`charactername` AS `officer_name` FROM `mdc_crimes` r LEFT JOIN `characters` o ON o.`id` = r.`officer`
		WHERE r.`character` = ? ORDER BY r.`id` DESC LIMIT 200
	]], id) or {}) do
		table.insert(crimes, {
			id = row.id, crime = row.crime, punishment = row.punishment, time = row.timestamp, officer = Mdc.getOfficer(row.officer_name, access),
			canRemove = access.group.canSeeWarrants and (access.level > 1 or tonumber(row.officer) == tonumber(getElementData(player, "dbid"))),
		})
	end
	return crimes
end

local function getVehicles(id, access)
	local vehicles = {}
	for _, row in ipairs(Mdc.query([[
		SELECT v.`id`, v.`model`, v.`plate`, v.`stolen`, s.`vehyear`, s.`vehbrand`, s.`vehmodel`
		FROM `vehicles` v LEFT JOIN `vehicles_shop` s ON s.`id` = v.`vehicle_shop_id`
		WHERE v.`owner` = ? AND v.`deleted` = 0 AND v.`registered` = 1
	]], id) or {}) do
		if isVisibleVehicle(row, access) then
			table.insert(vehicles, { id = row.id, name = getVehicleName(row), plate = row.plate, isStolen = tonumber(row.stolen) == 1 })
		end
	end
	return vehicles
end

local function getPilotData(player, id, access)
	local data = { events = {}, licenses = {}, canEdit = access.level >= 2 }
	for _, row in ipairs(Mdc.query("SELECT * FROM `mdc_faa_events` WHERE `character` = ? ORDER BY `id` DESC LIMIT 200", id) or {}) do
		table.insert(data.events, {
			id = row.id, crime = row.crime, punishment = row.punishment, time = row.timestamp, officer = row.officer,
			canRemove = access.level > 1 or row.officer == Mdc.getName(getPlayerName(player)),
		})
	end
	for _, row in ipairs(pilotLicenses) do
		if tonumber(row.character) == tonumber(id) then
			table.insert(data.licenses, {
				id = row.id, name = getPilotLicenseName(tonumber(row.license), row.value) or "License " .. tostring(row.license), time = row.timestamp, officer = row.officer,
			})
		end
	end
	return data
end

Mdc.on("person", nil, function(player, data, access)
	local row = getPersonRow(data.id)
	local record = row and getRecord(row.id)
	if not record then
		return nil, "There is no file about this person."
	end
	local group = access.group
	local person = {
		id = row.id, name = Mdc.getName(row.charactername), age = row.age, isWoman = tonumber(row.gender) == 1, weight = row.weight, height = row.height,
		isInPrison = tonumber(row.pdjail) == 1,
		dob = record.dob, ethnicity = record.ethnicity, phone = record.phone, occupation = record.occupation, address = record.address,
		notes = record.details, isWanted = tonumber(record.wanted) == 1, wantedDetails = record.wanted_details,
		wantedBy = Mdc.getOfficer(record.wanted_name, access),
		skin = getSkin(record.photo, row.skin), hasPhoto = Mdc.hasPhoto(row.id),
		crimes = getCrimes(player, row.id, access),
	}
	if group.canSeeVehicles then
		person.vehicles = getVehicles(row.id, access)
		person.registrations = {}
		for _, entry in ipairs(Mdc.query("SELECT * FROM `mdc_dmv` WHERE `char` = ? ORDER BY `id` DESC LIMIT 200", row.id) or {}) do
			table.insert(person.registrations, { time = entry.date, vehicle = entry.vehicle, isRegistered = tonumber(entry.status) == 1 })
		end
	end
	if group.canSeeProperties then
		person.properties = Mdc.query("SELECT `id`, `name` FROM `interiors` WHERE `owner` = ? AND `deleted` = 0", row.id) or {}
	end
	if group.canSeeLicenses then
		person.licenses = {}
		for _, license in ipairs(LICENSES) do
			table.insert(person.licenses, { name = license[2], isValid = tonumber(row[license[1]]) == 1 })
		end
	end
	if group.canSeePilotStuff then
		person.pilot = getPilotData(player, row.id, access)
		person.pilot.notes = record.pilot_details
	end
	return person
end)

---- Changing the file

local function getTarget(data)
	local row = getPersonRow(data.id)
	if row and getRecord(row.id) then
		return row
	end
end

local function change(needs, name, run)
	Mdc.on(name, needs, function(player, data, access)
		local target = getTarget(data)
		if not target then
			return nil, "This person is unknown."
		end
		local result, problem = run(player, data, access, target)
		if result then
			Mdc.log(player, name .. " " .. Mdc.getName(target.charactername) .. " (" .. target.id .. ")" .. (type(result) == "string" and " " .. result or ""))
			return true
		end
		return nil, problem or "The database did not accept it."
	end)
end

change("canSeeWarrants", "savePerson", function(_, data, _, target)
	return Mdc.query("UPDATE `mdc_criminals` SET `dob` = ?, `ethnicity` = ?, `phone` = ?, `occupation` = ?, `address` = ? WHERE `character` = ?",
		Mdc.clean(data.dob, 30), Mdc.clean(data.ethnicity, 40), Mdc.clean(data.phone, 20), Mdc.clean(data.occupation, 60), Mdc.clean(data.address, 80), target.id)
end)

change("canSeeWarrants", "saveNotes", function(_, data, _, target)
	return Mdc.query("UPDATE `mdc_criminals` SET `details` = ? WHERE `character` = ?", Mdc.clean(data.notes, 4000), target.id)
end)

change("canSeePilotStuff", "savePilotNotes", function(_, data, _, target)
	return Mdc.query("UPDATE `mdc_criminals` SET `pilot_details` = ? WHERE `character` = ?", Mdc.clean(data.notes, 4000), target.id)
end)

change("canSeeWarrants", "saveWarrant", function(player, data, _, target)
	local details = Mdc.clean(data.details, 250)
	if data.isWanted and details == "" then
		return nil, "Write why this person is wanted."
	end
	local result = Mdc.query("UPDATE `mdc_criminals` SET `wanted` = ?, `wanted_by` = ?, `wanted_details` = ? WHERE `character` = ?",
		data.isWanted and 1 or 0, tonumber(getElementData(player, "dbid")) or 0, details, target.id)
	Mdc.changed("wanted")
	return result and (data.isWanted and "ON: " .. details or "OFF")
end)

-- Back to the picture of the skin that the person has now
change("canSeeWarrants", "useSkin", function(_, _, _, target)
	Mdc.removePhoto(target.id)
	return Mdc.query("UPDATE `mdc_criminals` SET `photo` = ? WHERE `character` = ?", tonumber(target.skin) or 0, target.id)
end)

local function insertCrime(character, crime, punishment, officer)
	return Mdc.query("INSERT INTO `mdc_crimes` (`crime`, `punishment`, `character`, `officer`, `timestamp`) VALUES (?, ?, ?, ?, ?)",
		crime, punishment, character, officer, Mdc.getTime())
end

change("canSeeWarrants", "addCrime", function(player, data, _, target)
	local crime, punishment = Mdc.clean(data.crime, 250), Mdc.clean(data.punishment, 250)
	if crime == "" then
		return nil, "Write what the person did."
	end
	return insertCrime(target.id, crime, punishment, tonumber(getElementData(player, "dbid")) or 0) and crime
end)

change("canSeeWarrants", "removeCrime", function(player, data, access, target)
	local rows = Mdc.query("SELECT `officer`, `crime` FROM `mdc_crimes` WHERE `id` = ? AND `character` = ?", tonumber(data.crime) or 0, target.id)
	if not rows or not rows[1] then
		return nil, "This entry is already gone."
	elseif access.level <= 1 and tonumber(rows[1].officer) ~= tonumber(getElementData(player, "dbid")) then
		return nil, "You can only remove your own entries."
	end
	return Mdc.query("DELETE FROM `mdc_crimes` WHERE `id` = ?", tonumber(data.crime)) and tostring(rows[1].crime)
end)

-- For the other resources, such as the prison. The source is the officer. Afterwards the officer sees the file.
addEvent("mdc-system:add_crime", false)
addEventHandler("mdc-system:add_crime", root, function(character, _, crime, punishment, officer)
	local player = source
	officer = tonumber(officer) or tonumber(getElementData(player, "dbid"))
	Mdc.start(function()
		if insertCrime(tonumber(character) or 0, tostring(crime), tostring(punishment), officer or 0) and officer ~= AUTOMATIC_OFFICER and isElement(player) then
			Mdc.open(player, tonumber(character))
		end
	end)
end)

---- Pilots

local function insertPilotEvent(player, character, crime, punishment)
	return Mdc.query("INSERT INTO `mdc_faa_events` (`crime`, `punishment`, `character`, `officer`, `timestamp`) VALUES (?, ?, ?, ?, ?)",
		crime, punishment, character, Mdc.getName(getPlayerName(player)), Mdc.getTime())
end

change("canSeePilotStuff", "addPilotEvent", function(player, data, _, target)
	local crime = Mdc.clean(data.crime, 250)
	if crime == "" then
		return nil, "Write what happened."
	end
	return insertPilotEvent(player, target.id, crime, Mdc.clean(data.punishment, 250)) and crime
end)

change("canSeePilotStuff", "removePilotEvent", function(player, data, access, target)
	local rows = Mdc.query("SELECT `officer`, `crime` FROM `mdc_faa_events` WHERE `id` = ? AND `character` = ?", tonumber(data.event) or 0, target.id)
	if not rows or not rows[1] then
		return nil, "This entry is already gone."
	elseif access.level <= 1 and rows[1].officer ~= Mdc.getName(getPlayerName(player)) then
		return nil, "You can only remove your own entries."
	end
	return Mdc.query("DELETE FROM `mdc_faa_events` WHERE `id` = ?", tonumber(data.event)) and tostring(rows[1].crime)
end)

change("canSeePilotStuff", "addPilotLicense", function(player, data, access, target)
	local license, aircraft = tonumber(data.license), tonumber(data.aircraft)
	if access.level < 2 then
		return nil, "Only administrators can do this."
	elseif not pilotLicenseNames[license] or not getPilotLicenseName(license, aircraft) then
		return nil, "Choose the license and the aircraft."
	end
	local officer, time = Mdc.getName(getPlayerName(player)), Mdc.getTime()
	local rows, id
	if license == TYPE_RATING then
		rows, id = Mdc.query("INSERT INTO `mdc_faa_licenses` (`license`, `value`, `character`, `officer`, `timestamp`) VALUES (?, ?, ?, ?, ?)", license, aircraft, target.id, officer, time)
	else
		rows, id = Mdc.query("INSERT INTO `mdc_faa_licenses` (`license`, `character`, `officer`, `timestamp`) VALUES (?, ?, ?, ?)", license, target.id, officer, time)
	end
	if rows then
		table.insert(pilotLicenses, { id = id, license = license, value = license == TYPE_RATING and aircraft or nil, character = target.id, officer = officer, timestamp = time })
		return getPilotLicenseName(license, aircraft)
	end
end)

change("canSeePilotStuff", "removePilotLicense", function(player, data, access, target)
	if access.level < 2 then
		return nil, "Only administrators can do this."
	end
	for index, row in ipairs(pilotLicenses) do
		if tonumber(row.id) == tonumber(data.license) and tonumber(row.character) == tonumber(target.id) then
			local name = getPilotLicenseName(tonumber(row.license), row.value) or tostring(row.license)
			table.remove(pilotLicenses, index)
			insertPilotEvent(player, target.id, "License Revoked (MDC)", name)
			return Mdc.query("DELETE FROM `mdc_faa_licenses` WHERE `id` = ?", row.id) and name
		end
	end
	return nil, "This license is already gone."
end)
