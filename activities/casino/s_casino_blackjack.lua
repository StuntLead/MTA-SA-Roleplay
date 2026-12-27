-- Blackjack: six decks, the dealer stands on 17, a blackjack pays 3 to 2, double on the first two cards, one split.

local DECKS = 6
local SHUFFLE_AT = 78 -- cards left

-- [game] = { phase = "idle", "bet", "deal", "turns", "dealer" or "result", hands, dealer, shoe, turn, reserved, isRevealed }
-- a hand: { session, base = the first bet, bet = all of it, cards, isSplit, isDone, payout, outcome }
local tables = {}
for _, game in ipairs(Casino.games) do
	if game.kind == "blackjack" then
		tables[game] = { phase = "idle", hands = {}, dealer = {}, shoe = {}, reserved = 0 }
	end
end

local ROUND = Casino.ROUND.blackjack

local function shuffle(round)
	round.shoe = {}
	for _ = 1, DECKS do
		for card = 1, 52 do
			table.insert(round.shoe, card)
		end
	end
	for index = #round.shoe, 2, -1 do
		local other = Bank.random(index)
		round.shoe[index], round.shoe[other] = round.shoe[other], round.shoe[index]
	end
end

local function draw(round, cards)
	if #round.shoe == 0 then
		shuffle(round)
	end
	table.insert(cards, table.remove(round.shoe))
end

local function reset(game)
	local round = tables[game]
	round.phase, round.hands, round.dealer, round.turn, round.reserved, round.isRevealed = "idle", {}, {}, nil, 0, false
	Casino.sendState(game)
end

local function isNatural(hand)
	return not hand.isSplit and Casino.isBlackjack(hand.cards)
end

local function finish(game)
	local round = tables[game]
	local dealerTotal = Casino.getHandTotal(round.dealer)
	local isDealerBlackjack = Casino.isBlackjack(round.dealer)
	round.phase = "result"
	for _, hand in ipairs(round.hands) do
		local total = Casino.getHandTotal(hand.cards)
		if total > 21 then
			hand.outcome, hand.payout = "Bust", 0
		elseif isNatural(hand) and not isDealerBlackjack then
			hand.outcome, hand.payout = "Blackjack", math.floor(hand.bet * 2.5)
		elseif isDealerBlackjack and not isNatural(hand) then
			hand.outcome, hand.payout = "Lost", 0
		elseif dealerTotal > 21 or total > dealerTotal then
			hand.outcome, hand.payout = "Won", hand.bet * 2
		elseif total == dealerTotal then
			hand.outcome, hand.payout = "Push", hand.bet
		else
			hand.outcome, hand.payout = "Lost", 0
		end
		Casino.settle(hand.session, hand.bet, hand.payout)
	end
	Bank.reserve(game.id, 0)
	Casino.schedule(game, ROUND.result, reset)
	Casino.sendState(game)
end

local function drawForDealer(game)
	local round = tables[game]
	local isNeeded = false -- not when all hands are already decided
	for _, hand in ipairs(round.hands) do
		isNeeded = isNeeded or (Casino.getHandTotal(hand.cards) <= 21 and not isNatural(hand))
	end
	if isNeeded and Casino.getHandTotal(round.dealer) < 17 then
		draw(round, round.dealer)
		Casino.schedule(game, ROUND.card, drawForDealer)
		Casino.sendState(game)
	else
		finish(game)
	end
end

local function reveal(game)
	local round = tables[game]
	round.phase, round.turn, round.isRevealed = "dealer", nil, true
	Casino.schedule(game, ROUND.card, Casino.isBlackjack(round.dealer) and finish or drawForDealer)
	Casino.sendState(game)
end

local function startNextTurn(game)
	local round = tables[game]
	for index, hand in ipairs(round.hands) do
		if not hand.isDone and (hand.session.hasLeft or Casino.getHandTotal(hand.cards) >= 21) then
			hand.isDone = true
		end
		if not hand.isDone then
			round.turn = index
			Casino.schedule(game, ROUND.turn, function() -- too slow: stand
				hand.isDone = true
				startNextTurn(game)
			end)
			Casino.sendState(game)
			return
		end
	end
	reveal(game)
end

local function startTurns(game)
	local round = tables[game]
	if Casino.isBlackjack(round.dealer) then
		reveal(game)
	else
		round.phase = "turns"
		startNextTurn(game)
	end
end

