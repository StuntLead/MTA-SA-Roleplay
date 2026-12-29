--[[
	The sentences: who is in jail, for how long, in which cell, and what /arrest does with it.

	The time of a sentence runs on while the prisoner is offline, and twice as fast while they are online. It stops while
	they are on the run (s_escape.lua).
]]
mysql = exports.mysql

local JFOX_MDC = 532
local SAVE_INTERVAL = 5 -- minutes
local LOAD_TIME = 2000 -- how long a player is held after a teleport, until the place around them is there

-- By the ID of the character: { id, charid, name, time (when it ends), date, by, charges, cell, fine, left (seconds, only on the run) }
prisoners = {}

local saving = {} -- the characters whose sentence is being written to the database for the first time

function getTime()
	return getRealTime().timestamp
end

function execute(text, ...)
	return dbExec(exports.mysql:getConn("mta"), text, ...)
end

function getPrisoner(player)
	return prisoners[tonumber(getElementData(player, "dbid"))]
end

function getTimeLeft(prisoner)
	return prisoner.left or prisoner.time - getTime()
end

local function getCell(name)
	return cells[name] or cells[DEFAULT_CELL]
end

function getPrisonerPlayer(prisoner)
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 and tonumber(getElementData(player, "dbid")) == prisoner.charid then
			return player
		end
	end
end

local function getReadableName(name)
	return (name:gsub("_", " "))
end

-- RIGHTS

local function isOnDuty(player)
	return (tonumber(getElementData(player, "duty")) or 0) > 0
end

-- An officer who is working right now.
function isLawOnDuty(player)
	return isOnDuty(player) and (exports.factions:isInFactionType(player, 2) or exports.factions:isPlayerInFaction(player, 81)) and true or false
end

local function canUseArrest(player)
	return getElementData(player, "loggedin") == 1 and (exports.factions:isInFactionType(player, 2)
		or exports.factions:isPlayerInFaction(player, 81) and isOnDuty(player)
		or exports.integration:isPlayerTrialAdmin(player)) and true or false
end

-- THE PLAYER

function movePlayer(player, x, y, z, interior, dimension, rotation)
	if isPedInVehicle(player) then
		removePedFromVehicle(player)
	end
	if isPedDead(player) then
		spawnPlayer(player, x, y, z, rotation or 0, getElementModel(player), interior, dimension)
		setCameraTarget(player, player)
		fadeCamera(player, true)
	else
		setElementInterior(player, interior)
		setElementDimension(player, dimension)
		setElementPosition(player, x, y, z)
		setElementRotation(player, 0, 0, rotation or 0, "default", true)
	end
	setCameraInterior(player, interior)
	-- A moment later, because who has just come online is let go right after this.
	setTimer(function()
		if isElement(player) and not isElementFrozen(player) then
			setElementFrozen(player, true)
			setTimer(function()
				if isElement(player) then
					setElementFrozen(player, false)
				end
			end, LOAD_TIME, 1)
		end
	end, 50, 1)
end

local function moveToCell(player, prisoner)
	local cell = getCell(prisoner.cell)
	movePlayer(player, cell[1], cell[2], cell[3], cell[4], cell[5])
end

local function moveOutside(player, location)
	if not getElementData(player, "adminjailed") then
		local place = releaseLocations[location]
		movePlayer(player, place[1], place[2], place[3], place[4], place[5], place[6])
	end
end

function showSentence(player, prisoner)
	setElementData(player, "jailed", 1)
	setElementData(player, "jail_time", prisoner.time)
	setElementData(player, "jail:id", prisoner.id)
	setElementData(player, "jail:cell", prisoner.cell)
end

function hideSentence(player)
	for _, name in ipairs({ "jailed", "jail_time", "jail:id", "jail:cell" }) do
		removeElementData(player, name)
	end
end

-- The clothes of the prison, or the player's own ones.
local function changeClothes(player, isPrisoner)
	local skin, clothing
	if isPrisoner then
		local race = tonumber(getElementData(player, "race")) or 1
		local prefix = race == 0 and "b" or race == 1 and "w" or "a"
		local name = prefix .. (getElementData(player, "gender") == 1 and "Female" or "Male")
		skin, clothing = _G[name], _G[name .. "ID"]
	else
		for _, item in ipairs(exports["item-system"]:getItems(player)) do
			if item[1] == 16 then
				local parts = split(tostring(item[2]), ":")
				skin, clothing = tonumber(parts[1]), tonumber(parts[2])
			end
		end
	end
	if skin then
		setElementModel(player, skin)
		setElementData(player, "clothing:id", clothing)
		execute("UPDATE characters SET skin = ?, clothingid = ? WHERE id = ?", skin, clothing or 0, getElementData(player, "dbid"))
	end
