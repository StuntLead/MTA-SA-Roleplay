-- Decides which commands of the list a player can use, and what stands behind "Who can use it".

local RANKS = {
	trial = { "isPlayerTrialAdmin", "Trial Admin+" },
	admin = { "isPlayerAdmin", "Admin+" },
	senior = { "isPlayerSeniorAdmin", "Senior Admin+" },
	lead = { "isPlayerLeadAdmin", "Lead Admin+" },
	head = { "isPlayerHeadAdmin", "Head Admin" },
	supporter = { "isPlayerSupporter", "Supporter" },
	supportmanager = { "isPlayerSupportManager", "Support Manager" },
	tester = { "isPlayerTester", "Script Tester+" },
	scripter = { "isPlayerScripter", "Trial Scripter+" },
	leadscripter = { "isPlayerLeadScripter", "Scripter" },
	vct = { "isPlayerVCTMember", "Vehicle Team" },
	vctleader = { "isPlayerVehicleConsultant", "Vehicle Team leader" },
	mapper = { "isPlayerMappingTeamMember", "Mapping Team" },
	mapperleader = { "isPlayerMappingTeamLeader", "Mapping Team leader" },
	fmt = { "isPlayerFMTMember", "Faction Team" },
	fmtleader = { "isPlayerFMTLeader", "Faction Team leader" },
	staff = { "isPlayerStaff", "All staff" },
}

local TYPE_NAMES = {
	[0] = "Gangs", [1] = "Mafia", [2] = "Police", [3] = "Government", [4] = "Medics", [5] = "Other factions", [6] = "News", [7] = "Dealerships",
}

local JOB_NAMES = { "Delivery driver", "Taxi driver", "Bus driver", "City maintenance", "Mechanic", "Locksmith" }

local function getFactionLabel(id)
	return exports.factions:getFactionName(id) or false
end

local function getPoliceDogRight(player)
	local pdSystem = getResourceFromName("pd-system")
	local root = pdSystem and getResourceRootElement(pdSystem)
	local name = getPlayerName(player):gsub("_", " ")
	for _, user in pairs(root and getElementData(root, "dogs:table") or {}) do
		if user.charactername == name then
			return true, tonumber(user.attack) == 1
		end
	end
	return false, false
end

-- Every function gets the player and the parts of the word behind the ":"
local CHECKS = {
	faction = function(player)
		return next(getElementData(player, "faction") or {}) ~= nil
	end,
	f = function(player, id)
		return exports.factions:isPlayerInFaction(player, tonumber(id))
	end,
	type = function(player, factionType)
		return exports.factions:isInFactionType(player, tonumber(factionType))
	end,
	can = function(player, id, permission)
		if id ~= "any" then
			return exports.factions:hasMemberPermissionTo(player, tonumber(id), permission)
		end
		for factionID in pairs(getElementData(player, "faction") or {}) do
			if exports.factions:hasMemberPermissionTo(player, factionID, permission) then
				return true
			end
		end
		return false
	end,
	rank = function(player, id, minimum)
		local isMember, rank = exports.factions:isPlayerInFaction(player, tonumber(id))
		return isMember and (tonumber(rank) or 0) >= tonumber(minimum)
	end,
	gov = function(player)
		return exports.factions:canManageGovernment(player)
	end,
	job = function(player, id)
		return tonumber(getElementData(player, "job")) == tonumber(id)
	end,
	perk = function(player, id)
		return (exports.donators:hasPlayerPerk(player, tonumber(id)))
	end,
	dog = function(player, attack)
		local canUse, canAttack = getPoliceDogRight(player)
		return canUse and (not attack or canAttack)
	end,
	level = function(player, minimum)
		return (tonumber(getElementData(player, "admin_level")) or 0) >= tonumber(minimum)
	end,
}

local LABELS = {
	faction = function() return "Faction members" end,
	f = getFactionLabel,
	type = function(factionType) return TYPE_NAMES[tonumber(factionType)] end,
	can = function(id)
		if id == "any" then
			return "Faction leaders"
		end
		local name = getFactionLabel(id)
		return name and name .. " leaders"
	end,
	rank = function(id)
		local name = getFactionLabel(id)
		return name and name .. " leaders"
	end,
	gov = function()
		local name = getFactionLabel(3)
		return name and name .. " leaders"
	end,
	job = function(id) return JOB_NAMES[tonumber(id)] end,
	perk = function() return "Donators" end,
	dog = function() return "Dog handlers" end,
	level = function() return "Head Admin" end,
}

local function split(word)
	local name, first, second = word:match("^(%w+):?(%w*):?([%w_]*)$")
	return name, first ~= "" and first or nil, second ~= "" and second or nil
end

-- Returns a function that says if the player can use something. It asks for every word only once.
function Commands.getChecker(player)
	local answers = {}
	return function(access)
		if not access then
			return true
		end
		for word in access:gmatch("%S+") do
			if answers[word] == nil then
				local name, first, second = split(word)
				if RANKS[name] then
					answers[word] = exports.integration[RANKS[name][1]](exports.integration, player) == true
				else
					answers[word] = CHECKS[name] ~= nil and CHECKS[name](player, first, second) and true or false
				end
			end
			if answers[word] then
				return true
			end
		end
		return false
	end
end

function Commands.describeAccess(access)
	if not access then
		return "Everyone"
	end
	local labels, seen = {}, {}
	for word in access:gmatch("%S+") do
		local name, first = split(word)
		local label = RANKS[name] and RANKS[name][2] or (LABELS[name] and LABELS[name](first))
		if label and not seen[label] then
			seen[label] = true
			labels[#labels + 1] = label
		end
	end
	return #labels > 0 and table.concat(labels, ", ") or "Some factions" -- when the faction is deleted
end

-- With a typing mistake in "access" the command isn't shown to anyone by that word, so tell it in the server console.
for _, command in ipairs(Commands.list) do
	for word in (command.access or ""):gmatch("%S+") do
		local name = split(word)
		if not RANKS[name] and not CHECKS[name] then
			outputDebugString("F1 help: unknown access \"" .. word .. "\" for " .. (command.names[1] or command.key), 2)
		end
	end
end
