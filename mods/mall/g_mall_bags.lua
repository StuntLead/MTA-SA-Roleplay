--[[
	The bags of the seven boutiques, and what the rooms look like: colors of the logo on the wall and on the packaging.
	The logos themselves are the pictures in mall/pictures. The models have no color, a look gives them one.

	A bag: price in $ as in real life (checked in December 2026), space = the extra kg one can carry with it, main = the
	texture that gets the main color, scale = how big a crocodile pattern is on it. wear says where a bag hangs: at the
	left hand, at the left shoulder or on the back, then metres to the right, forward and up. grip is the part of the bag
	that is there. size: width and height in metres.
	A look: name, main color, color of the leather parts, metal, and for the canvas of Louis Vuitton the color of the
	pattern.
]]

local GOLD, SILVER = { 217, 171, 82 }, { 207, 211, 216 }

Mall.BAGS = {
	{
		key = "keepall", store = 11, name = "Louis Vuitton Keepall 50", kind = "travel bag", price = 2710, space = 6,
		model = "bag_louis_vuitton", main = "vm_bag_canvas", scale = 1, wear = { "hand", -0.075, 0, 0 }, size = { 0.61, 0.44 }, grip = { 0, 0, 0.417 },
		looks = {
			{ "Monogram", { 79, 51, 31 }, { 207, 154, 104 }, GOLD, pattern = { 173, 134, 80 } },
			{ "Eclipse", { 35, 35, 38 }, { 27, 27, 30 }, SILVER, pattern = { 102, 103, 108 } },
			{ "Azur", { 236, 228, 210 }, { 214, 168, 119 }, GOLD, pattern = { 143, 163, 184 } },
			{ "Cherry", { 140, 26, 37 }, { 93, 17, 25 }, GOLD, pattern = { 201, 114, 106 } },
		},
	},
	{
		key = "jackie", store = 12, name = "Gucci Jackie 1961", kind = "shoulder bag", price = 3050, space = 1,
		model = "bag_gucci", main = "vm_bag_grain", scale = 0.5, wear = { "shoulder", -0.005, -0.045, 0.055 }, size = { 0.34, 0.49 }, grip = { 0, 0, 0.479 },
		looks = {
			{ "Black", { 29, 29, 31 }, { 29, 29, 31 }, GOLD },
			{ "Rosso", { 165, 24, 42 }, { 165, 24, 42 }, GOLD },
			{ "Emerald", { 18, 90, 64 }, { 18, 90, 64 }, GOLD },
			{ "Camel", { 185, 130, 80 }, { 138, 86, 48 }, GOLD },
		},
	},
	{
		key = "flap", store = 13, name = "Chanel Classic Flap", kind = "shoulder bag", price = 11700, space = 1,
		model = "bag_chanel", main = "vm_bag_quilt", scale = 0.25, wear = { "shoulder", -0.015, -0.045, 0.055 }, size = { 0.29, 0.47 }, grip = { 0, 0, 0.465 },
		looks = {
			{ "Black", { 28, 28, 31 }, { 28, 28, 31 }, GOLD },
			{ "Beige", { 214, 189, 152 }, { 214, 189, 152 }, GOLD },
			{ "White", { 244, 241, 234 }, { 244, 241, 234 }, SILVER },
			{ "Pink", { 238, 176, 191 }, { 238, 176, 191 }, GOLD },
			{ "Burgundy", { 95, 21, 38 }, { 95, 21, 38 }, GOLD },
		},
	},
	{
		key = "birkin", store = 14, name = "Hermès Birkin 30", kind = "handbag", price = 14900, space = 2,
		model = "bag_hermes", main = "vm_bag_grain", scale = 0.5, wear = { "hand", -0.05, 0, 0 }, size = { 0.35, 0.37 }, grip = { 0, 0, 0.361 },
		looks = {
			{ "Gold", { 184, 115, 60 }, { 184, 115, 60 }, GOLD },
			{ "Noir", { 29, 28, 29 }, { 29, 28, 29 }, SILVER },
			{ "Orange", { 226, 104, 28 }, { 226, 104, 28 }, GOLD },
			{ "Etoupe", { 139, 124, 108 }, { 139, 124, 108 }, SILVER },
			{ "Rouge", { 165, 31, 43 }, { 165, 31, 43 }, GOLD },
		},
	},
	{
		key = "backpack", store = 1, name = "Prada Re-Nylon Backpack", kind = "backpack", price = 2650, space = 7,
		model = "bag_prada", main = "vm_bag_nylon", scale = 0.9, wear = { "back", 0, -0.085, 0.02 }, size = { 0.32, 0.41 }, grip = { 0, 0.074, 0.319 },
		looks = {
			{ "Nero", { 38, 38, 42 }, { 27, 27, 29 }, SILVER },
			{ "Baltic blue", { 39, 56, 92 }, { 27, 39, 64 }, SILVER },
			{ "Sage", { 125, 143, 115 }, { 92, 107, 84 }, SILVER },
			{ "Cameo", { 211, 185, 154 }, { 169, 138, 102 }, SILVER },
		},
	},
	{
		key = "tote", store = 2, name = "Kate Spade Tote", kind = "tote bag", price = 348, space = 3,
		model = "bag_kate_spade", main = "vm_bag_grain", scale = 0.5, wear = { "hand", -0.045, 0, 0 }, size = { 0.38, 0.5 }, grip = { 0, 0, 0.502 },
		looks = {
			{ "Black", { 33, 33, 36 }, { 23, 23, 26 }, GOLD },
			{ "Hot pink", { 222, 63, 123 }, { 179, 42, 94 }, GOLD },
			{ "Green", { 31, 143, 92 }, { 21, 107, 68 }, GOLD },
			{ "Parchment", { 239, 228, 210 }, { 185, 138, 94 }, GOLD },
			{ "Cherry red", { 194, 32, 47 }, { 143, 20, 32 }, GOLD },
		},
	},
	{
		key = "loulou", store = 10, name = "Saint Laurent Loulou", kind = "shoulder bag", price = 3100, space = 2,
		model = "bag_ysl", main = "vm_bag_chevron", scale = 0.4, wear = { "shoulder", -0.03, -0.045, 0.055 }, size = { 0.35, 0.54 }, grip = { 0, 0, 0.489 },
		looks = {
			{ "Noir", { 28, 28, 30 }, { 28, 28, 30 }, GOLD },
			{ "So Black", { 25, 25, 27 }, { 25, 25, 27 }, { 60, 60, 64 } },
			{ "Blanc vintage", { 236, 229, 214 }, { 236, 229, 214 }, GOLD },
			{ "Dark beige", { 185, 154, 118 }, { 185, 154, 118 }, GOLD },
			{ "Rouge Merlot", { 100, 19, 31 }, { 100, 19, 31 }, GOLD },
		},
	},
}