end

local function removeRestraints(officer, player)
	local object = getElementData(player, "restrainedObj")
	if object then
		for _, control in ipairs({ "sprint", "jump", "accelerate", "brake_reverse" }) do
			toggleControl(player, control, true)
		end
		exports.anticheat:changeProtectedElementDataEx(player, "restrain", 0, true)
		exports.anticheat:changeProtectedElementDataEx(player, "restrainedBy", false, true)
		exports.anticheat:changeProtectedElementDataEx(player, "restrainedObj", false, true)
		if object == 45 then -- If handcuffs.. take the key
			exports["item-system"]:deleteAll(47, getElementData(player, "dbid"))
		end
		exports.global:giveItem(officer, object, 1)
		execute("UPDATE characters SET cuffed = 0, restrainedby = 0, restrainedobj = 0 WHERE id = ?", getElementData(player, "dbid"))
	end
	setPedWeaponSlot(player, 0)
end

local function lockUp(player, prisoner)
	showSentence(player, prisoner)
	moveToCell(player, prisoner)
	changeClothes(player, true)
end

-- THE LIST

function sendPrisonMsg(message)
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 and (exports.factions:isPlayerInFaction(player, LSPD_FACTION)
			or exports.factions:isPlayerInFaction(player, 54) or exports.factions:isPlayerInFaction(player, 81)) then
			outputChatBox(message, player, 255, 0, 0)
		end
	end
end

local function getList()
	local list = {}
	for _, prisoner in pairs(prisoners) do
		table.insert(list, {
			id = prisoner.id, charid = prisoner.charid, name = prisoner.name, left = getTimeLeft(prisoner), date = prisoner.date,
			by = prisoner.by, charges = prisoner.charges, cell = prisoner.cell, fine = prisoner.fine, isOnTheRun = prisoner.left ~= nil,
		})
	end
	table.sort(list, function(a, b)
		return a.id > b.id
	end)
	return list
end

local function sendList(officer)
	if isElement(officer) then
		triggerClientEvent(officer, "prison:list", resourceRoot, getList(), isAlarmOn(), canControlPrison(officer))
	end
end

local function openWindow(player)
	player = client or player
	if canUseArrest(player) then
		triggerClientEvent(player, "prison:open", resourceRoot, getList(), isAlarmOn(), canControlPrison(player))
	end
end
addCommandHandler("arrest", openWindow)
addEvent("startPrisonGUI", true)
addEventHandler("startPrisonGUI", root, openWindow)

local function refuse(officer, message)
	outputChatBox(message, officer, 255, 0, 0)
	return false
end

local function writeLog(officer, prisoner, text)
	exports.logs:dbLog(officer, 35, "ch" .. prisoner.charid, text .. " Character: " .. prisoner.name .. ", cell: " .. prisoner.cell
		.. ", time: " .. formatTime(getTimeLeft(prisoner)) .. ", charges: " .. prisoner.charges .. ", fine: " .. prisoner.fine)
end

local function save(prisoner)
	execute("UPDATE jailed SET jail_time = ?, jail_time_online = 0 WHERE charid = ?", prisoner.time, prisoner.charid)
end

