-- The illegal NPCs: Stevie (guns), Hunter (tools for crime) and Rook (drug ingredients). All their settings are here.
-- Times are in seconds, chances in percent. A place for a package is only used outside, on the street.

Dealers = {
	TRUSTED = 5, -- deals until Stevie trusts someone
	DEAL_PAUSE = 60 * 60, -- Hunter and Rook: only one deal per hour makes them trust someone more
	TIP_FACTIONS = { 1 }, -- who hears the anonymous tips on the radio: LSPD
	TIP_DELAY = { 10, 30 },

	-- Stevie
	ORDER_TIME = 15 * 60, -- to pick up the package
	WAIT = 6 * 60 * 60, -- between two packages
	WAIT_TRUSTED = 3 * 60 * 60,
	WAIT_MISSED = 30 * 60, -- after a package that nobody picked up
	BAD_LUCK = 5, -- so many common packages in a row, then the next one is better
	TAKE_DISTANCE = 2,
}

-- skin: only for a new NPC of /makeped. talk: what is said before the first deal, the last answer that has done = true starts it.
-- goods: trust is the number of deals that someone needs before the NPC sells it to them.
Dealers.LIST = {
	stevie = {
		type = "mission.pullman", name = "Steven Pullman", skin = 124,
		talk = {
			{ line = "You lost, friend? There's nothing to see here.", answers = { { "I heard you can get things." }, { "Never mind." , leave = true } } },
			{ line = "People say a lot. You're not wearing a badge, are you?", answers = { { "No. I just need some protection.", done = true }, { "Forget it.", leave = true } } },
		},
		police = "Nice try, officer. I'm just enjoying the weather.",
	},
	hunter = {
		type = "mission.hunter", name = "Hunter", skin = 247, tip = 3,
		talk = {
			{ line = "Never seen you around here. What do you want?", answers = { { "Some gear. No questions.", done = true }, { "Nothing.", leave = true } } },
		},
		police = "I pay my taxes, officer. Have a nice day.",
		greeting = "Back again? Take a look. Cash only.",
		thanks = "You didn't get this from me.",
		goods = {
			{ item = 270, name = "Gloves", price = 10, trust = 0 },
			{ item = 46, name = "Rope", price = 30, trust = 0 },
			{ item = 56, name = "Ski Mask", price = 40, trust = 0 },
			{ item = 219, name = "Thin Body Armor", price = 2500, trust = 5 },
			{ item = 220, name = "Kevlar Body Armor", price = 5000, trust = 10 },
		},
	},
	rook = {
		type = "mission.rook", name = "Rook", skin = 29, tip = 5,
		talk = {
			{ line = "Keep your voice down. Are you here to buy, or to look?", answers = { { "To buy.", done = true }, { "Just looking.", leave = true } } },
		},
		police = "I don't talk to cops.",
		greeting = "Quick, before somebody sees us. What do you need?",
		thanks = "Put it away. And we never met.",
		goods = {
			{ item = 30, name = "Cannabis Sativa", price = 100, trust = 0 },
			{ item = 32, name = "Lysergic Acid", price = 250, trust = 3 },
			{ item = 31, name = "Cocaine Alkaloid", price = 400, trust = 5 },
			{ item = 33, name = "Unprocessed PCP", price = 500, trust = 8 },
		},
	},
}

Dealers.WEAPONS = {
	[8] = "Katana", [22] = "Colt 45", [23] = "Silenced Pistol", [24] = "Desert Eagle", [25] = "Shotgun", [26] = "Sawed-off Shotgun",
	[27] = "Combat Shotgun", [28] = "Uzi", [29] = "MP5", [30] = "AK-47", [31] = "M4A1", [32] = "Tec-9", [34] = "Sniper Rifle",
}

-- The other things that can be in a package. 00000 becomes a random number, a new one every time.
Dealers.GEAR = {
	["gas mask"] = { item = 26, name = "Gas Mask" },
	["flashbang"] = { item = 27, name = "Flashbang" },
	["handcuffs"] = { item = 45, name = "Handcuffs" },
	["rope"] = { item = 46, name = "Rope" },
	["ski mask"] = { item = 56, name = "Ski Mask" },
	["blindfold"] = { item = 66, name = "Blindfold" },
	["radar detector"] = { item = 84, name = "Radar Detector" },
	["thin armor"] = { item = 219, name = "Thin Body Armor" }, -- 49%
	["kevlar armor"] = { item = 220, name = "Kevlar Body Armor" }, -- 74%
	["military armor"] = { item = 221, name = "Military Body Armor" }, -- 100%
	["gloves"] = { item = 270, name = "Gloves" },
	["lspd badge"] = { item = 64, name = "LSPD Badge", value = "[LSPD] Investigator | #00000" },
	["government badge"] = { item = 87, name = "Government Badge", value = "Secret Service" },
}