-- Only for limited editions, on every bag. isCrocodile = with its scales.
Mall.LIMITED_OFFSET = 100
Mall.LIMITED_LOOKS = {
	{ "Himalaya crocodile", { 233, 228, 218 }, { 196, 186, 172 }, SILVER, isCrocodile = true },
	{ "Black crocodile", { 38, 38, 41 }, { 27, 27, 29 }, GOLD, isCrocodile = true },
	{ "Emerald crocodile", { 15, 98, 70 }, { 10, 66, 47 }, GOLD, isCrocodile = true },
	{ "Ruby crocodile", { 156, 20, 42 }, { 104, 12, 28 }, GOLD, isCrocodile = true },
	{ "Sapphire crocodile", { 30, 68, 152 }, { 19, 43, 98 }, SILVER, isCrocodile = true },
	{ "All gold", { 224, 176, 72 }, { 198, 148, 52 }, { 247, 219, 146 } },
	{ "All silver", { 200, 204, 210 }, { 168, 173, 180 }, { 238, 240, 243 } },
	{ "Rose gold", { 226, 164, 146 }, { 200, 134, 116 }, { 240, 196, 178 } },
}

--[[
	By store. wall and pack: background and ink of a logo without a background of its own. strip: the part of the logo that
	is on the small boxes (left, top, right, bottom from 0 to 1). mark: the part that is on the bag, in the color of its
	metal. isMarkDark: on metal, so it's darker.
	stage: where a bag is shown to a customer, on the counter.
]]
Mall.BOUTIQUES = {
	[1] = {
		wall = { { 185, 214, 192 }, { 22, 22, 22 } }, pack = { { 250, 247, 239 }, { 22, 22, 22 } },
		seller = { "Bianca Moretti", 150, 1111.631, -1533.128, 15.796, 339.8 }, stage = { 1111.338, -1531.955, 15.836 },
		lamps = { { 1115.7, -1528.19, 18.16 }, { 1110.77, -1526.37, 18.16 }, { 1111.54, -1531.89, 18.16 } },
	},
	[2] = {
		wall = { { 243, 166, 189 }, { 22, 22, 22 } }, pack = { { 31, 143, 92 }, { 255, 255, 255 } }, strip = { 0, 0.33, 1, 0.8 },
		seller = { "Daisy Collins", 211, 1144.924, -1533.046, 15.796, 20.2 }, stage = { 1143.94, -1532.342, 15.836 },
		lamps = { { 1145.62, -1526.49, 18.14 }, { 1140.68, -1528.31, 18.14 }, { 1144.81, -1531.93, 18.14 } },
	},
	[10] = {
		wall = { { 18, 18, 20 }, { 236, 238, 241 } }, pack = { { 17, 17, 19 }, { 236, 238, 241 } }, mark = { 0.278, 0.047, 0.716, 0.95 },
		seller = { "Juliette Moreau", 12, 1169.473, -1507.639, 15.796, 68.7 }, stage = { 1168.294, -1507.909, 15.836 },
		lamps = { { 1164.56, -1503.46, 18.16 }, { 1162.65, -1508.36, 18.16 }, { 1168.21, -1507.7, 18.16 } },
	},
	[11] = {
		wall = { { 90, 55, 31 }, { 230, 189, 112 } }, pack = { { 217, 130, 43 }, { 28, 42, 72 } }, mark = { 0, 0, 1, 0.8 },
		seller = { "Antoine Delacroix", 147, 1085.402, -1532.012, 22.745, 311.3 }, stage = { 1085.704, -1530.842, 22.785 },
		lamps = { { 1095.12, -1530.06, 25.1 }, { 1088.91, -1523, 25.1 }, { 1086.95, -1530.98, 25.1 } },
	},
	[12] = {
		wall = { { 18, 53, 40 }, { 226, 180, 90 } }, pack = { { 18, 60, 44 }, { 226, 180, 90 } },
		seller = { "Lorenzo Ricci", 187, 1170.516, -1531.979, 22.745, 48.7 }, stage = { 1169.316, -1531.83, 22.785 },
		lamps = { { 1167.07, -1522.95, 25.1 }, { 1160.86, -1530.01, 25.1 }, { 1169.01, -1530.91, 25.1 } },
	},
	[13] = {
		wall = { { 15, 15, 17 }, { 247, 245, 240 } }, pack = { { 21, 21, 23 }, { 247, 245, 240 } }, strip = { 0, 0.76, 1, 1 }, mark = { 0.18, 0, 0.82, 0.72 }, isMarkDark = true,
		seller = { "Camille Laurent", 141, 1178.31, -1434.97, 22.745, 90 }, stage = { 1177.31, -1435.65, 22.785 },
		lamps = { { 1169.77, -1430.03, 25.09 }, { 1169.77, -1439.42, 25.09 }, { 1176.48, -1434.72, 25.09 } },
	},
	[14] = {
		wall = { { 243, 232, 210 }, { 138, 61, 18 } }, pack = { { 232, 112, 31 }, { 94, 44, 12 } }, strip = { 0, 0.43, 1, 0.8 }, mark = { 0, 0.47, 1, 1 },
		seller = { "Henri Dubois", 17, 1079.09, -1451.24, 22.745, 270 }, stage = { 1080.09, -1450.56, 22.785 },
		lamps = { { 1087.63, -1456.16, 25.09 }, { 1087.63, -1446.77, 25.09 }, { 1080.92, -1451.47, 25.09 } },
	},
}