-- Ends a sentence. Without an officer, because the time is over.
local function release(prisoner, officer)
	local player = getPrisonerPlayer(prisoner)
	local wasOnTheRun = prisoner.left ~= nil
	prisoners[prisoner.charid] = nil
	execute("DELETE FROM jailed WHERE charid = ?", prisoner.charid)
	execute("DELETE FROM prison_escapes WHERE charid = ?", prisoner.charid)
	if officer then
		sendPrisonMsg(getReadableName(getPlayerName(officer)) .. " removed " .. getReadableName(prisoner.name) .. " from jail.")
		writeLog(officer, prisoner, "Removed from jail.")
	end

	-- Somebody who is offline is let out when they come back (checkForRelease), because they are still marked as jailed.
	if player then
		execute("UPDATE characters SET pdjail = 0 WHERE id = ?", prisoner.charid)
		hideSentence(player)
		if not wasOnTheRun then
			moveOutside(player, getCell(prisoner.cell).location)
		end
		changeClothes(player, false)
		outputChatBox(officer and "You were removed from jail by " .. getReadableName(getPlayerName(officer)) .. "." or "Your time has been served!", player, 0, 255, 0)
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	execute("CREATE TABLE IF NOT EXISTS `prison_escapes` (`charid` INT NOT NULL PRIMARY KEY, `remaining` INT NOT NULL, `escaped` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)")
	local query = dbQuery(exports.mysql:getConn("mta"), "SELECT j.*, e.remaining FROM jailed j LEFT JOIN prison_escapes e ON e.charid = j.charid ORDER BY j.id ASC")
	local rows = query and dbPoll(query, 10000)
	if not rows then
		outputDebugString("[PRISON] The sentences couldn't be loaded from the database.", 1)
		return
	end
	for _, row in ipairs(rows) do
		local charid = tonumber(row.charid)
		if charid then
			prisoners[charid] = {
				id = tonumber(row.id), charid = charid, name = tostring(row.charactername),
				-- Part of the time could only be served online before.
				time = (tonumber(row.jail_time) or 0) + (tonumber(row.jail_time_online) or 0) * 60,
				date = tostring(row.convictionDate or "-"), by = tostring(row.updatedBy or "-"), charges = tostring(row.charges or ""),
				cell = tostring(row.cell), fine = tonumber(row.fine) or 0, left = tonumber(row.remaining),
			}
		end
	end
	for _, player in ipairs(getElementsByType("player")) do
		local prisoner = getElementData(player, "loggedin") == 1 and getPrisoner(player)
		if prisoner and not prisoner.left then
			showSentence(player, prisoner)
		end
	end
end)

-- ARREST

-- The checks that every change in /arrest has in common. Returns the officer, and where they are if they have to be at the cells.
local function getOfficer(needsArea)
	local officer = client
	if not officer or not canUseArrest(officer) then
		return false
	end
	local area = isInArrestArea(officer)
	if needsArea and not area then
		return refuse(officer, "You must be at the cells of the LSPD or in the intake of the prison.")
	end
	return officer, area
end

local function isValidTime(officer, minutes)
	if type(minutes) ~= "number" or minutes ~= minutes or minutes % 1 ~= 0 or minutes < 1 then
		return refuse(officer, "Please enter a time of at least 1 minute.")
	elseif minutes > MAX_DAYS * 1440 then
		return refuse(officer, "The longest sentence is " .. MAX_DAYS .. " days.")
	elseif hourLimit > 0 and minutes > hourLimit * 60 then
		return refuse(officer, "You are attempting to jail someone over the " .. hourLimit .. " hour limit.")
	end
	return true
end

local function isValidCell(officer, name, area)
	if not cells[name] or cells[name].location ~= area then
		return refuse(officer, "That cell isn't here. Pick a cell of the place where you are.")
	end
	return true
end

local function isValidText(officer, charges)
	if type(charges) ~= "string" or #charges > MAX_CHARGES_LENGTH then
		return refuse(officer, "The charges can have at most " .. MAX_CHARGES_LENGTH .. " characters.")
	end
	return true
end

local function isWithinLaw(officer, numbers, minutes, fine)
	local problem = getSentenceProblem(numbers, minutes, fine)
	return not problem or refuse(officer, problem)
end

local function takeFine(officer, player, prisoner, amount)
	if amount <= 0 then
		return
	end
	exports.anticheat:changeProtectedElementDataEx(player, "bankmoney", (tonumber(getElementData(player, "bankmoney")) or 0) - amount)
	execute("UPDATE characters SET bankmoney = bankmoney - ? WHERE id = ?", amount, prisoner.charid)

	local tax = exports.global:getTaxAmount() -- Split between gov and PD
	local rest = math.ceil((1 - tax) * amount)
	exports.global:giveMoney(exports.factions:getFactionFromID(3), math.floor(amount * tax))
	local team = exports.factions:getFactionFromID(exports.factions:getCurrentFactionDuty(officer))
	if team then
		exports.global:giveMoney(team, math.ceil((1 - tax) * amount * 0.85))
		execute("INSERT INTO wiretransfers (`from`, `to`, `amount`, `reason`, `type`) VALUES (?, ?, ?, ?, 5)",
			prisoner.charid, -getElementData(team, "id"), rest, "#" .. prisoner.id .. " JAIL FINE")
	end
	outputChatBox("Fine of $" .. exports.global:formatMoney(amount) .. " issued.", player, 0, 255, 0)
