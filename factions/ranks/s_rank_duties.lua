--[[
	Duty packages that belong to a rank.

	Whoever gets the rank can use its packages in /duty, and loses them with the next rank. Packages that a leader gave by
	hand (F3, "Manage Duty Perks") stay, whatever the rank is. They are set in F3, in the "Rank Management System".

	Saved in `faction_ranks`.`duty_packages` as "1,2,3".
]]

RankDuties = {}

local MIGRATIONS = { "ALTER TABLE `faction_ranks` ADD COLUMN `duty_packages` VARCHAR(255) NULL DEFAULT NULL" }

addEventHandler("onResourceStart", resourceRoot, function()
	exports.mysql:createMigrations(getResourceName(getThisResource()), MIGRATIONS)
end)

-- "1,2" or { 1, "2" } become { 1, 2 }, and { [1] = true, [2] = true }
local function toList(packages)
	local list, isInList = {}, {}
	if type(packages) == "string" then
		packages = split(packages, ",")
	end
	for _, id in ipairs(type(packages) == "table" and packages or {}) do
		id = tonumber(id)
		if id and not isInList[id] then
			isInList[id] = true
			table.insert(list, id)
		end
	end
	return list, isInList
end
RankDuties.toList = toList

function RankDuties.get(rankID)
	local rank = FactionRanks[tonumber(rankID)]
	return toList(rank and rank.duty_packages and tostring(rank.duty_packages))
end

-- The perks of a member after the packages `old` were replaced with `new`.
function RankDuties.replace(perks, old, new)
	local _, isOld = toList(old)
	local result = {}
	for _, id in ipairs(toList(perks)) do
		if not isOld[id] then
			table.insert(result, id)
		end
	end
	for _, id in ipairs(toList(new)) do
		table.insert(result, id)
	end
	return (toList(result))
end

local function savePerks(characterID, factionID, perks)
	dbExec(exports.mysql:getConn("mta"), "UPDATE `characters_faction` SET `faction_perks` = ? WHERE `character_id` = ? AND `faction_id` = ?",
		toJSON(perks), characterID, factionID)
end

-- Somebody who works with a package has to go off duty before it is taken away, otherwise the gear stays with them.
function RankDuties.endDuty(player, perks)
	local duty = tonumber(getElementData(player, "duty")) or 0
	local _, isAllowed = toList(perks)
	if duty > 0 and not isAllowed[duty] then
		triggerEvent("duty:offduty", player)
	end
end

local function changePerks(characterID, factionID, old, new, savedPerks)
	local player = exports.global:getPlayerFromCharacterID(characterID)
	local factions = player and getElementData(player, "faction")
	local membership = type(factions) == "table" and factions[factionID]
	if not membership then
		savePerks(characterID, factionID, RankDuties.replace(type(savedPerks) == "string" and fromJSON(savedPerks), old, new))
		return
	end
	local perks = RankDuties.replace(membership.perks, old, new)
	if getCurrentFactionDuty(player) == factionID then
		RankDuties.endDuty(player, perks)
	end
	membership.perks = perks
	exports.anticheat:changeProtectedElementDataEx(player, "faction", factions, true)
	savePerks(characterID, factionID, perks)
end

local function changePerksOf(where, factionID, old, new, ...)
	if #old == 0 and #new == 0 then
		return
	end
	dbQuery(function(query)
		for _, row in ipairs(dbPoll(query, 0) or {}) do
			changePerks(tonumber(row.character_id), factionID, old, new, row.faction_perks)
		end
	end, exports.mysql:getConn("mta"), "SELECT `character_id`, `faction_perks` FROM `characters_faction` WHERE `faction_id` = ? AND " .. where, factionID, ...)
end

-- Call this after somebody got another rank. A new member has no old rank.
function RankDuties.onRankChange(characterID, factionID, oldRank, newRank)
	if tonumber(characterID) then
		changePerksOf("`character_id` = ?", factionID, RankDuties.get(oldRank), RankDuties.get(newRank), tonumber(characterID))
	end
end

-- The same for a rank that was deleted, so its packages have to be known.
function RankDuties.onRankRemoved(characterID, factionID, oldPackages, newRank, savedPerks)
	local new = RankDuties.get(newRank)
	if #oldPackages > 0 or #new > 0 then
		changePerks(characterID, factionID, oldPackages, new, savedPerks)
	end
end

-- Sets the packages of a rank, for everybody who has it as well.
function RankDuties.set(rankID, factionID, packages)
	local rank = FactionRanks[rankID]
	if not rank or tonumber(rank.faction_id) ~= factionID then
		return false
	end
	local new = {}
	for _, id in ipairs(toList(packages)) do
		if custom[factionID] and custom[factionID][id] then
			table.insert(new, id)
		end
	end
	table.sort(new)
	local old, text = RankDuties.get(rankID), table.concat(new, ",")
	if table.concat(old, ",") == text then
		return false
	end
	rank.duty_packages = text
	dbExec(exports.mysql:getConn("mta"), "UPDATE `faction_ranks` SET `duty_packages` = ? WHERE `id` = ?", text, rankID)
	changePerksOf("`faction_rank` = ?", factionID, old, new, rankID)
	return true
end

-- A package was deleted. Its number can be used again later, so no rank may keep it.
function RankDuties.forget(packageID, factionID)
	for _, rankID in ipairs(getFactionRanks(factionID)) do
		local packages, isInList = RankDuties.get(rankID)
		if isInList[packageID] then
			RankDuties.set(rankID, factionID, packages)
		end
	end
end

-- The resource "duty" gets everything from here. Without this it had nothing after its own restart.
addEventHandler("onResourceStart", root, function(resource)
	if getResourceName(resource) ~= "duty" then
		return
	end
	setTimer(function()
		if getResourceState(resource) ~= "running" then
			return
		end
		for factionID, list in pairs(locations) do
			for id, place in pairs(list) do
				if not tonumber(place[10]) then
					exports.duty:createDutyColShape(place[3], place[4], place[5], place[6], place[8], place[7], factionID, id)
				end
			end
		end
		setElementData(getResourceRootElement(resource), "factionDuty", custom)
		setElementData(getResourceRootElement(resource), "factionLocations", locations)
	end, 500, 1)
end)
