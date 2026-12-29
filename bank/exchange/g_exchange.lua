--[[
	The Los Santos Stock Exchange (LSX): the companies, the rules, and the places in the building near Pershing Square.

	It belongs to the bank, because the money comes from the bank account: windows, questions to the server and bookings work
	like the ones of the bank. The prices are made by luck and news, see s_market.lua, what players own is in s_trades.lua.
]]

Exchange = {}

Exchange.NAME = "LS Stock Exchange"
Exchange.GOVERNMENT = 3 -- the faction that gets the fees
Exchange.KIND = 20 -- the type of its bookings, see g_bank.lua
Exchange.LIMIT = 100000 -- how much money somebody can put into one company, shares and bets together
Exchange.FEE = 1 -- percent of each trade
Exchange.VIP = 500000 -- what shares and bets have to be worth for the floor of the VIP traders
Exchange.MAX_COUNT = 1000000
Exchange.WEEK = 7 * 24 * 60 * 60

Exchange.SECTORS = {
	{ id = "food", name = "Food and drinks", short = "Food" },
	{ id = "motors", name = "Cars and fuel", short = "Cars" },
	{ id = "style", name = "Weapons and fashion", short = "Style" },
	{ id = "media", name = "Tech and media", short = "Media" },
}

--[[
	id: the short name, don't change it later because the database uses it. base: the first price, and what the price slowly
	comes back to. risk: how much it moves on a normal day, in percent. payout: percent of the price that is paid out each
	week. The wall in the building shows five companies of a sector in each row.
]]
Exchange.BRANDS = {
	{ id = "SPRK", name = "Sprunk", sector = "food", color = { 72, 176, 82 }, base = 48, risk = 9, payout = 1.6 },
	{ id = "ECOL", name = "eCola", sector = "food", color = { 208, 58, 52 }, base = 62, risk = 8, payout = 1.8 },
	{ id = "CLUK", name = "Cluckin' Bell", sector = "food", color = { 226, 168, 42 }, base = 31, risk = 11, payout = 1.4 },
	{ id = "BURG", name = "Burger Shot", sector = "food", color = { 222, 112, 46 }, base = 37, risk = 10, payout = 1.5 },
	{ id = "WSPC", name = "Well Stacked Pizza", sector = "food", color = { 178, 66, 96 }, base = 24, risk = 11, payout = 1.6 },
	{ id = "PFIS", name = "Pfister", sector = "motors", color = { 176, 150, 92 }, base = 310, risk = 9, payout = 1.2 },
	{ id = "GROT", name = "Grotti", sector = "motors", color = { 200, 44, 60 }, base = 420, risk = 11, payout = 1.0 },
	{ id = "MAIB", name = "Maibatsu", sector = "motors", color = { 92, 124, 196 }, base = 96, risk = 10, payout = 1.5 },
	{ id = "XOOM", name = "Xoomer", sector = "motors", color = { 214, 126, 34 }, base = 140, risk = 9, payout = 2.2 },
	{ id = "TRFN", name = "TransFender", sector = "motors", color = { 126, 92, 190 }, base = 58, risk = 13, payout = 1.1 },
	{ id = "AMMU", name = "Ammu-Nation", sector = "style", color = { 160, 70, 60 }, base = 185, risk = 10, payout = 2.0 },
	{ id = "DSAX", name = "Didier Sachs", sector = "style", color = { 150, 154, 170 }, base = 260, risk = 10, payout = 1.2 },
	{ id = "VICT", name = "Victim", sector = "style", color = { 196, 84, 150 }, base = 74, risk = 12, payout = 1.2 },
	{ id = "PROL", name = "ProLaps", sector = "style", color = { 54, 150, 170 }, base = 52, risk = 11, payout = 1.4 },
	{ id = "BNCO", name = "Binco", sector = "style", color = { 128, 146, 72 }, base = 9, risk = 14, payout = 1.0 },
	{ id = "FRUT", name = "Fruit Computers", sector = "media", color = { 110, 182, 60 }, base = 880, risk = 10, payout = 1.0 },
	{ id = "WHIZ", name = "Whiz Wireless", sector = "media", color = { 62, 146, 214 }, base = 118, risk = 12, payout = 1.3 },
	{ id = "WEAZ", name = "Weazel News", sector = "media", color = { 60, 92, 180 }, base = 83, risk = 10, payout = 1.7 },
	{ id = "RALS", name = "Radio Los Santos", sector = "media", color = { 190, 120, 40 }, base = 19, risk = 13, payout = 1.5 },
	{ id = "VINE", name = "Vinewood Studios", sector = "media", color = { 188, 160, 70 }, base = 225, risk = 14, payout = 0.9 },
}

