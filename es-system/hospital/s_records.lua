--[[
	The files of the patients: injuries, treatments, prescriptions, bills and notes of every character. Medics read them
	at the computers of the hospital. The first medic who opens a file also sees what others wrote in it.
]]

local MAX_RECORDS = 60
local MAX_RESULTS = 25
local MAX_NOTE_LENGTH = 200
local COMPUTER_DISTANCE = 4

local connection = exports.mysql:getConn("mta")

dbExec(connection, [[CREATE TABLE IF NOT EXISTS `lses_records` (
	`id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
	`character_id` INT NOT NULL,
	`kind` VARCHAR(20) NOT NULL,
	`text` VARCHAR(255) NOT NULL,
	`author` VARCHAR(60) NOT NULL DEFAULT '',
	`used` TINYINT NOT NULL DEFAULT 0,
	`created` DATETIME NOT NULL,
	KEY `character_id` (`character_id`)
)]])

local function getAuthor(author)
	if isElement(author) then
		return (getPlayerName(author):gsub("_", " "))
	end
	return tostring(author or "")
end

-- author is a player, or a name.
function addRecord(patient, kind, text, author)
	local character = isElement(patient) and tonumber(getElementData(patient, "dbid")) or tonumber(patient)
	if character then
		dbExec(connection, "INSERT INTO `lses_records` (`character_id`, `kind`, `text`, `author`, `created`) VALUES (?, ?, ?, ?, NOW())",
			character, kind, utf8.sub(text, 1, 255), getAuthor(author):sub(1, 60))
	end
end

-- PRESCRIPTIONS: records that can be used once at the pharmacy

function addPrescription(patient, medicine, medic)
	addRecord(patient, "prescription", medicine, medic)
end

-- Calls back with { [medicine] = the number of its oldest unused prescription }, or nothing when the database is down.
function getPrescriptions(player, callback)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not isElement(player) then
			return
		end
		local open = rows and {}
		for _, row in ipairs(rows or {}) do
			open[row.text] = open[row.text] or tonumber(row.id)
		end
		callback(open)
	end, connection, "SELECT `id`, `text` FROM `lses_records` WHERE `character_id` = ? AND `kind` = 'prescription' AND `used` = 0 ORDER BY `id`",
		tonumber(getElementData(player, "dbid")) or 0)
end

-- Calls back with true only once for each prescription.
function usePrescription(id, callback)
	dbQuery(function(query)
		local _, changed = dbPoll(query, 0)
		callback(changed == 1)
	end, connection, "UPDATE `lses_records` SET `used` = 1 WHERE `id` = ? AND `used` = 0", id)
end

function giveBackPrescription(id)
	dbExec(connection, "UPDATE `lses_records` SET `used` = 0 WHERE `id` = ?", id)
end

-- READING THEM

local function isAtComputer(player)
	for _, computer in ipairs(Hospital.COMPUTERS) do
		if LSES.isWithin(player, computer[1], computer[2], computer[3], COMPUTER_DISTANCE, Hospital.INTERIOR, Hospital.DIMENSION) then
			return true
		end
	end
	return false
end

local mayRead = {} -- [medic] = the character whose file was opened beside the patient

local function canRead(medic, character)
	return getElementData(medic, "loggedin") == 1 and LSES.isMedic(medic) and (isAtComputer(medic) or mayRead[medic] == character)
end

addEventHandler("onPlayerQuit", root, function()
	mayRead[source] = nil
end)

local function readFile(medic, character)
	dbQuery(function(query)
		local people = dbPoll(query, 0)
		local person = people and people[1]
		if not isElement(medic) or not person then
			return
		end
		dbQuery(function(second)
			local records = dbPoll(second, 0)
			if isElement(medic) and records then
				triggerClientEvent(medic, "hospital:file", resourceRoot, {
					id = character,
					name = person.charactername:gsub("_", " "),
					age = tonumber(person.age) or 0,
					height = tonumber(person.height) or 0,
					weight = tonumber(person.weight) or 0,
					deaths = tonumber(person.deaths) or 0,
				}, records)
			end
		end, connection, "SELECT `kind`, `text`, `author`, `used`, DATE_FORMAT(`created`, '%Y-%m-%d %H:%i') AS `date` FROM `lses_records` WHERE `character_id` = ? ORDER BY `id` DESC LIMIT " .. MAX_RECORDS, character)
	end, connection, "SELECT `charactername`, TIMESTAMPDIFF(YEAR, `date_of_birth`, CURDATE()) AS `age`, `height`, `weight`, `deaths` FROM `characters` WHERE `id` = ?", character)
end

-- Beside the patient, from the window with the treatments.
function sendPatientFile(medic, character)
	character = tonumber(character)
	if character then
		mayRead[medic] = character
		readFile(medic, character)
	end
end

addEvent("hospital:file:open", true)
addEventHandler("hospital:file:open", resourceRoot, function(character)
	character = tonumber(character)
	if character and canRead(client, character) then
		readFile(client, character)
	end
end)

addEvent("hospital:file:search", true)
addEventHandler("hospital:file:search", resourceRoot, function(name)
	if type(name) ~= "string" or getElementData(client, "loggedin") ~= 1 or not LSES.isMedic(client) or not isAtComputer(client) then
		return
	end
	local medic = client
	name = name:sub(1, 40):gsub("[%%_\\]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	local function answer(query)
		local rows = dbPoll(query, 0)
		if isElement(medic) then
			for _, row in ipairs(rows or {}) do
				row.name = row.charactername:gsub("_", " ")
				row.charactername = nil
			end
			triggerClientEvent(medic, "hospital:file:results", resourceRoot, rows or {}, name)
		end
	end
	if name == "" then -- who was treated last
		dbQuery(answer, connection, "SELECT c.`id`, c.`charactername`, DATE_FORMAT(MAX(r.`created`), '%Y-%m-%d') AS `date` FROM `lses_records` r "
			.. "JOIN `characters` c ON c.`id` = r.`character_id` GROUP BY c.`id`, c.`charactername` ORDER BY MAX(r.`id`) DESC LIMIT " .. MAX_RESULTS)
	else
		dbQuery(answer, connection, "SELECT `id`, `charactername`, '' AS `date` FROM `characters` WHERE REPLACE(`charactername`, '_', ' ') LIKE ? ORDER BY `charactername` LIMIT " .. MAX_RESULTS,
			"%" .. name .. "%")
	end
end)

addEvent("hospital:file:note", true)
addEventHandler("hospital:file:note", resourceRoot, function(character, text)
	character = tonumber(character)
	if not character or type(text) ~= "string" or not canRead(client, character) then
		return
	end
	text = text:gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if text ~= "" and utf8.len(text) then
		addRecord(character, "note", utf8.sub(text, 1, MAX_NOTE_LENGTH), client)
		readFile(client, character)
	end
end)