end

local function addToMDC(officer, prisoner, sentence)
	-- attempt to find mdc account, otherwise use John Fox
	local account = JFOX_MDC
	local charid = tonumber(getElementData(officer, "dbid")) or 0
	if (getElementData(officer, "mdc_account") or exports.mdc:login(charid, true)) and exports.mdc:canAccess(officer, "canSeeWarrants") then
		account = charid
	end
	triggerClientEvent(officer, "prison:close", resourceRoot) -- the MDC opens its own window
	triggerEvent("mdc-system:add_crime", officer, prisoner.charid, prisoner.name, prisoner.charges,
		"Fine: $" .. prisoner.fine .. " & Prison: " .. sentence, account)
end

-- Writes a new sentence to the database, and calls back once it's there.
local function addSentence(officer, prisoner, callback)
	saving[prisoner.charid] = true
	local function finish(id)
		saving[prisoner.charid] = nil
		if not id then
			if isElement(officer) then
				refuse(officer, "The sentence couldn't be saved. Try it again.")
			end
			return
		end
		prisoner.id = id
		prisoners[prisoner.charid] = prisoner
		execute("UPDATE characters SET pdjail = 1 WHERE id = ?", prisoner.charid)
		if isElement(officer) then
			writeLog(officer, prisoner, "Added to jail.")
			sendPrisonMsg(getReadableName(getPlayerName(officer)) .. " added " .. getReadableName(prisoner.name) .. " to jail cell " .. prisoner.cell
				.. " for " .. formatTime(getTimeLeft(prisoner)) .. ".")
		end
		callback()
	end
	local query = dbQuery(function(query)
		local result, _, id = dbPoll(query, 0)
		finish(result and tonumber(id))
	end, exports.mysql:getConn("mta"), "INSERT INTO jailed SET charid = ?, charactername = ?, jail_time = ?, jail_time_online = 0, updatedBy = ?, charges = ?, cell = ?, fine = ?",
		prisoner.charid, prisoner.name, prisoner.time, prisoner.by, prisoner.charges, prisoner.cell, prisoner.fine)
	if not query then
		finish(false)
	end
end

local function newPrisoner(officer, charid, name, cell, minutes, charges, fine)
	local now = getRealTime()
	return {
		charid = charid, name = name, time = now.timestamp + minutes * 60,
		date = ("%04d-%02d-%02d %02d:%02d:%02d"):format(now.year + 1900, now.month + 1, now.monthday, now.hour, now.minute, now.second),
		by = tostring(getElementData(officer, "account:username")), charges = charges, cell = cell, fine = fine,
	}
end

-- Whether this officer can lock up this player right now.
local function canLockUp(officer, player, area)
	if not isLawOnDuty(officer) then
		return refuse(officer, "To jail an online player you must be in law faction and on duty.")
	elseif isInArrestArea(player) ~= area then
		return refuse(officer, "The target player must be within the processing area.")
	elseif getElementData(player, "adminjailed") then
		return refuse(officer, "This player is in the admin jail.")
	end
	return true
end