Mall.DOLLARS_PER_GC = 50
Mall.MIN_BAG_PRICE, Mall.MAX_BAG_PRICE = 100, 10000000
Mall.MAX_PIECES = 100 -- of a limited edition
Mall.MAX_EDITIONS = 6 -- of one bag on sale at the same time
Mall.EDITION_NAME_LENGTH = 24
Mall.MAX_BAGS = 30 -- one character can own
Mall.SELL_DISTANCE = 10 -- metres between two players who trade

for number, bag in ipairs(Mall.BAGS) do
	bag.number = number
	Mall.BOUTIQUES[bag.store].bag = number
end

-- What is for sale: prices by number of the bag, and the limited editions one can still buy { id, bag, look, name, price,
-- amount, sold }
function Mall.getCatalog()
	return getElementData(resourceRoot, "mall:bags") or { prices = {}, editions = {} }
end

function Mall.getEdition(id)
	for _, edition in ipairs(Mall.getCatalog().editions) do
		if edition.id == id then
			return edition
		end
	end
end

function Mall.getBagPrice(number)
	return Mall.getCatalog().prices[number] or Mall.BAGS[number].price
end

function Mall.getPriceInGC(price)
	return math.max(1, math.ceil(price / Mall.DOLLARS_PER_GC))
end

-- look: the number of one of the bag's own looks, or LIMITED_OFFSET + the number of a limited one
function Mall.getLook(number, look)
	if look > Mall.LIMITED_OFFSET then
		return Mall.LIMITED_LOOKS[look - Mall.LIMITED_OFFSET]
	end
	return Mall.BAGS[number].looks[look]
end

-- "Hermès Birkin 30, Orange" or "Hermès Birkin 30, Winter 07/25"
function Mall.getBagTitle(bag)
	if bag.edition then
		return ("%s, %s %02d/%02d"):format(Mall.BAGS[bag.bag].name, bag.edition, bag.piece, bag.amount)
	end
	return Mall.BAGS[bag.bag].name .. ", " .. Mall.getLook(bag.bag, bag.look)[1]
end

-- Somebody of the mall's faction who works there right now: after /duty with a package of that faction
function Mall.isStaffOnDuty(player)
	local faction = Mall.getFaction()
	return faction > 0 and exports.factions:getCurrentFactionDuty(player) == faction
end
