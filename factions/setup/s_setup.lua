--[[
	Sets up a whole faction at once: ranks, allowed duty items, duty packages, duty locations, and which rank gets which
	packages. What a faction gets is in its own file, see s_lspd.lua.

	What the faction already has:
	- the ranks are replaced, every member gets the new rank that fits best,
	- duty packages, locations and allowed items stay. Only those with the same name are replaced.
	The first time, everything is saved in a file. `undo` puts it back.
	`duty` renews only the duty packages. Ranks, members and duty locations stay as they are.
]]

FactionSetup = {}

local ARMOR = 100
local LAW = 2 -- the type of a faction

local function answer(player, isDone, message)
	if isElement(player) then
		outputChatBox(message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
	end
end

local function poll(sql, ...)
	local query = dbQuery(exports.mysql:getConn("mta"), sql, ...)
	local rows = query and dbPoll(query, 10000)
	if query and not rows then
		dbFree(query)
	end
	return rows or nil
end

local function byID(rows)
	local list = {}
	for _, row in ipairs(rows) do
		list[row.id] = row
	end
	return list
end

local function findByName(rows, name)
	for _, row in ipairs(rows) do
		if tostring(row.name):lower() == name:lower() then
			return row
		end
	end
	return nil
end

-- READING

local function readRanks(factionID)
	local list, isInList = {}, {}
	local function add(ids)
		for _, id in ipairs(ids) do
			local rank = FactionRanks[id]
			if rank and not isInList[id] then
				isInList[id] = true
				local permissions = rank.permissions
				table.insert(list, {
					id = id,
					name = rank.name,
					permissions = type(permissions) ~= "boolean" and permissions and tostring(permissions) or "",
					isDefault = tonumber(rank.isDefault) == 1,
					isLeader = tonumber(rank.isLeader) == 1,
					wage = tonumber(rank.wage) or 0,
					packages = table.concat(RankDuties.get(id), ","),
				})
			end
		end
	end
	add(getFactionRanks(factionID, true)) -- the highest rank is the first one
	add(getFactionRanks(factionID))
	return list
end

-- Everything as simple lists, so it can be saved in a file.
local function readState(factionID)
	local rows = poll("SELECT m.`character_id`, m.`faction_rank`, m.`faction_perks`, c.`charactername` FROM `characters_faction` m "
		.. "LEFT JOIN `characters` c ON c.`id` = m.`character_id` WHERE m.`faction_id` = ?", factionID)
	if not rows then
		return nil
	end
	local state = { ranks = readRanks(factionID), packages = {}, locations = {}, allowed = {}, members = {} }
	for _, row in ipairs(rows) do
		table.insert(state.members, {
			id = tonumber(row.character_id),
			name = row.charactername and tostring(row.charactername):gsub("_", " ") or "?",
			rank = tonumber(row.faction_rank),
			perks = type(row.faction_perks) == "string" and row.faction_perks or toJSON({}),
		})
	end
	for id, package in pairs(custom[factionID] or {}) do
		table.insert(state.packages, { id = id, name = package[2], skins = toJSON(package[3] or {}), locations = toJSON(package[4] or {}), items = toJSON(package[5] or {}) })
	end
	for id, place in pairs(locations[factionID] or {}) do
		table.insert(state.locations, {
			id = id, name = place[2], x = place[3], y = place[4], z = place[5], radius = place[6],
			dimension = place[7], interior = place[8], vehicleid = place[9], model = place[10],
		})
	end
	for _, item in ipairs(dutyAllow[factionID] and dutyAllow[factionID][3] or {}) do
		table.insert(state.allowed, { id = tonumber(item[1]), itemID = tonumber(item[2]), itemValue = item[3] })
	end
	return state
end

-- WRITING

local function saveRow(tableName, id, columns, isThere)
	local assignments, values = {}, {}
	for column, value in pairs(columns) do
		if value ~= nil and value ~= false then
			table.insert(assignments, "`" .. column .. "` = ?")
			table.insert(values, value)
		end
	end
	table.insert(values, id)
	local sql = isThere and "UPDATE `%s` SET %s WHERE `id` = ?" or "INSERT INTO `%s` SET %s, `id` = ?"
	dbExec(exports.mysql:getConn("mta"), sql:format(tableName, table.concat(assignments, ", ")), unpack(values))
end

local function syncRows(tableName, old, new, getColumns)
	local before, wanted = byID(old), byID(new)
	for _, row in ipairs(old) do
		if not wanted[row.id] then
			dbExec(exports.mysql:getConn("mta"), "DELETE FROM `" .. tableName .. "` WHERE `id` = ?", row.id)
		end
	end
	for _, row in ipairs(new) do
		if before[row.id] ~= row then -- what stays as it was is the same table
			saveRow(tableName, row.id, getColumns(row), before[row.id] ~= nil)
		end
	end
end

local function writeRanks(factionID, team, old, new)
	syncRows("faction_ranks", old, new, function(rank)
		return {
			faction_id = factionID, name = rank.name, permissions = rank.permissions, wage = rank.wage, duty_packages = rank.packages,
			isDefault = rank.isDefault and "1" or "0", isLeader = rank.isLeader and "1" or "0",
		}
	end)
	for _, rank in ipairs(old) do
		FactionRanks[rank.id] = nil
	end
	local order, names, wages = {}, {}, {}
	for _, rank in ipairs(new) do
		FactionRanks[rank.id] = {
			faction_id = factionID, name = rank.name, permissions = rank.permissions, wage = rank.wage, duty_packages = rank.packages,
			isDefault = rank.isDefault and "1" or "0", isLeader = rank.isLeader and "1" or "0",
		}
		table.insert(order, rank.id)
		names[rank.id] = rank.name
		wages[rank.id] = rank.wage
	end
	RanksByFaction[factionID] = order
	local orderText = table.concat(order, ",")
	dbExec(exports.mysql:getConn("mta"), "UPDATE `factions` SET `rank_order` = ? WHERE `id` = ?", orderText, factionID)
	exports.anticheat:setEld(team, "rank_order", orderText, "all")
	exports.anticheat:setEld(team, "ranks", names, "all")
	exports.anticheat:setEld(team, "wages", wages, "all")
	triggerClientEvent("faction-system.cacheRanks", root, FactionRanks)
end

local function writeLocations(factionID, old, new)
	syncRows("duty_locations", old, new, function(place)
		return {
			factionid = factionID, name = place.name, x = place.x, y = place.y, z = place.z, radius = place.radius,
			dimension = place.dimension, interior = place.interior, vehicleid = place.vehicleid, model = place.model,
		}
	end)
	for _, place in ipairs(old) do
		exports.duty:destroyDutyColShape(factionID, place.id)
	end
	locations[factionID] = {}
	for _, place in ipairs(new) do
		locations[factionID][place.id] = {
			place.id, place.name, place.x, place.y, place.z, place.radius, place.dimension, place.interior, place.vehicleid, place.model,
		}
		if not tonumber(place.model) then
			exports.duty:createDutyColShape(place.x, place.y, place.z, place.radius, place.interior, place.dimension, factionID, place.id)
		end
		setElementData(resourceRoot, "maxlindex", math.max(tonumber(getElementData(resourceRoot, "maxlindex")) or 0, place.id))
	end
end

local function writePackages(factionID, old, new)
	syncRows("duty_custom", old, new, function(package)
		return { factionid = factionID, name = package.name, skins = package.skins, locations = package.locations, items = package.items }
	end)
	custom[factionID] = {}
	for _, package in ipairs(new) do
		custom[factionID][package.id] = { package.id, package.name, fromJSON(package.skins) or {}, fromJSON(package.locations) or {}, fromJSON(package.items) or {} }
		setElementData(resourceRoot, "maxcindex", math.max(tonumber(getElementData(resourceRoot, "maxcindex")) or 0, package.id))
	end
end

local function writeAllowed(factionID, team, old, new)
	syncRows("duty_allowed", old, new, function(item)
		return { faction = factionID, itemID = item.itemID, itemValue = tostring(item.itemValue) }
	end)
	local list = {}
	for _, item in ipairs(new) do
		table.insert(list, { item.id, item.itemID, item.itemValue })
		setElementData(resourceRoot, "maxIndex", math.max(tonumber(getElementData(resourceRoot, "maxIndex")) or 0, item.id))
	end
	dutyAllow[factionID] = dutyAllow[factionID] or { factionID, getTeamName(team) }
	dutyAllow[factionID][3] = list
	setElementData(resourceRoot, "dutyAllowTable", dutyAllow)
end

local function writeMembers(factionID, old, new)
	local before = byID(old)
	for _, member in ipairs(new) do
		local was = before[member.id]
		if was and (was.rank ~= member.rank or was.perks ~= member.perks) then
			dbExec(exports.mysql:getConn("mta"), "UPDATE `characters_faction` SET `faction_rank` = ?, `faction_perks` = ? WHERE `character_id` = ? AND `faction_id` = ?",
				member.rank, member.perks, member.id, factionID)
			local player = exports.global:getPlayerFromCharacterID(member.id)
			local factions = player and getElementData(player, "faction")
			if type(factions) == "table" and factions[factionID] then
				factions[factionID].rank = member.rank
				factions[factionID].perks = fromJSON(member.perks) or {}
				exports.anticheat:changeProtectedElementDataEx(player, "faction", factions, true)
			end
		end
	end
end

local function write(factionID, team, old, new)
	-- Their package can be another one in a moment, so nobody may be on duty. The menu shows the old ranks.
	for _, player in ipairs(getPlayersInFaction(factionID)) do
		if getCurrentFactionDuty(player) == factionID then
			triggerEvent("duty:offduty", player)
			outputChatBox("You were taken off duty, because the duty of your faction was changed. Use /duty again.", player, 255, 194, 14)
		end
		if getElementData(player, "factionMenu") == 1 then
			triggerClientEvent(player, "hideFactionMenu", player)
		end
	end
	writeAllowed(factionID, team, old.allowed, new.allowed)
	writeLocations(factionID, old.locations, new.locations)
	writePackages(factionID, old.packages, new.packages)
	writeRanks(factionID, team, old.ranks, new.ranks)
	writeMembers(factionID, old.members, new.members)
	refreshClient("> The duty of this faction was set up again.", factionID)
end

-- THE NEW STATE

-- Hands out numbers that no row of the table uses.
local function newIDs(tableName, elementData)
	local rows = poll("SELECT MAX(`id`) AS `id` FROM `" .. tableName .. "`")
	local id = rows and rows[1] and tonumber(rows[1].id) or 0
	if elementData then
		id = math.max(id, tonumber(getElementData(resourceRoot, elementData)) or 0)
	end
	return function()
		id = id + 1
		return id
	end
end

local function put(rows, row)
	for index, other in ipairs(rows) do
		if other.id == row.id then
			rows[index] = row
			return
		end
	end
	table.insert(rows, row)
end

local function copy(rows)
	local list = {}
	for index, row in ipairs(rows) do
		list[index] = row
	end
	return list
end

-- The number of the allowed item. A weapon is also fine with more ammo than needed.
local function allow(allowed, itemID, value, nextID)
	for _, item in ipairs(allowed) do
		if item.itemID == itemID then
			local isEnough = itemID < 0 and (tonumber(item.itemValue) or 0) >= value
			if isEnough or tostring(item.itemValue) == tostring(value) then
				return item
			end
		end
	end
	local item = { id = nextID(), itemID = itemID, itemValue = value }
	table.insert(allowed, item)
	return item
end

-- An entry of a list: { item = 45, value = 1 }, { weapon = 22, ammo = 85 } or { armor = 50 }
local function readEntry(entry)
	if entry.armor then
		return -ARMOR, entry.armor
	elseif entry.weapon then
		return -entry.weapon, entry.ammo
	end
	return entry.item, entry.value or 1
end

-- Takes items out of every package, also out of those the faction made by itself, and out of the allowed items.
local function removeItems(state, itemIDs)
	local isRemoved = {}
	for _, itemID in ipairs(itemIDs or {}) do
		isRemoved[itemID] = true
	end
	for index, package in ipairs(state.packages) do
		local items, isChanged = fromJSON(package.items) or {}, false
		for key, item in pairs(items) do
			if isRemoved[tonumber(item[2])] then
				items[key], isChanged = nil, true
			end
		end
		if isChanged then -- a new table, because the old one is needed to see what changed
			state.packages[index] = { id = package.id, name = package.name, skins = package.skins, locations = package.locations, items = toJSON(items) }
		end
	end
	for index = #state.allowed, 1, -1 do
		if isRemoved[state.allowed[index].itemID] then
			table.remove(state.allowed, index)
		end
	end
end

local function buildNewState(definition, old, uniforms, isOnlyDuty)
	local new = { allowed = copy(old.allowed), locations = copy(old.locations), packages = copy(old.packages), ranks = {}, members = {} }
	local nextAllowed = newIDs("duty_allowed", "maxIndex")
	for _, entry in ipairs(definition.allowed) do
		local itemID, value = readEntry(entry)
		allow(new.allowed, itemID, value, nextAllowed)
	end

	local nextLocation, places = newIDs("duty_locations", "maxlindex"), {}
	for _, place in ipairs(definition.locations) do
		local existing = findByName(old.locations, place.name)
		local row = {
			id = existing and existing.id or nextLocation(), name = place.name, x = place.x, y = place.y, z = place.z,
			radius = place.radius, interior = place.interior, dimension = place.dimension,
		}
		row = isOnlyDuty and existing or row
		put(new.locations, row)
		places[tostring(row.id)] = row.name
	end

	local nextPackage, packageIDs = newIDs("duty_custom", "maxcindex"), {}
	for _, package in ipairs(definition.packages) do
		local items, skins = {}, {}
		for _, entry in ipairs(package.items) do
			local itemID, value = readEntry(entry)
			local allowed = allow(new.allowed, itemID, itemID == -ARMOR and ARMOR or value, nextAllowed)
			items[tostring(allowed.id)] = itemID < 0 and { allowed.id, itemID, value, tonumber(allowed.itemValue) } or { allowed.id, itemID, value }
		end
		for _, skin in ipairs(package.skins) do
			if type(skin) == "number" then
				table.insert(skins, { skin, "N/A" })
			elseif uniforms[skin] then
				table.insert(skins, { uniforms[skin].skin, uniforms[skin].id })
			end
		end
		local existing = findByName(old.packages, package.name)
		local id = existing and existing.id or nextPackage()
		local where = isOnlyDuty and existing and existing.locations or toJSON(places)
		put(new.packages, { id = id, name = package.name, skins = toJSON(skins), locations = where, items = toJSON(items) })
		packageIDs[package.name] = id
	end
	removeItems(new, definition.notFromDuty)
	if isOnlyDuty then
		new.ranks, new.members = copy(old.ranks), copy(old.members)
		return new
	end

	-- The list of members in F3 is sorted by the number of the rank, so the lowest rank needs the lowest number.
	local isThere = true
	for _, rank in ipairs(definition.ranks) do
		isThere = isThere and findByName(old.ranks, rank.name) ~= nil
	end
	local nextRank = newIDs("faction_ranks")
	for index = #definition.ranks, 1, -1 do
		local rank, packages = definition.ranks[index], {}
		for _, name in ipairs(rank.packages) do
			table.insert(packages, packageIDs[name])
		end
		table.sort(packages)
		table.insert(new.ranks, 1, {
			id = isThere and findByName(old.ranks, rank.name).id or nextRank(), name = rank.name,
			permissions = table.concat(rank.permissions, ","), wage = rank.wage, packages = table.concat(packages, ","),
			isLeader = index == 1, isDefault = index == #definition.ranks,
		})
	end
	return new
end

-- The new rank for somebody with an old one: the same name, or about the same place in the list.
local function findNewRank(oldRanks, newRanks, rankID)
	for index, rank in ipairs(oldRanks) do
		if rank.id == rankID then
			local place = #oldRanks > 1 and (index - 1) / (#oldRanks - 1) or 1
			return findByName(newRanks, rank.name) or rank.isLeader and newRanks[1] or rank.isDefault and newRanks[#newRanks]
				or newRanks[math.floor(place * (#newRanks - 1) + 0.5) + 1]
		end
	end
	return newRanks[#newRanks]
end

local function moveMembers(old, new)
	local oldRanks = byID(old.ranks)
	for _, member in ipairs(old.members) do
		local rank, oldRank = findNewRank(old.ranks, new.ranks, member.rank), oldRanks[member.rank]
		local perks = RankDuties.replace(fromJSON(member.perks), oldRank and oldRank.packages, rank.packages)
		table.insert(new.members, { id = member.id, name = member.name, rank = rank.id, perks = toJSON(perks) })
	end
end

-- THE FILE FOR `undo`

local function readBackup(definition)
	if not fileExists(definition.backup) then
		return nil
	end
	local file = fileOpen(definition.backup, true)
	if not file then
		return nil
	end
	local backup = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	return type(backup) == "table" and type(backup.state) == "table" and backup or nil
end

local function writeBackup(definition, backup)
	if fileExists(definition.backup) then
		fileDelete(definition.backup)
	end
	local file = fileCreate(definition.backup)
	if not file then
		return false
	end
	fileWrite(file, toJSON(backup))
	fileClose(file)
	return true
end

local LISTS = { "ranks", "packages", "locations", "allowed" }

local function rememberNewRows(backup, old, new)
	for _, name in ipairs(LISTS) do
		local before = byID(old[name])
		for _, row in ipairs(new[name]) do
			if not before[row.id] then
				table.insert(backup.added[name], row.id)
			end
		end
	end
end

-- The old rows again, together with what the faction made by itself after the setup.
local function buildOldState(backup, current)
	local state = { members = {} }
	for _, name in ipairs(LISTS) do
		state[name] = copy(backup.state[name])
		local isKnown = byID(state[name])
		for _, id in ipairs(backup.added[name]) do
			isKnown[id] = true
		end
		for _, row in ipairs(current[name]) do
			if not isKnown[row.id] then
				table.insert(state[name], row)
			end
		end
	end
	local before, isRank, isPackage = byID(backup.state.members), byID(state.ranks), byID(state.packages)
	for _, member in ipairs(current.members) do
		local was = before[member.id]
		if was then
			table.insert(state.members, was)
		else -- joined later
			local rank = isRank[member.rank] or findNewRank(current.ranks, state.ranks, member.rank)
			local perks = {}
			for _, id in ipairs(RankDuties.toList(fromJSON(member.perks))) do
				if isPackage[id] then
					table.insert(perks, id)
				end
			end
			table.insert(state.members, { id = member.id, name = member.name, rank = rank.id, perks = toJSON(perks) })
		end
	end
	return state
end

-- THE COMMAND

local function showMembers(player, old, new)
	local names, before = {}, byID(old.members)
	for _, state in ipairs({ old, new }) do
		for _, rank in ipairs(state.ranks) do
			names[rank.id] = rank.name
		end
	end
	local newNames = {}
	for _, rank in ipairs(new.ranks) do
		newNames[rank.id] = rank.name
	end
	outputConsole("The members and their ranks (before -> now):", player)
	for _, member in ipairs(new.members) do
		outputConsole("  " .. member.name .. ": " .. tostring(names[before[member.id].rank] or "no rank") .. " -> " .. tostring(newNames[member.rank]), player)
	end
end

local function findProblem(definition)
	local team = getFactionFromID(definition.faction)
	if not isElement(team) or tonumber(getElementData(team, "type")) ~= LAW then
		return "Faction #" .. definition.faction .. " doesn't exist, or it isn't a police faction."
	elseif getElementData(resourceRoot, "dutyadmin") then
		return "Somebody has /dutyadmin open. Close it first."
	end
	local duty = getResourceFromName("duty")
	if not duty or getResourceState(duty) ~= "running" then
		return "The resource duty isn't running."
	end
	local columns = poll("SHOW COLUMNS FROM `faction_ranks` LIKE 'duty_packages'")
	if not columns or #columns == 0 then
		return "The database isn't ready yet, `faction_ranks` has no column `duty_packages`. Restart the resource factions and try again."
	end
	return nil
end

local function getUniforms(player, factionID)
	local clothes = getResourceFromName("clothes")
	local uniforms = clothes and getResourceState(clothes) == "running" and exports.clothes:addUniforms(factionID)
	if not uniforms then
		answer(player, false, "The own uniforms are missing, because the resource clothes didn't answer. Use it again with reset later.")
	end
	return uniforms or {}
end

function FactionSetup.run(player, commandName, definition, option)
	local problem = findProblem(definition)
	local backup = readBackup(definition)
	if not problem and option == "undo" and not backup then
		problem = "There is nothing to undo."
	elseif not problem and option == "duty" and not backup then
		problem = definition.name .. " isn't set up yet. Use /" .. commandName .. " first."
	end
	if problem then
		return answer(player, false, problem)
	elseif backup and option ~= "undo" and option ~= "reset" and option ~= "duty" then
		return outputChatBox(definition.name .. " was set up already. /" .. commandName .. " duty renews only the duty packages, /" .. commandName .. " reset also the ranks. Your own changes to these are lost then. /"
			.. commandName .. " undo brings the old ones back.", player, 255, 194, 14)
	end

	-- /dutyadmin only saves when the resource stops
	saveChanges()
	dutyAllowChanges = {}

	local factionID = definition.faction
	local team = getFactionFromID(factionID)
	local old = readState(factionID)
	if not old then
		return answer(player, false, "The database didn't answer.")
	end

	if option == "undo" then
		local new = buildOldState(backup, old)
		write(factionID, team, old, new)
		fileDelete(definition.backup)
		showMembers(player, old, new)
		answer(player, true, "The old ranks and duty packages of " .. definition.name .. " are back.")
		exports.logs:dbLog(player, 4, team, "Undid the setup of the ranks and duty packages")
		return
	end

	local isOnlyDuty = option == "duty"
	local new = buildNewState(definition, old, getUniforms(player, factionID), isOnlyDuty)
	if not isOnlyDuty then
		moveMembers(old, new)
	end
	backup = backup or { state = old, added = { ranks = {}, packages = {}, locations = {}, allowed = {} } }
	rememberNewRows(backup, old, new)
	if not writeBackup(definition, backup) then
		return answer(player, false, "Nothing was changed, because the backup file couldn't be written.")
	end
	write(factionID, team, old, new)
	if isOnlyDuty then
		answer(player, true, "The " .. #definition.packages .. " duty packages of " .. definition.name .. " are renewed. The ranks and the members stay as they were.")
		exports.logs:dbLog(player, 4, team, "Renewed the duty packages")
		return
	end
	showMembers(player, old, new)
	answer(player, true, definition.name .. " is ready: " .. #definition.ranks .. " ranks, " .. #definition.packages .. " duty packages and "
		.. #definition.locations .. " duty locations.")
	outputChatBox("Press F8 to see the new rank of every member. /" .. commandName .. " undo brings the old ones back.", player, 255, 194, 14)
	exports.logs:dbLog(player, 4, team, "Set up the ranks and duty packages")
end