-- Puts somebody who was on the run back into a cell. The rest of their time goes on, with something on top for the new articles.
local function bringBack(officer, player, prisoner, cell, extraMinutes, numbers, note, fine)
	prisoner.time = getTime() + prisoner.left + extraMinutes * 60
	prisoner.left = nil
	prisoner.cell = cell
	prisoner.by = tostring(getElementData(officer, "account:username"))
	prisoner.fine = prisoner.fine + fine
	if #numbers > 0 or note ~= "" then
		local allNumbers, oldNote = exports["item-system"]:readCharges(prisoner.charges)
		for _, number in ipairs(numbers) do
			table.insert(allNumbers, number)
		end
		local allNotes = oldNote .. (oldNote ~= "" and note ~= "" and "; " or "") .. note
		prisoner.charges = exports["item-system"]:getCharges(allNumbers, allNotes):sub(1, MAX_CHARGES_LENGTH)
	end
	execute("DELETE FROM prison_escapes WHERE charid = ?", prisoner.charid)
	execute("UPDATE jailed SET jail_time = ?, updatedBy = ?, charges = ?, cell = ?, fine = ? WHERE charid = ?",
		prisoner.time, prisoner.by, prisoner.charges, prisoner.cell, prisoner.fine, prisoner.charid)
	takeFine(officer, player, prisoner, fine)
	removeRestraints(officer, player)
	lockUp(player, prisoner)
	outputChatBox("You were caught. You still have " .. formatTime(getTimeLeft(prisoner)) .. " to serve.", player, 255, 194, 14)
	sendPrisonMsg(getReadableName(getPlayerName(officer)) .. " put " .. getReadableName(prisoner.name) .. " back in jail cell " .. cell .. ".")
	writeLog(officer, prisoner, "Back in jail after an escape.")
end

-- The target is a player, or the name of a character who is offline. The numbers are articles of the law book.
addEvent("prison:add", true)
addEventHandler("prison:add", resourceRoot, function(target, cell, minutes, numbers, note, fine)
	local officer, area = getOfficer(true)
	if not officer or type(numbers) ~= "table" or type(note) ~= "string" or not isValidCell(officer, cell, area) then
		return
	end
	local charges = exports["item-system"]:getCharges(numbers, note)
	if not isValidText(officer, charges) then
		return
	end
	if type(fine) ~= "number" or fine % 1 ~= 0 or fine < 0 or fine > MAX_FINE then
		return refuse(officer, "The fine has to be from $0 to $" .. exports.global:formatMoney(MAX_FINE) .. ".")
	end

	if isElement(target) and getElementType(target) == "player" then
		local charid = tonumber(getElementData(target, "dbid"))
		if getElementData(target, "loggedin") ~= 1 or not charid or not canLockUp(officer, target, area) then
			return
		end
		local prisoner = prisoners[charid]
		if prisoner and prisoner.left then
			-- Without new articles only the rest of the old time goes on.
			local hasNothingNew = minutes == 0 and fine == 0 and #numbers == 0
			if not hasNothingNew and not (isValidTime(officer, minutes) and isWithinLaw(officer, numbers, minutes, fine)) then
				return
			end
			bringBack(officer, target, prisoner, cell, minutes, numbers, note, fine)
			sendList(officer)
			return
		end
		if not isValidTime(officer, minutes) or not isWithinLaw(officer, numbers, minutes, fine) then
			return
		elseif prisoner or saving[charid] then
			return refuse(officer, "This player is already serving a sentence, use update prisoner instead.")
		end

		prisoner = newPrisoner(officer, charid, getPlayerName(target), cell, minutes, charges, fine)
		addSentence(officer, prisoner, function()
			if not isElement(target) or tonumber(getElementData(target, "dbid")) ~= charid then
				return -- they left in the meantime, and are in the cell when they come back
			end
			if isElement(officer) then
				outputChatBox("You have been placed in jail by " .. getReadableName(getPlayerName(officer)) .. " for " .. formatTime(minutes * 60) .. ". /jailtime shows the rest of it.", target, 0, 255, 0)
				takeFine(officer, target, prisoner, fine)
				removeRestraints(officer, target)
				addToMDC(officer, prisoner, formatTime(minutes * 60))
			end
			lockUp(target, prisoner)
		end)
	elseif type(target) == "string" then
		if not pd_offline_jail and not exports.integration:isPlayerTrialAdmin(officer) then
			return refuse(officer, "Only an admin can jail somebody who is offline.")
		elseif not isValidTime(officer, minutes) or not isWithinLaw(officer, numbers, minutes, fine) then
			return
		end
		local name = target:gsub("^%s+", ""):gsub("%s+$", ""):gsub(" ", "_")
		if getPlayerFromName(name) then
			return refuse(officer, "This player is online. Use add prisoner instead.")
		end
		dbQuery(function(query)
			local rows = dbPoll(query, 0)
			if not isElement(officer) then
				return
			end
			local charid = rows and rows[1] and tonumber(rows[1].id)
			if not charid then
				refuse(officer, "No character found with that name.")
			elseif prisoners[charid] or saving[charid] then
				refuse(officer, "This player is already serving a sentence, use update prisoner instead.")
			else
				addSentence(officer, newPrisoner(officer, charid, rows[1].charactername, cell, minutes, charges, fine), function()
					sendList(officer)
				end)
			end
		end, exports.mysql:getConn("mta"), "SELECT id, charactername FROM characters WHERE charactername = ? LIMIT 1", name)
	end
end)

