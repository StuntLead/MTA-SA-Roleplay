--[[
	The Bank of Los Santos: the settings that the server and the clients share.

	An account is the ID of a character, or the negative ID of a faction.
]]

Bank = {}

Bank.NAME = "Bank of Los Santos"
Bank.FACTION = 17 -- gets the fees and what the cards cost
Bank.MIN_HOURS = 12 -- how long somebody must have played before they can send money
Bank.MAX_AMOUNT = 1000000000
Bank.DAYS = 28 -- how long bookings are kept
Bank.REQUEST_DAYS = 7 -- how long somebody can answer a request

Bank.CARD_ITEM = 150 -- the value is "number;character;kind"
Bank.ATM_MODEL = 2942
Bank.ATM_FEE = 2
Bank.LIMIT_HOURS = 5 -- the limit of a card is for this time
Bank.COPY_PRICE = 50 -- for a new card of the same kind
Bank.WEALTH = 5000000 -- with this much on the account the black card is free, with less it is lost
Bank.BLACK = 3
Bank.CARDS = {
	{ name = "Normal", limit = 10000, price = 50 },
	{ name = "Gold", limit = 50000, price = 5000 },
	{ name = "Black", limit = 0, price = 0 }, -- 0: no limit
}

Bank.REPEATS = { { 0, "Only once" }, { 1, "Every day" }, { 7, "Every week" }, { 14, "Every 2 weeks" }, { 28, "Every 4 weeks" } }

---- Savings, deposit boxes and loans

Bank.WEEK = 7 * 24 * 60 * 60

Bank.SAVINGS = 4 -- how many goals somebody can save for
Bank.SAVINGS_LIMIT = 250000 -- only this much of each goal earns interest
Bank.SAVINGS_RATE, Bank.SAVINGS_RATE_BLACK = 0.5, 0.75 -- percent for each real day, the second one with a black card
Bank.GOAL_LENGTH = 24

Bank.BOX_WEEKS = 12 -- how long somebody can pay in advance
Bank.BOXES = {
	{ name = "Small", weight = 10, price = 750 },
	{ name = "Medium", weight = 25, price = 2000 },
	{ name = "Large", weight = 60, price = 5000 },
}

Bank.SCORE_MIN, Bank.SCORE_MAX = 300, 850
Bank.MAX_LOANS = 3 -- open at the same time, and only one of each kind
Bank.PROMISE_DAYS = 7 -- how long the bank waits until somebody has bought the car or the house
Bank.WARNING_DAYS = 3 -- after a missed payment the bank waits this long, warns again, and waits this long once more
Bank.WARNINGS = 2
Bank.FORGET_DAYS = 60 -- after this time late payments and things that were taken back don't lower the score any more

--[[
	score: what is needed. from, to: the highest loan with this score, and with the best one. rate: percent of interest for
	each week with a middle score. share: how much of the price the bank pays. value: what a thing is worth for the bank when
	it is taken back. Without a share the money is paid out.
]]
Bank.LOANS = {
	{ id = "car", name = "Car", score = 480, from = 20000, to = 1500000, rate = 1, share = 0.8, value = 0.6, weeks = { 4, 8, 12 } },
	{ id = "house", name = "House", score = 520, from = 40000, to = 5000000, rate = 0.6, share = 0.85, value = 0.66, weeks = { 8, 16, 24 } },
	{ id = "business", name = "Business", score = 520, from = 40000, to = 3000000, rate = 0.8, share = 0.75, value = 0.66, weeks = { 8, 12, 16 } },
	{ id = "cash", name = "Cash", score = 560, from = 2000, to = 150000, rate = 2, weeks = { 2, 4, 8 } },
}

function Bank.getLoanKind(id)
	for _, kind in ipairs(Bank.LOANS) do
		if kind.id == id then
			return kind
		end
	end
end

-- The highest loan of a kind with this score, 0 if the score is too low
function Bank.getLoanLimit(kind, score)
	if score < kind.score then
		return 0
	end
	local progress = (score - kind.score) / (Bank.SCORE_MAX - kind.score)
	return math.floor((kind.from + (kind.to - kind.from) * progress ^ 1.5) / 1000) * 1000
end

-- What a loan costs: percent of interest for each week, the whole sum to pay back, and the payment for each week
function Bank.getLoanTerms(kind, score, amount, weeks)
	local rate = math.floor(kind.rate * (1.6 - (score - 500) / 350) * 100 + 0.5) / 100
	rate = math.max(rate, 0.2)
	local total = math.floor(amount * (1 + rate * weeks / 100) + 0.5)
	return rate, total, math.ceil(total / weeks)
end

---- The building in Rodeo

