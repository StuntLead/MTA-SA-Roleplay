--[[
	The ID of a new faction. Many scripts know a faction only by its ID: the news belong to the faction with ID 20, whatever
	its name is. These IDs are reserved here, so nobody gives them to another faction by accident.
	When a script starts to use a fixed ID, add it to RESERVED.
]]

FactionIds = { MAX = 999 }

local RESERVED = {
	-- [ID] = { who it is for, what the scripts do with it }
	[1] = { "Los Santos Police Department", "all police systems" },
	[2] = { "Los Santos Emergency Services", "medics, firefighters and the hospital" },
	[3] = { "Government of Los Santos", "taxes, the casino and the Fun Pier" },
	[4] = { "Bureau of Traffic Services", "towing, the impound and repairs" },
	[5] = { "an old faction without a name", "Pay 'n' Spray bills go to the faction" },
	[15] = { "the Sheriff's Department", "the look of its cars" },
	[17] = { "Bank of Los Santos", "phone number 2500 and its ID card" },
	[20] = { "San Andreas Network", "news, adverts, auctions, the TV camera and the photographer job" },
	[42] = { "a second towing faction", "messages about towed vehicles" },
	[45] = { "an old police faction", "blips and speedcams" },
	[47] = { "Los Santos International Airport", "airport gates, pilot licenses and the air radio" },
	[50] = { "Superior Court of San Andreas", "gun licenses, its impound and the police computer" },
	[54] = { "an old prison faction", "messages of the prison" },
	[59] = { "the highway patrol", "gun licenses, toll booths and radio codes" },
	[64] = { "San Andreas Public Transport", "the bus lines" },
	[69] = { "an old city department", "the department radio" },
	[74] = { "JGC", "importing cargo and roadblocks" },
	[78] = { "RPMF Incorporated", "its ID card" },
	[81] = { "United States Marine Corps", "work in the prison and the department radio" },
	[83] = { "Duffy", "roadblocks" },
	[84] = { "Department of Corrections", "its ID card" },
	[86] = { "National Park Service", "its ID card" },
	[87] = { "the toll company", "closing toll booths" },
	[91] = { "Astro Corporation", "its ID card" },
	[93] = { "Lamborghini Automotive", "its ID card" },
	[99] = { "Legal Corporation", "its ID card" },
	[101] = { "Sharp Towing", "its ID card" },
	[104] = { "SL Incorporated", "importing cargo" },
	[130] = { "LSMA", "the speakers at the desert drag strip" },
	[134] = { "St John Ambulance", "the department radio and its ID card" },
	[142] = { "the County Sheriff's Department", "phone number 311 and the department radio" },
	[145] = { "San Andreas Action News", "its ID card" },
	[147] = { "Dinoco", "making its own goods" },
	[159] = { "Western Solutions LLC", "making its own goods" },
	[164] = { "All Saints Hospital", "medic tools and the medical radio" },
	[172] = { "Pizza Stack", "its ID card" },
	[210] = { "Red Rose Funeral Home", "its ID card" },
	[212] = { "Sparta Inc.", "making its own goods" },
}

local function getFaction(id, factions)
	for _, faction in ipairs(factions or {}) do
		if tonumber(faction.id) == id then
			return faction
		end
	end
end

-- factions is a list of the factions that exist, with id and name. Gives back "invalid", "taken" with the name of that
-- faction, "reserved" with who it is for and what it does, or "free".
function FactionIds.check(id, factions)
	id = tonumber(id)
	if not id or id < 1 or id > FactionIds.MAX or id ~= math.floor(id) then
		return "invalid"
	end
	local faction = getFaction(id, factions)
	if faction then
		return "taken", tostring(faction.name)
	elseif RESERVED[id] then
		return "reserved", RESERVED[id][1], RESERVED[id][2]
	end
	return "free"
end

-- The lowest ID that nobody has and that isn't reserved.
function FactionIds.getFree(factions)
	for id = 1, FactionIds.MAX do
		if FactionIds.check(id, factions) == "free" then
			return id
		end
	end
end
