-- Betting on spots, the same for roulette and the wheel of fortune.

Bets = {}

local SEAT_COLORS = {
	{ 255, 206, 90 }, { 90, 190, 255 }, { 255, 130, 170 }, { 150, 230, 110 }, { 200, 150, 255 },
	{ 255, 160, 80 }, { 110, 230, 210 }, { 230, 230, 230 }, { 240, 110, 100 }, { 170, 190, 120 },
}

local spots, last = {}, {} -- [spot] = amount: chosen but not placed yet, and the bets of the round before
local chip

local function getTotal(bets)
	local total = 0
	for _, amount in pairs(bets) do
		total = total + amount
	end
	return total
end

local function tell(text)
	Play.message, Play.messageTick = text, getTickCount()
end

function Bets.open()
	spots, last, chip = {}, {}, Play.game.limits.chips[1]
end

function Bets.getMine()
	for _, bet in ipairs(Play.state.bets) do
		if bet.seat == Play.seat then
			return bet
		end
	end
end

function Bets.canBet()
	return (Play.state.phase == "idle" or Play.state.phase == "bet") and not Bets.getMine()
end

local function add(key)
	local game = Play.game
	local limit = Casino.getSpotLimit(game, Casino.SPOTS[game.kind][key])
	if not Bets.canBet() then
		return
	elseif (spots[key] or 0) + chip > limit then
		tell("The highest bet here is $" .. UI.money(limit) .. ".")
	elseif getTotal(spots) + chip > game.limits.max then
		tell("You can bet $" .. UI.money(game.limits.max) .. " in a round.")
	else
		spots[key] = (spots[key] or 0) + chip
		UI.sound("chip")
	end
end

local function remove(key)
	if spots[key] then
		local rest = spots[key] - chip
		spots[key] = rest >= Play.game.limits.min and rest or nil
		UI.sound("chip")
	end
end

local function place()
	if Bets.canBet() and next(spots) then
		triggerServerEvent("casino:bet", resourceRoot, spots)
	end
end

function Bets.onState()
	local mine = Bets.getMine()
	if mine and mine.spots ~= last and Play.state.phase == "bet" then -- the server has taken the bet
		last, spots = mine.spots, {}
	end
end

function Bets.onKey(key)
	if key == "space" or key == "enter" then
		place()
	end
end

-- A place on the table that can be clicked
function Bets.area(key, x, y, w, h)
	UI.area(x, y, w, h, function() add(key) end, function() remove(key) end)
end

function Bets.drawChips(key, x, y, size)
	local mine = Bets.getMine()
	local place = 0
	for _, bet in ipairs(Play.state.bets) do
		if bet ~= mine and bet.spots[key] then
			local color = SEAT_COLORS[bet.seat] or { 150, 150, 150 }
			UI.image("chip", x - size * 0.75 + place * 9, y + size * 0.1, size * 0.6, size * 0.6, 0, tocolor(unpack(color)))
			place = place + 1
		end
	end
	local amount = mine and mine.spots[key] or not mine and spots[key]
	if amount then
		UI.chip(amount, x, y, size, mine and 255 or 215)
	end
end

function Bets.drawControls(x, y)
	local canBet = Bets.canBet()
	local total = getTotal(spots)
	UI.chips(Play.game.limits.chips, chip, x, y, function(value)
		chip = value
		UI.sound("chip")
	end)
	UI.button(total > 0 and "Bet $" .. UI.money(total) or "Bet", x + 372, y + 8, 200, 64, canBet and total > 0, place, { 34, 130, 70 })
	UI.button("Clear", x + 584, y + 8, 110, 64, canBet and total > 0, function() spots = {} end)
	UI.button("Same again", x + 706, y + 8, 170, 64, canBet and total == 0 and next(last) ~= nil, function()
		for key, amount in pairs(last) do
			spots[key] = amount
		end
		UI.sound("chip")
	end)
end

-- Who has bet how much, and what they get
function Bets.drawPlayers(x, y, w, columns)
	for index, bet in ipairs(Play.state.bets) do
		local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
		local cellX, cellY, cellW = x + column * w / columns, y + line * 32, w / columns - 16
		local color = bet.seat == Play.seat and UI.WHITE or UI.GREY
		UI.image("chip", cellX, cellY + 5, 22, 22, 0, tocolor(unpack(SEAT_COLORS[bet.seat] or { 150, 150, 150 })))
		UI.text(bet.name, cellX + 30, cellY, cellW - 180, 32, 14, color)
		if bet.payout and Play.state.phase == "result" then
			UI.text(bet.payout > 0 and "gets $" .. UI.money(bet.payout) or "no win", cellX + cellW - 170, cellY, 170, 32, 14, bet.payout > 0 and UI.GREEN or UI.GREY, "right")
		else
			UI.text("$" .. UI.money(bet.total), cellX + cellW - 170, cellY, 170, 32, 14, color, "right")
		end
	end
end

-- The line that says what happens now
function Bets.getStatus(resultText, spinText)
	local phase = Play.state.phase
	if phase == "bet" then
		return ("%s in %d seconds"):format(spinText, math.ceil(math.max(0, Play.ends - getTickCount()) / 1000)), UI.WHITE
	elseif phase == "spin" then
		return "No more bets", UI.WHITE
	elseif phase == "result" then
		local mine = Bets.getMine()
		if mine and mine.payout > 0 then
			return resultText .. "  -  you get $" .. UI.money(mine.payout), UI.GREEN
		end
		return resultText .. (mine and "  -  no win this time" or ""), UI.WHITE
	end
	return "Place your bets, the first bet starts the round", UI.GREY
end