Bank.INTERIOR, Bank.DIMENSION = 3, 19200
Bank.ORIGIN = { 1500, -1200, 700 } -- all places inside are measured from here: into the building, to the north, height
Bank.STREET = { 555.35, -1506.2, 15.3, 90 } -- before the door, with the rotation
Bank.ENTRY = { 1.3, 0, 1, 270 } -- behind the door
Bank.VAULT_AREA = { 30.2, 36.6, 3.2, 14.2 } -- where the deposit boxes are
Bank.DESK = { 27.3, -9.8, 1 } -- of the security room
Bank.BAR = { 12.3, 14.2, 1 }
Bank.DRINKS = { { 63, "Whiskey" }, { 83, "Coffee" }, { 15, "Water" } } -- items for the guests of the lounge
Bank.DRINK_MINUTES = 5

-- x, y, z: where one stands to open it. stays: it doesn't close by itself.
Bank.DOORS = {
	lounge = { x = 7.6, y = 9.15, z = 1, text = "Private lounge" },
	staff = { x = 22.2, y = -7.3, z = 1, text = "Security room" },
	grille = { x = 36.6, y = 8.7, z = 1, text = "The gold of the bank" },
	vault = { x = 28.6, y = 11.5, z = 1, text = "Vault door", stays = true },
}

function Bank.toWorld(x, y, z)
	return Bank.ORIGIN[1] + x, Bank.ORIGIN[2] + y, Bank.ORIGIN[3] + z
end

function Bank.toLocal(x, y, z)
	return x - Bank.ORIGIN[1], y - Bank.ORIGIN[2], z - Bank.ORIGIN[3]
end

function Bank.isInside(element)
	return getElementDimension(element) == Bank.DIMENSION and getElementInterior(element) == Bank.INTERIOR
end

function Bank.isInVault(element)
	if not Bank.isInside(element) then
		return false
	end
	local x, y = Bank.toLocal(getElementPosition(element))
	local area = Bank.VAULT_AREA
	return x >= area[1] and x <= area[2] and y >= area[3] and y <= area[4]
end

-- The people of the bank. "page" is what their window shows first, "text" is for the E key.
Bank.PEDS = {
	{ name = "Jonathan Smith", skin = 290, x = 17.5, y = 1.15, rotation = 90, page = "home", text = "Go to the counter", reach = 2.1 },
	{ name = "Maxime Du Trieux", skin = 113, x = 17.5, y = -1.15, rotation = 90, page = "cards", text = "Ask for a card", reach = 2.1 },
	{ name = "Evelyn Hart", skin = 150, x = 4.5, y = -13.72, rotation = 0, page = "loans", text = "Talk about a loan", reach = 2.4 },
	{ name = "Walter Briggs", skin = 71, x = 24.6, y = 4.85, rotation = 0, page = "vault", text = "Deposit boxes", reach = 2.2 },
	{ name = "Victoria Sterling", skin = 141, x = 2.15, y = 11.2, rotation = 270, page = "home", text = "Private banking", reach = 2.4 },
	{ name = "Oscar Lane", skin = 171, x = 14.5, y = 13.2, rotation = 90 },
}
for _, ped in ipairs(Bank.PEDS) do
	ped.x, ped.y, ped.z = Bank.toWorld(ped.x, ped.y, 1)
	ped.interior, ped.dimension = Bank.INTERIOR, Bank.DIMENSION
end

--[[
	The types of the table wiretransfers:
	0 withdraw, 1 deposit, 2 transfer from a person, 3 transfer from a faction, 4 withdraw from a faction, 5 deposit to a
	faction, 6 wage, state benefits and rent, 7 other things of the payday, 8 budget of a faction, 9 fuel, 10 repair,
	11 taxes, 12 interest, 13 sales, 14 insurance, 15 supplies, 16 impound, 17 savings, 18 loans, 19 deposit box, 20 stock
	exchange
]]
local CATEGORIES = {
	[0] = "Cash", [1] = "Cash", [2] = "Transfers", [3] = "Transfers", [4] = "Cash", [5] = "Cash", [6] = "Wages", [7] = "Payday", [8] = "Budget", [9] = "Fuel",
	[10] = "Repairs", [11] = "Taxes", [12] = "Interest", [13] = "Sales", [14] = "Insurance", [15] = "Supplies", [16] = "Impound",
	[17] = "Savings", [18] = "Loans", [19] = "Deposit box", [20] = "Stock exchange",
}

-- isOut: whether the money leaves the account. hasPartner: whether somebody is known at the other side.
function Bank.getCategory(kind, isOut, hasPartner)
	if kind == 6 and isOut then
		return "Rent and wages"
	elseif kind == 2 and isOut and not hasPartner then
		return "Shopping"
	end
	return CATEGORIES[kind] or "Other"
end

function Bank.format(amount)
	local text = ("%.0f"):format(math.abs(tonumber(amount) or 0))
	local count
	repeat
		text, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return ((tonumber(amount) or 0) < 0 and "-$" or "$") .. text
end

-- The amount as a whole number from 1 to the maximum, or nothing
function Bank.checkAmount(amount)
	amount = tonumber(amount)
	if amount and amount >= 1 and amount <= Bank.MAX_AMOUNT and amount == math.floor(amount) then
		return amount
	end
end