Exchange.INDEX = {} -- [id] = its place in the list
for index, brand in ipairs(Exchange.BRANDS) do
	Exchange.INDEX[brand.id] = index
end

function Exchange.getSector(id)
	for _, sector in ipairs(Exchange.SECTORS) do
		if sector.id == id then
			return sector
		end
	end
end

-- The fee in whole dollars, at least one
function Exchange.getFee(amount)
	return amount > 0 and math.max(1, math.ceil(amount * Exchange.FEE / 100 - 0.0001)) or 0
end

-- What this many shares cost now, and what one gets for them. The exchange never gives away the cents.
function Exchange.getCost(count, price)
	return math.ceil(count * price - 0.0001)
end

function Exchange.getValue(count, price)
	return math.floor(count * price + 0.0001)
end

-- A bet on falling prices: "paid" was put in for this many shares. It wins what the price has lost, and is lost when the price has doubled.
function Exchange.getBetValue(count, paid, price)
	return math.max(0, math.floor(2 * paid - count * price + 0.0001))
end

function Exchange.formatPrice(price)
	local whole = math.floor(price)
	return Bank.format(whole) .. (".%02d"):format(math.min(99, math.floor((price - whole) * 100 + 0.5)))
end

function Exchange.formatChange(change)
	return ("%s%.1f%%"):format(change >= 0.05 and "+" or change <= -0.05 and "-" or "", math.abs(change))
end

---- The building near Pershing Square

Exchange.INTERIOR, Exchange.DIMENSION = 3, 19201
Exchange.ORIGIN = { 1500, -900, 700 } -- all places inside are measured from here: into the building, to the north, height
Exchange.STREET = { 1413.9, -1680.3, 13.65, 270 } -- before the door, with the rotation
Exchange.ENTRY = { 1.4, 0, 1, 270 } -- behind the door
Exchange.BULL = { 1417.6, -1680.3, 13.6 }
Exchange.BELL = { 5.1, 0, 7.75 } -- where it hangs
Exchange.BELL_PLACE = { 3.6, 0, 6.5 } -- where one stands to ring it
Exchange.BELL_WAIT = 90 -- seconds
Exchange.VIP_DOOR = { 7.1, 15.1, 6.2 }
Exchange.BAR = { 12.4, 15.6, 6.2 }

-- Where one can trade: x, y, z, text for the E key, how near one has to be
Exchange.DESKS = {
	{ 36.6, 2.6, 1.3, "Trade with Penny", 2.4, name = "Penny Stockton" },
	{ 36.6, -2.6, 1.3, "Trade with Gordon", 2.4, name = "Gordon Dekker" },
	{ 21, -4.2, 1.3, "Use the trading desk", 2.9 },
	{ 21, 4.2, 1.3, "Use the trading desk", 2.9 },
	{ 29, -4.2, 1.3, "Use the trading desk", 2.9 },
	{ 29, 4.2, 1.3, "Use the trading desk", 2.9 },
	{ 17.1, 14.6, 1.2, "Use the trading desk", 1.8 },
	{ 28.7, 14.6, 1.2, "Use the trading desk", 1.8 },
	{ 23, 16.6, 6.3, "Use the VIP desk", 2 },
	{ 29.2, 16.6, 6.3, "Use the VIP desk", 2 },
	{ 35.4, 16.6, 6.3, "Use the VIP desk", 2 },
}

-- The people who work there: x, y and z are inside the building
Exchange.PEDS = {
	{ name = "Penny Stockton", skin = 148, x = 36.95, y = 2.6, z = 1, rotation = 90 },
	{ name = "Gordon Dekker", skin = 147, x = 36.95, y = -2.6, z = 1, rotation = 90 },
	{ name = "Goldie Banks", skin = 172, x = 12.4, y = 17.5, z = 6.2, rotation = 180 },
}

function Exchange.toWorld(x, y, z)
	return Exchange.ORIGIN[1] + x, Exchange.ORIGIN[2] + y, Exchange.ORIGIN[3] + z
end

function Exchange.toLocal(x, y, z)
	return x - Exchange.ORIGIN[1], y - Exchange.ORIGIN[2], z - Exchange.ORIGIN[3]
end

function Exchange.isInside(element)
	return getElementDimension(element) == Exchange.DIMENSION and getElementInterior(element) == Exchange.INTERIOR
end
