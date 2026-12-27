-- Roulette and the wheels of fortune: everyone bets, then one result counts for the whole table.

local HISTORY = 12

local rounds = {} -- [game] = { phase = "idle", "bet", "spin" or "result", bets = { { session, spots, total, payout } }, result, history }
for _, game in ipairs(Casino.games) do
	if Casino.SPOTS[game.kind] then
		rounds[game] = { phase = "idle", bets = {}, history = {} }
	end
end

local function getHighestPayout(game, bets)
	local highest = 0
	for _, result in ipairs(Casino.RESULTS[game.kind]) do
		local sum = 0
		for _, bet in ipairs(bets) do
			sum = sum + Casino.getPayout(game.kind, bet.spots, result)
		end
		highest = math.max(highest, sum)
	end
	return highest
end

local function reset(game)
	local round = rounds[game]
	round.phase, round.bets, round.result = "idle", {}, nil
	Casino.sendState(game)
end

local function payWinners(game)
	local round = rounds[game]
	round.phase = "result"
	for _, bet in ipairs(round.bets) do
		bet.payout = Casino.getPayout(game.kind, bet.spots, round.result)
		Casino.settle(bet.session, bet.total, bet.payout)
	end
	Bank.reserve(game.id, 0)
	table.insert(round.history, 1, round.result)
	round.history[HISTORY + 1] = nil
end

local function showResult(game)
	payWinners(game)
	Casino.schedule(game, Casino.ROUND[game.kind].result, reset)
	Casino.sendState(game)
end

local function spin(game)
	local round = rounds[game]
	local results = Casino.RESULTS[game.kind]
	round.phase = "spin"
	round.result = results[Bank.random(#results)]
	Casino.schedule(game, Casino.ROUND[game.kind].spin, showResult)
	Casino.sendState(game)
	if game.kind == "wheel" then -- everyone in the casino can watch it turn
		for _, player in ipairs(getElementsByType("player")) do
			if Casino.isInside(player) then
				triggerClientEvent(player, "casino:wheel", resourceRoot, game.id, round.result)
			end
		end
	end
end

local function checkEveryoneBet(game)
	local round = rounds[game]
	local soon = Casino.ROUND[game.kind].soon
	if round.phase == "bet" and Casino.hasEveryoneBet(game, round.bets) and game.endsAt - getTickCount() > soon then
		Casino.schedule(game, soon, spin)
	end
end

Casino.addRequest("casino:bet", { roulette = true, wheel = true }, function(session, spots)
	local game = session.game
	local round = rounds[game]
	if round.phase ~= "idle" and round.phase ~= "bet" then
		Casino.tell(session, "Wait for the next round.")
		return
	end
	for _, bet in ipairs(round.bets) do
		if bet.session.characterID == session.characterID then
			Casino.tell(session, "You already bet in this round.")
			return
		end
	end
	if type(spots) ~= "table" then
		return
	end
	local bet = { session = session, spots = {}, total = 0 }
	for key, amount in pairs(spots) do
		local spot = Casino.SPOTS[game.kind][key]
		if not spot or not Casino.isWholeNumber(amount, game.limits.min, Casino.getSpotLimit(game, spot)) then
			return
		end
		bet.spots[key] = amount
		bet.total = bet.total + amount
	end
	if bet.total < game.limits.min or bet.total > game.limits.max then
		return
	end
	table.insert(round.bets, bet)
	if not Casino.takeBet(session, bet.total, getHighestPayout(game, round.bets)) then
		table.remove(round.bets)
		return
	end
	if round.phase == "idle" then
		round.phase = "bet"
		Casino.schedule(game, Casino.ROUND[game.kind].bet, spin)
	end
	checkEveryoneBet(game)
	Casino.sendState(game)
end)

local game = {
	leave = function(session) -- the bet stays on the table
		checkEveryoneBet(session.game)
	end,

	getState = function(game)
		local round = rounds[game]
		local state = { phase = round.phase, result = round.result, history = round.history, bets = {} }
		for index, bet in ipairs(round.bets) do
			state.bets[index] = {
				seat = not bet.session.hasLeft and bet.session.seat or 0, name = bet.session.name,
				spots = bet.spots, total = bet.total, payout = bet.payout,
			}
		end
		return state
	end,

	cancel = function(game)
		local round = rounds[game]
		if round.phase == "spin" then
			payWinners(game)
		elseif round.phase == "bet" then
			for _, bet in ipairs(round.bets) do
				Casino.refund(bet.session, bet.total)
			end
		end
		round.phase, round.bets = "idle", {}
	end,
}
Games.roulette, Games.wheel = game, game