-- The checks that a change to somebody who is already in the list has in common.
local function getListed(needsArea, charid)
	local officer, area = getOfficer(needsArea)
	if not officer then
		return false
	end
	local prisoner = prisoners[tonumber(charid)]
	if not prisoner then
		sendList(officer)
		return refuse(officer, "This prisoner has been released already.")
	end
	return officer, prisoner, getPrisonerPlayer(prisoner), area
end

-- Without minutes the time stays as it is.
addEvent("prison:change", true)
addEventHandler("prison:change", resourceRoot, function(charid, cell, minutes, numbers, note)
	local officer, prisoner, player, area = getListed(true, charid)
	if not officer or type(numbers) ~= "table" or type(note) ~= "string" then
		return
	end
	local charges = exports["item-system"]:getCharges(numbers, note)
	local oldNumbers = exports["item-system"]:readCharges(prisoner.charges)
	-- Sentences from before the law book have no articles, and nothing to compare the time with.
	local needsLaw = (minutes or charges ~= prisoner.charges) and (#numbers > 0 or #oldNumbers > 0)
	if prisoner.left then
		return refuse(officer, "This prisoner is on the run. Catch them first.")
	elseif not isCloseTo(officer, player) then
		return refuse(officer, "You must be near this prisoner to update them.")
	elseif cell ~= prisoner.cell and not isValidCell(officer, cell, area) then
		return
	elseif charges ~= prisoner.charges and not isValidText(officer, charges) then
		return
	elseif minutes and not isValidTime(officer, minutes) then
		return
	elseif needsLaw and not isWithinLaw(officer, numbers, minutes or math.floor(getTimeLeft(prisoner) / 60)) then
		return
	end

	local isMoved = cell ~= prisoner.cell
	prisoner.cell, prisoner.charges = cell, charges
	prisoner.time = minutes and getTime() + minutes * 60 or prisoner.time
	prisoner.by = tostring(getElementData(officer, "account:username"))
	execute("UPDATE jailed SET jail_time = ?, jail_time_online = 0, updatedBy = ?, charges = ?, cell = ? WHERE charid = ?",
		prisoner.time, prisoner.by, prisoner.charges, prisoner.cell, prisoner.charid)
	writeLog(officer, prisoner, "Updated prisoner data.")
	if player then
		showSentence(player, prisoner)
		if isMoved and not getElementData(player, "adminjailed") then
			moveToCell(player, prisoner)
		end
		outputChatBox("Your prisoner details have been updated. You're in cell " .. cell .. " for " .. formatTime(getTimeLeft(prisoner)) .. ".", player, 0, 255, 0)
	end
	sendList(officer)
end)

addEvent("prison:return", true)
addEventHandler("prison:return", resourceRoot, function(charid, cell)
	local officer, prisoner, player, area = getListed(true, charid)
	if not officer then
		return
	elseif not prisoner.left then
		return refuse(officer, "This prisoner isn't on the run.")
	elseif not player then
		return refuse(officer, "This prisoner isn't here.")
	elseif isValidCell(officer, cell, area) and canLockUp(officer, player, area) then
		bringBack(officer, player, prisoner, cell, 0, {}, "", 0)
		sendList(officer)
	end
end)

addEvent("prison:release", true)
addEventHandler("prison:release", resourceRoot, function(charid)
	local officer, prisoner, player = getListed(false, charid)
	if not officer then
		return
	elseif not isCloseTo(officer, player) then
		return refuse(officer, "You must be near this prisoner to remove them.")
	end
	release(prisoner, officer)
	sendList(officer)
end)

-- TIME

--Exported
-- For who is marked as jailed and comes online, dies, or leaves the admin jail: puts them in their cell, or lets them out.
function checkForRelease(player, isLogin)
	local prisoner = getPrisoner(player)
	if not prisoner then -- released while they were offline
		execute("UPDATE characters SET pdjail = 0 WHERE id = ?", getElementData(player, "dbid"))
		hideSentence(player)
		moveOutside(player, getElementInterior(player) == LSPD.interior and getElementDimension(player) == LSPD.dimension and "LSPD" or "Prison")
		changeClothes(player, false)
		outputChatBox("You have been released from jail.", player, 0, 255, 0)
	elseif prisoner.left then
		hideSentence(player)
		outputChatBox("You're still on the run from prison. When the LSPD catches you, you have " .. formatTime(prisoner.left) .. " left to serve.", player, 255, 194, 14)
	elseif getTimeLeft(prisoner) <= 0 then
		release(prisoner)
	else
		showSentence(player, prisoner)
		moveToCell(player, prisoner)
		if isLogin then
			changeClothes(player, true)
			outputChatBox("You are currently in jail. /jailtime to review your sentence.", player, 255, 0, 0)
		end
	end
end

local minutesSinceSave = 0
setTimer(function()
	minutesSinceSave = (minutesSinceSave + 1) % SAVE_INTERVAL
	for _, player in ipairs(getElementsByType("player")) do
		local prisoner = getElementData(player, "loggedin") == 1 and getPrisoner(player)
		if prisoner and not prisoner.left then
			local left = getTimeLeft(prisoner)
			if left > 0 and not isLife(left) then -- one minute has gone by, and this is the second one
				prisoner.time = prisoner.time - 60
				setElementData(player, "jail_time", prisoner.time)
				if minutesSinceSave == 0 then
					save(prisoner)
				end
			end
			if left <= 60 then
				release(prisoner)
			end
		end
	end
end, 60000, 0)

local function leave()
	local prisoner = getPrisoner(source)
	if prisoner and not prisoner.left then
		save(prisoner)
	end
	hideSentence(source)
end
addEventHandler("onPlayerQuit", root, leave, true, "high")
addEventHandler("accounts:characters:change", root, leave, true, "high")

addEventHandler("onResourceStop", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		local prisoner = getElementData(player, "loggedin") == 1 and getPrisoner(player)
		if prisoner and not prisoner.left then
			save(prisoner)
		end
	end
end)

addCommandHandler("jailtime", function(player)
	local prisoner = getElementData(player, "loggedin") == 1 and getPrisoner(player)
	if not prisoner then
		outputChatBox("You are not serving a jail sentence.", player, 255, 0, 0)
	elseif prisoner.left then
		outputChatBox("You're on the run. When the LSPD catches you, you have " .. formatTime(prisoner.left) .. " left to serve.", player, 255, 255, 0)
	elseif getTimeLeft(prisoner) <= 0 then
		release(prisoner)
	else
		local isForLife = isLife(getTimeLeft(prisoner))
		outputChatBox((isForLife and "You are currently serving a life sentence." or "You currently have " .. formatTime(getTimeLeft(prisoner)) .. " remaining in your sentence.")
			.. " You are prisoner ID " .. prisoner.id .. ", in cell " .. prisoner.cell .. ".", player, 255, 255, 0)
		if not isForLife then
			outputChatBox("While you're online, the time runs twice as fast.", player, 255, 255, 0)
		end
	end
end)

-- Speaker through all interiors/dimensions of the prison.
addCommandHandler("intercom", function(player, commandName, ...)
	if getElementData(player, "loggedin") ~= 1 or not exports.factions:isPlayerInFaction(player, LSPD_FACTION) then
		return
	elseif not ... then
		outputChatBox("SYNTAX: /" .. commandName .. " [message] - Sends a speaker-like message through the prison.", player, 255, 194, 14)
	elseif not isAtPrison(player) then
		outputChatBox("You must be in the prison or in front of it.", player, 255, 0, 0)
	else
		local message = table.concat({ ... }, " ")
		for _, listener in ipairs(getElementsByType("player")) do
			if getElementData(listener, "loggedin") == 1 and isAtPrison(listener) then
				local name = exports.factions:isPlayerInFaction(listener, LSPD_FACTION) and " (" .. getReadableName(getPlayerName(player)) .. ")" or ""
				outputChatBox("PRISON INTERCOM" .. name .. " o< " .. message, listener, 218, 165, 32)
			end
		end
	end
end)
