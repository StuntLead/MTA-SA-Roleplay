-- Slot machines: one player, three reels.

local JACKPOT = 75 -- a win from this many times the bet is told to everyone

local spins = {} -- [game] = { session, bet, symbols, payout }

local totalWeight, highestPay = 0, 0
for _, symbol in ipairs(Casino.SYMBOLS) do
	totalWeight = totalWeight + symbol.weight
	highestPay = math.max(highestPay, symbol.pays)
end

local function getRandomSymbol()
	local number = Bank.random(totalWeight)
	for index, symbol in ipairs(Casino.SYMBOLS) do
		number = number - symbol.weight
		if number <= 0 then
			return index
		end
	end
end

local function finish(game)
	local spin = spins[game]
	spins[game] = nil
	Casino.settle(spin.session, spin.bet, spin.payout, spin.payout >= JACKPOT * spin.bet)
	Bank.reserve(game.id, 0)
	Casino.sendState(game)
end

Casino.addRequest("casino:spin", { slots = true }, function(session, bet)
	local game = session.game
	local isBet = false
	for _, amount in ipairs(Casino.SLOT_BETS) do
		isBet = isBet or amount == bet
	end
	if not isBet or spins[game] or not Casino.takeBet(session, bet, bet * highestPay) then
		return
	end
	local symbols = { getRandomSymbol(), getRandomSymbol(), getRandomSymbol() }
	local payout = bet * Casino.getSlotPay(symbols)
	spins[game] = { session = session, bet = bet, symbols = symbols, payout = payout }
	Casino.schedule(game, Casino.SLOT_SPIN_TIME, finish)
	Casino.sendState(game)
end)

Games.slots = {
	leave = function() end, -- a spin that has started is paid at its end

	getState = function(game)
		local spin = spins[game]
		return spin and { phase = "spin", bet = spin.bet, symbols = spin.symbols, payout = spin.payout } or { phase = "idle" }
	end,

	cancel = function(game)
		if spins[game] then
			finish(game)
		end
	end,
}
