--[[
	The settings of the prison system, for the server and the clients.
	New jail system by: Chaos for OwlGaming
]]
pd_offline_jail = false -- PD Offline Jailing enabled or disabled. Reminder: Always enabled for admins.
pd_update_access = 59 -- Allows this faction ID to update/remove offline prisoners
hourLimit = 0 -- 0 is infinite, otherwise this is the max they can jail in hours

LSPD_FACTION = 1
MAX_DAYS = 3650 -- the longest sentence
LIFE_DAYS = 100 -- from here on it's a life sentence, whose time doesn't run faster while the prisoner is online
MAX_FINE = 100000
MAX_CHARGES_LENGTH = 250

-- The prison is in one interior, and has its square, yard and parking lot in front of it.
PRISON = {
	interior = 2,
	dimension = 18, -- the ID of the property
	outside = { 1060, -325, 74, 110 }, -- x, y, z, radius
	yard = { 1087.6, -363.2, 1121.5, -282.8 }, -- min x, min y, max x, max y
	visiting = { 2529.3, -1291.5, 2539.6, -1279.7, 1029.5, 1034.5 }, -- min x, min y, max x, max y, min z, max z
	ped = { 2532.1, -1301.7, 1031.42, 270 }, -- x, y, z, rotation
}

LSPD = { interior = 6, dimension = 6 }

-- The doors to the outside that prisoners and officers walk through. Each side is x, y, z, int, dim, rotation.
DOORS = {
	{ inside = { 2535.95, -1306.2, 1031.42, 2, 18, 0 }, outside = { 1012.2, -311.5, 74.04, 0, 0, 90 } }, -- the intake
	{ inside = { 2561.85, -1280.95, 1031.42, 2, 18, 180 }, outside = { 1088.7, -309, 74.04, 0, 0, 270 } }, -- the yard
}

-- Skins, ID = clothing:id. c_uniform.lua has the orange clothes of these IDs.
-- Male Skins
bMale = 305
bMaleID = 22638
wMale = 305
wMaleID = 22639
aMale = 305
aMaleID = 22639

-- Female Skins
bFemale = 69
bFemaleID = 22640
wFemale = 69
wFemaleID = 22641
aFemale = 69
aFemaleID = 22641

cells = {
-- [codeName] = x, y, z, int, dim, locationCode
	["1A"] = { 2541.85, -1304.8, 1031.42, 2, 18, location = "Prison" },
	["2A"] = { 2545.21, -1304.8, 1031.42, 2, 18, location = "Prison" },
	["3A"] = { 2548.57, -1304.8, 1031.42, 2, 18, location = "Prison" },
	["4A"] = { 2551.93, -1304.8, 1031.42, 2, 18, location = "Prison" },
	["5A"] = { 2555.29, -1304.8, 1031.42, 2, 18, location = "Prison" },
	["6A"] = { 2558.65, -1304.8, 1031.42, 2, 18, location = "Prison" },
	["7A"] = { 2541.85, -1304.8, 1034.16, 2, 18, location = "Prison" },
	["8A"] = { 2545.21, -1304.8, 1034.16, 2, 18, location = "Prison" },
	["9A"] = { 2548.57, -1304.8, 1034.16, 2, 18, location = "Prison" },
	["10A"] = { 2551.93, -1304.8, 1034.16, 2, 18, location = "Prison" },
	["11A"] = { 2555.29, -1304.8, 1034.16, 2, 18, location = "Prison" },
	["12A"] = { 2558.65, -1304.8, 1034.16, 2, 18, location = "Prison" },
	["1B"] = { 2541.85, -1282.5, 1031.42, 2, 18, location = "Prison" },
	["2B"] = { 2545.21, -1282.5, 1031.42, 2, 18, location = "Prison" },
	["3B"] = { 2548.57, -1282.5, 1031.42, 2, 18, location = "Prison" },
	["4B"] = { 2551.93, -1282.5, 1031.42, 2, 18, location = "Prison" },
	["5B"] = { 2555.29, -1282.5, 1031.42, 2, 18, location = "Prison" },
	["6B"] = { 2558.65, -1282.5, 1031.42, 2, 18, location = "Prison" },
	["7B"] = { 2541.85, -1282.5, 1034.16, 2, 18, location = "Prison" },
	["8B"] = { 2545.21, -1282.5, 1034.16, 2, 18, location = "Prison" },
	["9B"] = { 2548.57, -1282.5, 1034.16, 2, 18, location = "Prison" },
	["10B"] = { 2551.93, -1282.5, 1034.16, 2, 18, location = "Prison" },
	["11B"] = { 2555.29, -1282.5, 1034.16, 2, 18, location = "Prison" },
	["12B"] = { 2558.65, -1282.5, 1034.16, 2, 18, location = "Prison" },
	["1S"] = { 2568.22, -1282.4, 1031.42, 2, 18, location = "Prison" },
	["2S"] = { 2572.11, -1282.4, 1031.42, 2, 18, location = "Prison" },
	["3S"] = { 2576.01, -1282.4, 1031.42, 2, 18, location = "Prison" },
	["PD1"] = { 264.9, 82.4, 1001.04, 6, 6, location = "LSPD" },
	["PD2"] = { 264.9, 86.8, 1001.04, 6, 6, location = "LSPD" },
}

