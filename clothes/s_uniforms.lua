--[[
	Uniforms that come with the server, for the duty packages of a faction. The pictures are in uniforms/.

	They are normal faction uniforms (table `clothing`, distribution 5). Their `url` is the file instead of a website.
	/setuplspd in the resource factions adds the ones of the LSPD.
]]

Uniforms = {}

local FACTION_UNIFORM = 5
local LIST = {
	lspd_cadet_m = { faction = 1, skin = 282, name = "LSPD Cadet (man)" },
	lspd_cadet_f = { faction = 1, skin = 191, name = "LSPD Cadet (woman)" },
	lspd_officer_f = { faction = 1, skin = 172, name = "LSPD Officer (woman)" },
	lspd_officer_white_m = { faction = 1, skin = 280, name = "LSPD Officer (white man)" },
	lspd_officer_black_m = { faction = 1, skin = 265, name = "LSPD Officer (black man)" },
	lspd_officer_black_f = { faction = 1, skin = 194, name = "LSPD Officer (black woman)" },
	lspd_officer_hispanic_m = { faction = 1, skin = 267, name = "LSPD Officer (Hispanic man)" },
	lspd_officer_hispanic_f = { faction = 1, skin = 194, name = "LSPD Officer (Hispanic woman)" },
	lspd_officer_asian_m = { faction = 1, skin = 280, name = "LSPD Officer (Asian man)" },
	lspd_officer_asian_f = { faction = 1, skin = 194, name = "LSPD Officer (Asian woman)" },
	lspd_swat_black = { faction = 1, skin = 285, name = "LSPD S.W.A.T. (black)" },
	lspd_swat_green = { faction = 1, skin = 285, name = "LSPD S.W.A.T. (green and tan)" },
	lspd_detective_m = { faction = 1, skin = 286, name = "LSPD Detective (man)" },
	lspd_detective_f = { faction = 1, skin = 211, name = "LSPD Detective (woman)" },
	lspd_swat_f = { faction = 1, skin = 191, name = "LSPD S.W.A.T. (woman)" },
	lspd_command_m = { faction = 1, skin = 282, name = "LSPD Command Staff (man)" },
	lspd_command_f = { faction = 1, skin = 172, name = "LSPD Command Staff (woman)" },
}

local function getURL(name)
	return "uniforms/" .. name .. ".jpg"
end

local function getName(clothing)
	local name = clothing and clothing.distribution == FACTION_UNIFORM and type(clothing.url) == "string" and clothing.url:match("^uniforms/([%w_]+)%.jpg$")
	return name and LIST[name] and LIST[name].faction == -clothing.creator_char and name or nil
end

-- The file of the picture, or nil if it isn't one of these uniforms.
function Uniforms.getPicture(id)
	local name = getName(savedClothing[id])
	return name and getURL(name)
end

-- The window of /duty shows a preview of them, so the clients have to know which one is which.
function Uniforms.publish()
	local names = {}
	for id, clothing in pairs(savedClothing) do
		names[tostring(id)] = getName(clothing)
	end
	setElementData(resourceRoot, "uniforms", names)
end

-- Adds the uniforms that the faction doesn't have yet. Returns { name = { id = number, skin = model } } of all of them.
function addUniforms(factionID)
	local connection = exports.mysql:getConn("mta")
	local query = dbQuery(connection, "SELECT `id`, `url` FROM `clothing` WHERE `creator_char` = ? AND `distribution` = ? AND `url` LIKE 'uniforms/%'",
		-factionID, FACTION_UNIFORM)
	local rows = query and dbPoll(query, 10000)
	if not rows then
		return false
	end
	local ids = {}
	for _, row in ipairs(rows) do
		ids[row.url] = tonumber(row.id)
	end

	local result = {}
	for name, uniform in pairs(LIST) do
		if uniform.faction == factionID then
			local url = getURL(name)
			local id = ids[url]
			if not id then
				query = dbQuery(connection, "INSERT INTO `clothing` SET `skin` = ?, `url` = ?, `description` = ?, `price` = 50, `creator_char` = ?, "
					.. "`distribution` = ?, `manufactured_date` = NOW()", uniform.skin, url, uniform.name, -factionID, FACTION_UNIFORM)
				local isAdded, _, newID = dbPoll(query, 10000)
				id = isAdded and tonumber(newID)
			end
			if id then
				savedClothing[id] = savedClothing[id] or {
					id = id, skin = uniform.skin, url = url, description = uniform.name, price = 50, sold = 0,
					creator_char = -factionID, creator_charname = exports.factions:getFactionName(factionID),
					distribution = FACTION_UNIFORM, for_sale_until = 0, date = exports.datetime:now(), mdate = exports.datetime:now(),
				}
				result[name] = { id = id, skin = uniform.skin }
			end
		end
	end
	Uniforms.publish()
	return result
end