local function dealCard(game)
	local round = tables[game]
	round.dealt = round.dealt + 1
	local place = (round.dealt - 1) % (#round.hands + 1) + 1
	draw(round, round.hands[place] and round.hands[place].cards or round.dealer)
	Casino.schedule(game, ROUND.card, round.dealt < 2 * (#round.hands + 1) and dealCard or startTurns)
	Casino.sendState(game)
end

local function deal(game)
	local round = tables[game]
	if #round.shoe < SHUFFLE_AT then
		shuffle(round)
	end
	table.sort(round.hands, function(a, b) return a.session.seat < b.session.seat end)
	round.phase, round.dealt = "deal", 0
	dealCard(game)
end

local function checkEveryoneBet(game)
	local round = tables[game]
	if round.phase == "bet" and Casino.hasEveryoneBet(game, round.hands) and game.endsAt - getTickCount() > ROUND.soon then
		Casino.schedule(game, ROUND.soon, deal)
	end
end

Casino.addRequest("casino:deal", { blackjack = true }, function(session, amount)
	local game = session.game
	local round = tables[game]
	if round.phase ~= "idle" and round.phase ~= "bet" then
		Casino.tell(session, "Wait for the next round.")
		return
	end
	for _, hand in ipairs(round.hands) do
		if hand.session.characterID == session.characterID then
			return
		end
	end
	-- A hand can cost four times the bet and then win eight times: five more than what is paid until then
	if not Casino.isWholeNumber(amount, game.limits.min, game.limits.max) or not Casino.takeBet(session, amount, round.reserved + 5 * amount) then
		return
	end
	round.reserved = round.reserved + 5 * amount
	table.insert(round.hands, { session = session, base = amount, bet = amount, cards = {} })
	if round.phase == "idle" then
		round.phase = "bet"
		Casino.schedule(game, ROUND.bet, deal)
	end
	checkEveryoneBet(game)
	Casino.sendState(game)
end)

local function raise(round, hand)
	if not Casino.takeBet(hand.session, hand.base, round.reserved + hand.base, true) then
		return false
	end
	round.reserved = round.reserved + hand.base
	return true
end

local actions = {}

function actions.hit(round, hand)
	draw(round, hand.cards)
	hand.isDone = Casino.getHandTotal(hand.cards) >= 21
	return true
end

function actions.stand(_, hand)
	hand.isDone = true
	return true
end

function actions.double(round, hand)
	if #hand.cards ~= 2 or not raise(round, hand) then
		return false
	end
	hand.bet = hand.bet + hand.base
	draw(round, hand.cards)
	hand.isDone = true
	return true
end

function actions.split(round, hand)
	if not Casino.canSplit(hand) or not raise(round, hand) then
		return false
	end
	local other = { session = hand.session, base = hand.base, bet = hand.base, cards = { table.remove(hand.cards) }, isSplit = true }
	hand.isSplit = true
	table.insert(round.hands, round.turn + 1, other)
	draw(round, hand.cards)
	draw(round, other.cards)
	if Casino.getCard(hand.cards[1]) == 1 then -- split aces get only one card each
		hand.isDone, other.isDone = true, true
	else
		hand.isDone = Casino.getHandTotal(hand.cards) == 21
	end
	return true
end

Casino.addRequest("casino:act", { blackjack = true }, function(session, action)
	local game = session.game
	local round = tables[game]
	local hand = round.phase == "turns" and round.hands[round.turn]
	if not hand or hand.session ~= session or hand.isDone or type(action) ~= "string" or not actions[action] or not actions[action](round, hand) then
		return
	end
	if hand.isDone then
		Casino.schedule(game, ROUND.card, startNextTurn)
		Casino.sendState(game)
	else
		startNextTurn(game) -- the same hand again, with new time
	end
end)

Games.blackjack = {
	leave = function(session) -- the dealer stands for the player
		local game = session.game
		local round = tables[game]
		local hand = round.phase == "turns" and round.hands[round.turn]
		if hand and hand.session == session and not hand.isDone then
			startNextTurn(game)
		end
		checkEveryoneBet(game)
	end,

	getState = function(game)
		local round = tables[game]
		local state = { phase = round.phase, turn = round.turn, hands = {}, dealer = {} }
		for index, card in ipairs(round.dealer) do
			state.dealer[index] = (index ~= 2 or round.isRevealed) and card or 0 -- the second card is a secret
		end
		for index, hand in ipairs(round.hands) do
			state.hands[index] = {
				seat = hand.session.seat, name = hand.session.name, hasLeft = hand.session.hasLeft, bet = hand.bet, base = hand.base,
				cards = hand.cards, isSplit = hand.isSplit, isDone = hand.isDone, payout = hand.payout, outcome = hand.outcome,
			}
		end
		return state
	end,

	cancel = function(game)
		local round = tables[game]
		if round.phase ~= "idle" and round.phase ~= "result" then
			for _, hand in ipairs(round.hands) do
				Casino.refund(hand.session, hand.bet)
			end
		end
		round.phase, round.hands = "idle", {}
	end,
}