-- Sentences from before the prison moved can have a cell that is gone. They go to this one.
DEFAULT_CELL = "1A"

-- Where an officer and the prisoner have to be for an arrest.
arrestAreas = {
	-- x, y, z, radius, int, dim
	["Prison"] = { 2535, -1301.8, 1031.42, 7, 2, 18 }, -- the intake
	["LSPD"] = { 268, 84.1, 1001.04, 11, 6, 6 }, -- the cells
}

releaseLocations = {
	-- x, y, z, int, dim, rotation
	["Prison"] = { 1027.4, -371, 73.6, 0, 0, 180 }, -- in front of the main gate
	["LSPD"] = { 1544.5283203125, -1669.046875, 13.558586120605, 0, 0, 90 },
}

function isInArrestArea(player)
	local x, y, z = getElementPosition(player)
	for name, area in pairs(arrestAreas) do
		if getElementInterior(player) == area[5] and getElementDimension(player) == area[6]
			and getDistanceBetweenPoints3D(x, y, z, area[1], area[2], area[3]) <= area[4] then
			return name
		end
	end
	return false
end

function isCloseTo(player, targetPlayer)
	if exports.integration:isPlayerTrialAdmin(player) or exports.factions:isPlayerInFaction(player, pd_update_access) then
		return true
	end
	if not isElement(targetPlayer) or getElementDimension(player) ~= getElementDimension(targetPlayer) then
		return false
	end
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, getElementPosition(targetPlayer)) < 30
end

-- Whether the player is in the prison or right in front of it.
function isAtPrison(player)
	local interior, dimension = getElementInterior(player), getElementDimension(player)
	if interior == PRISON.interior and dimension == PRISON.dimension then
		return true
	end
	local x, y, z = getElementPosition(player)
	local outside = PRISON.outside
	return interior == 0 and dimension == 0 and getDistanceBetweenPoints3D(x, y, z, outside[1], outside[2], outside[3]) <= outside[4]
end

-- The names of the cells of a place, in order: 1A, 2A, ... 12B, 1S.
function getCellNames(location)
	local names = {}
	for name, cell in pairs(cells) do
		if cell.location == location then
			table.insert(names, name)
		end
	end
	local function getKey(name)
		local number, block = name:match("^(%d+)(%a)$")
		return block and block .. ("%03d"):format(number) or name
	end
	table.sort(names, function(a, b)
		return getKey(a) < getKey(b)
	end)
	return names
end

function isLife(seconds)
	return seconds >= LIFE_DAYS * 86400
end

-- Rounded up to a minute, so that it's never "0 min" while there's still time left.
function splitTime(seconds)
	local minutes = math.max(0, math.ceil(seconds / 60))
	return math.floor(minutes / 1440), math.floor(minutes / 60) % 24, minutes % 60
end

function formatTime(seconds)
	if isLife(seconds) then
		return "Life"
	end
	local days, hours, minutes = splitTime(seconds)
	local parts = {}
	if days > 0 then
		table.insert(parts, days .. (days == 1 and " day" or " days"))
	end
	if hours > 0 then
		table.insert(parts, hours .. (hours == 1 and " hour" or " hours"))
	end
	if minutes > 0 or #parts == 0 then
		table.insert(parts, minutes .. " min")
	end
	return table.concat(parts, " ")
end

-- What the law book allows for these articles, as in getLawLimits of the item-system. Or nil and the reason why it isn't possible.
function getSentenceLimits(numbers)
	local limits, problem = exports["item-system"]:getLawLimits("arrest", numbers)
	if limits then
		limits.fine = { math.min(limits.fine[1], MAX_FINE), math.min(limits.fine[2], MAX_FINE) }
	end
	return limits, problem
end

-- Why this punishment doesn't fit the law book, or nil. Without a fine it's a change of an old sentence: then only the longest
-- time counts, because a part of it is served already.
function getSentenceProblem(numbers, minutes, fine)
	local limits, problem = getSentenceLimits(numbers)
	if not limits then
		return problem
	elseif minutes > limits.jail[2] then
		return "The longest time for these articles is " .. formatTime(limits.jail[2] * 60) .. "."
	elseif fine and minutes < limits.jail[1] then
		return "The shortest time for these articles is " .. formatTime(limits.jail[1] * 60) .. "."
	elseif fine and (fine < limits.fine[1] or fine > limits.fine[2]) then
		return ("The fine has to be from $%s to $%s for these articles."):format(
			exports.global:formatMoney(limits.fine[1]), exports.global:formatMoney(limits.fine[2]))
	end
end
