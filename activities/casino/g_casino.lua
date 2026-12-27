-- The casino: slot machines, blackjack, roulette and wheels of fortune in the Four Dragons interior.
-- The tables and machines are part of the game's own interior, this file knows where they stand and what they pay.

Casino = {}

Casino.INTERIOR = 10
Casino.DIMENSION = 8 -- the ID of the property
Casino.BANK_FACTION = 3 -- the Government: gets what players lose, and pays what they win
Casino.BIG_WIN = 25000 -- a win from this amount is told to everyone in the casino

-- number: the highest bet on a single number. It pays 36 times the bet, so it has its own limit.
Casino.LIMITS = {
	normal = { min = 100, max = 5000, number = 500, chips = { 100, 500, 1000, 5000 } },
	high = { min = 5000, max = 50000, number = 5000, chips = { 5000, 10000, 25000, 50000 } },
}

---- Where everything stands (x, y, z, rotation), players are on the -y side

local ROULETTE = {
	{ 1959.398, 1010.117, 992.508, 0 },
	{ 1963.711, 1010.117, 992.508, 0, "high" },
	{ 1959.398, 1025.695, 992.508, 0 },
	{ 1963.711, 1025.695, 992.508, 0 },
}
local BLACKJACK = {
	{ 1960.367, 1015.664, 992.469, 270, "high" },
	{ 1962.344, 1015.664, 992.469, 90, "high" },
	{ 1960.367, 1020.172, 992.469, 270 },
	{ 1962.344, 1020.180, 992.469, 90 },
}
local WHEELS = {
	{ 1938.047, 986.625, 992.883, 270 },
	{ 1940.688, 989.172, 992.883, 180 },
	{ 1943.219, 986.523, 992.883, 90 },
}
local SLOT_BANKS = { -- five machines next to each other
	{ 1940.883, 1006.109, 992.312, 290 }, { 1942.125, 1006.570, 992.312, 110 },
	{ 1939.695, 1014.219, 992.312, 270 }, { 1941.023, 1014.227, 992.312, 90 },
	{ 1939.695, 1021.414, 992.312, 270 }, { 1941.023, 1021.414, 992.312, 90 },
	{ 1940.555, 1029.477, 992.312, 255 }, { 1941.844, 1029.133, 992.312, 75 },
	{ 1967.406, 1006.344, 992.312, 270 }, { 1968.734, 1006.344, 992.312, 90 },
	{ 1967.406, 1014.000, 992.312, 270 }, { 1968.734, 1014.000, 992.312, 90 },
	{ 1967.406, 1021.688, 992.312, 270 }, { 1968.734, 1021.688, 992.312, 90 },
	{ 1967.406, 1029.656, 992.312, 270 }, { 1968.734, 1029.664, 992.312, 90 },
}
local SLOT_SINGLES = {
	{ 1957.445, 987.672, 992.984, 214 }, { 1957.719, 987.195, 992.984, 34 },
	{ 1961.961, 992.203, 992.984, 235 }, { 1962.406, 991.875, 992.984, 55 },
	{ 1964.570, 998.453, 992.984, 259 }, { 1965.102, 998.305, 992.984, 79 },
	{ 1964.547, 1037.281, 992.984, 282 }, { 1965.094, 1037.352, 992.984, 102 },
	{ 1961.922, 1043.359, 992.984, 304 }, { 1962.398, 1043.633, 992.984, 124 },
	{ 1957.320, 1047.977, 992.984, 325 }, { 1957.656, 1048.414, 992.984, 145 },
}

Casino.KINDS = {
	-- front: the middle of the place where players stand, reach: how far from it they can play
	slots = { name = "Slot machine", seats = 1, front = { 0, -0.85 }, reach = 0.8 },
	blackjack = { name = "Blackjack", seats = 5, front = { 0, -1.1 }, reach = 1.7 },
	roulette = { name = "Roulette", seats = 8, front = { -0.5, 0 }, reach = 2.3 },
	wheel = { name = "Wheel of fortune", seats = 10, front = { 0, -1.8 }, reach = 1.9 },
}