-- customers: everyone, gang (members of a gang or mafia) or leader (their leaders). say: the word for /p.
-- prizes: one list for every level of Dealers.RARITIES. All chances of a package together are 100.
-- weapon: a number of Dealers.WEAPONS. boxes: boxes of ammo for it. gear: names of Dealers.GEAR, twice for two of them.
Dealers.PACKAGES = {
	{
		say = "street", name = "Street package", price = 1500, tip = 10, customers = "everyone",
		prizes = {
			{
				{ chance = 15, gear = { "gas mask", "flashbang", "flashbang" } },
				{ chance = 15, gear = { "radar detector", "ski mask" } },
				{ chance = 15, weapon = 8, gear = { "handcuffs", "blindfold" } },
			},
			{
				{ chance = 20, weapon = 22, boxes = 2 },
				{ chance = 15, gear = { "thin armor", "ski mask", "gloves" } },
			},
			{
				{ chance = 8, weapon = 23, boxes = 2, gear = { "ski mask" } },
				{ chance = 8, weapon = 24, boxes = 1 },
			},
			{
				{ chance = 3, weapon = 32, boxes = 2, gear = { "thin armor" } },
			},
			{
				{ chance = 1, gear = { "government badge" } },
			},
		},
	},
	{
		say = "gang", name = "Gang package", price = 3000, tip = 25, customers = "gang",
		prizes = {
			{
				{ chance = 14, weapon = 24, boxes = 2, gear = { "ski mask" } },
				{ chance = 14, weapon = 23, boxes = 2, gear = { "gloves" } },
				{ chance = 14, weapon = 22, boxes = 1, gear = { "handcuffs", "blindfold", "rope" } },
			},
			{
				{ chance = 12, weapon = 25, boxes = 2 },
				{ chance = 12, weapon = 26, boxes = 2, gear = { "ski mask" } },
				{ chance = 11, gear = { "thin armor", "gas mask", "flashbang", "flashbang", "flashbang", "radar detector" } },
			},
			{
				{ chance = 7, weapon = 32, boxes = 2 },
				{ chance = 7, weapon = 28, boxes = 2 },
				{ chance = 5, weapon = 23, boxes = 2, gear = { "kevlar armor" } },
			},
			{
				{ chance = 4, weapon = 30, boxes = 2, gear = { "thin armor" } },
			},
		},
	},
	{
		say = "leader", name = "Leader package", price = 6000, tip = 40, customers = "leader",
		prizes = {
			{
				{ chance = 14, weapon = 32, boxes = 3, gear = { "thin armor" } },
				{ chance = 14, weapon = 28, boxes = 3, gear = { "thin armor" } },
				{ chance = 14, weapon = 24, boxes = 2, gear = { "kevlar armor", "gas mask", "flashbang", "flashbang", "flashbang" } },
			},
			{
				{ chance = 18, weapon = 29, boxes = 3, gear = { "gas mask" } },
				{ chance = 17, weapon = 27, boxes = 3, gear = { "ski mask", "handcuffs" } },
			},
			{
				{ chance = 17, weapon = 30, boxes = 3, gear = { "kevlar armor" } },
			},
			{
				{ chance = 2, weapon = 31, boxes = 3, gear = { "military armor" } },
				{ chance = 2, weapon = 34, boxes = 3, gear = { "military armor" } },
			},
			{
				{ chance = 2, gear = { "lspd badge" } },
			},
		},
	},
}

-- The names and colors of the levels, from the most common to the rarest.
Dealers.RARITIES = {
	{ name = "Common", color = { 190, 190, 190 } },
	{ name = "Uncommon", color = { 90, 200, 90 } },
	{ name = "Rare", color = { 80, 150, 255 } },
	{ name = "Jackpot", color = { 255, 194, 14 } },
	{ name = "Legendary", color = { 255, 70, 70 } },
}

-- Where Stevie hides his packages. /steviespot [number] brings a scripter there.
Dealers.SPOTS = {
	{ 2538, -1630, 14 },
	{ 2766, -2182, 11 },
	{ 1764, -1930, 14 },
	{ 338, -1875, 4 },
	{ 397, -1924, 8 },
	{ 886, -966, 37 },
	{ 2426, -1416, 24 },
	{ 2197, -2475, 14 },
	{ 2441, -1013, 54 },
	{ 832.6, -1273.9, 14.5 },
	{ 2447.8, -1975.7, 13 },
	{ 1862, -1862, 14 },
	{ 1339, -1765, 14 },
	{ 2339, -1944, 13 },
	{ 2767, -1192, 69 },
	{ 2544, -1120, 62 },
	{ 1562, -1888, 14 },
	{ 2581, -1491, 24 },
	{ 2296, -1696, 14 },
	{ 1970, -1158, 21 },
	{ 734, -1137, 18 },
	{ 1204.1, -1613.9, 13.3 },
	{ 611.2, -1459.6, 14 },
	{ 911.6, -1235.4, 17.7 },
	{ 1878.3, -2091.1, 13.5 },
	{ 911.1, -1120.3, 24 },
}

function Dealers.getByType(npcType)
	for key, dealer in pairs(Dealers.LIST) do
		if dealer.type == npcType then
			return key, dealer
		end
	end
end