function Casino.getOffsetPosition(place, x, y)
	local angle = math.rad(place.rotation)
	return place.x + x * math.cos(angle) - y * math.sin(angle), place.y + x * math.sin(angle) + y * math.cos(angle)
end

Casino.games = {}

local function addGame(kind, place, offset)
	local game = { id = #Casino.games + 1, kind = kind, x = place[1], y = place[2], z = place[3], rotation = place[4], isHigh = place[5] == "high" }
	if offset then
		game.x, game.y = Casino.getOffsetPosition(game, offset, 0)
	end
	game.frontX, game.frontY = Casino.getOffsetPosition(game, unpack(Casino.KINDS[kind].front))
	game.limits = Casino.LIMITS[game.isHigh and "high" or "normal"]
	Casino.games[game.id] = game
end

for _, place in ipairs(ROULETTE) do addGame("roulette", place) end
for _, place in ipairs(BLACKJACK) do addGame("blackjack", place) end
for _, place in ipairs(WHEELS) do addGame("wheel", place) end
for _, place in ipairs(SLOT_BANKS) do
	for machine = -2, 2 do
		addGame("slots", place, machine * 0.86)
	end
end
for _, place in ipairs(SLOT_SINGLES) do addGame("slots", place) end

function Casino.isInside(player)
	return getElementInterior(player) == Casino.INTERIOR and getElementDimension(player) == Casino.DIMENSION
end

function Casino.getDistance(player, game)
	local x, y = getElementPosition(player)
	return getDistanceBetweenPoints2D(x, y, game.frontX, game.frontY)
end

---- Slot machines

Casino.SLOT_BETS = { 50, 100, 250, 500, 1000 }
Casino.SLOT_SPIN_TIME = 2600

-- weight: how often it is on a reel, out of 40. pays: what three of them give, times the bet.
-- Two cherries give 2 times the bet and one cherry gives the bet back. All together, 94.5% of the bets goes back to the players.
Casino.SYMBOLS = {
	{ name = "Cherry", weight = 9, pays = 5 },
	{ name = "Lemon", weight = 9, pays = 6 },
	{ name = "Plum", weight = 8, pays = 8 },
	{ name = "Bell", weight = 6, pays = 15 },
	{ name = "Bar", weight = 4, pays = 30 },
	{ name = "Seven", weight = 3, pays = 75 },
	{ name = "Diamond", weight = 1, pays = 200 },
}
Casino.CHERRY = 1
Casino.CHERRIES_PAY = { 1, 2 }

function Casino.getSlotPay(symbols)
	local first = symbols[1]
	if first == symbols[2] and first == symbols[3] then
		return Casino.SYMBOLS[first].pays
	end
	local cherries = 0
	for _, symbol in ipairs(symbols) do
		cherries = cherries + (symbol == Casino.CHERRY and 1 or 0)
	end
	return Casino.CHERRIES_PAY[cherries] or 0
end

---- Roulette and the wheel of fortune: bets on spots, then one result for the whole table

Casino.ROULETTE_ORDER = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }

Casino.RED = {}
for _, number in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do
	Casino.RED[number] = true
end

-- The parts of the real wheel, clockwise, seen from the front. The first one is at the top when the wheel isn't turned.
Casino.WHEEL_PARTS = {
	1, 2, 1, 3, 1, 2, 1, 3, 1, 2, 1, 4, 1, 5, 1, 3, 1, 2, 1, 3, 2, 1, 2, 1, 2, 6, 1,
	2, 1, 3, 1, 2, 1, 4, 3, 2, 1, 5, 1, 2, 3, 1, 2, 1, 4, 2, 1, 3, 1, 2, 1, 4, 2, 6,
}
Casino.WHEEL_COLORS = {
	{ name = "Teal", pays = 2, color = { 72, 126, 134 } },
	{ name = "Gold", pays = 3, color = { 172, 140, 40 } },
	{ name = "Blue", pays = 6, color = { 52, 74, 164 } },
	{ name = "Green", pays = 12, color = { 98, 134, 78 } },
	{ name = "Red", pays = 22, color = { 166, 52, 48 }, isNumber = true },
	{ name = "Jackpot", pays = 25, color = { 30, 78, 42 }, isNumber = true },
}
for index, color in ipairs(Casino.WHEEL_COLORS) do
	color.parts = 0
	for _, part in ipairs(Casino.WHEEL_PARTS) do
		color.parts = color.parts + (part == index and 1 or 0)
	end
end
Casino.WHEEL_NUMBER_LIMIT = 1000 -- the highest bet on red and jackpot

-- [kind][spot] = { pays = times the bet, wins = { [result] = true }, isNumber = has the lower limit }
Casino.SPOTS = { roulette = {}, wheel = {} }

local function addSpot(kind, key, pays, isWin, isNumber)
	local spot = { pays = pays, wins = {}, isNumber = isNumber or false }
	for _, result in ipairs(Casino.RESULTS[kind]) do
		if isWin(result) then
			spot.wins[result] = true
		end
	end
	Casino.SPOTS[kind][key] = spot
end

Casino.RESULTS = { roulette = {}, wheel = {} }
for number = 0, 36 do
	table.insert(Casino.RESULTS.roulette, number)
end
for part in ipairs(Casino.WHEEL_PARTS) do
	table.insert(Casino.RESULTS.wheel, part)
end

for number = 0, 36 do
	addSpot("roulette", "n" .. number, 36, function(result) return result == number end, true)
end
for index = 1, 3 do
	addSpot("roulette", "dozen" .. index, 3, function(result) return result > 12 * (index - 1) and result <= 12 * index end)
	addSpot("roulette", "column" .. index, 3, function(result) return result > 0 and (result - 1) % 3 == index - 1 end)
end
addSpot("roulette", "red", 2, function(result) return Casino.RED[result] == true end)
addSpot("roulette", "black", 2, function(result) return result > 0 and not Casino.RED[result] end)
addSpot("roulette", "even", 2, function(result) return result > 0 and result % 2 == 0 end)
addSpot("roulette", "odd", 2, function(result) return result % 2 == 1 end)
addSpot("roulette", "low", 2, function(result) return result >= 1 and result <= 18 end)
addSpot("roulette", "high", 2, function(result) return result >= 19 end)
for index, color in ipairs(Casino.WHEEL_COLORS) do
	addSpot("wheel", "color" .. index, color.pays, function(result) return Casino.WHEEL_PARTS[result] == index end, color.isNumber)
end

function Casino.getSpotLimit(game, spot)
	if not spot.isNumber then
		return game.limits.max
	end
	return game.kind == "wheel" and Casino.WHEEL_NUMBER_LIMIT or game.limits.number
end

function Casino.getPayout(kind, bets, result)
	local payout = 0
	for key, amount in pairs(bets) do
		local spot = Casino.SPOTS[kind][key]
		if spot.wins[result] then
			payout = payout + amount * spot.pays
		end
	end
	return payout
end

Casino.ROUND = {
	-- all in ms. bet: from the first bet, soon: when everyone at the table has bet
	roulette = { bet = 25000, soon = 2500, spin = 8000, result = 5000 },
	wheel = { bet = 20000, soon = 2500, spin = 9000, result = 5000 },
	blackjack = { bet = 15000, soon = 1500, turn = 20000, card = 900, result = 6000 },
}

---- Blackjack: a card is a number from 1 to 52, 0 is a card that is face down

function Casino.getCard(card)
	return (card - 1) % 13 + 1, math.floor((card - 1) / 13) + 1 -- rank (1 = ace), suit
end

function Casino.getCardValue(card)
	return math.min((Casino.getCard(card)), 10)
end

-- Returns the total, and if an ace counts for 11 in it
function Casino.getHandTotal(cards)
	local total, hasAce = 0, false
	for _, card in ipairs(cards) do
		if card > 0 then
			local value = Casino.getCardValue(card)
			total = total + value
			hasAce = hasAce or value == 1
		end
	end
	if hasAce and total <= 11 then
		return total + 10, true
	end
	return total, false
end

function Casino.isBlackjack(cards)
	return #cards == 2 and Casino.getHandTotal(cards) == 21
end

function Casino.canSplit(hand)
	return not hand.isSplit and #hand.cards == 2 and Casino.getCardValue(hand.cards[1]) == Casino.getCardValue(hand.cards[2])
end
