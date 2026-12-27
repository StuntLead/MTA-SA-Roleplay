-- The screen of the blackjack tables.

local CARD_W, CARD_H = 144, 208 -- in the picture
local FLY_TIME = 380
local SHOE_X, SHOE_Y = 1600, 210
local SEAT_LIFT = { 0, 44, 60, 44, 0 } -- the seats stand in a curve

local amount = 0
local dealtAt = {} -- [card] = tick when it was dealt

local function drawCard(key, card, x, y, height)
	local width = height * CARD_W / CARD_H
	local progress = math.min(1, (getTickCount() - (dealtAt[key] or 0)) / FLY_TIME)
	if progress < 1 then
		local rest = (1 - progress) ^ 2
		x, y = x + (SHOE_X - x) * rest, y + (SHOE_Y - y) * rest
	end
	if card == 0 or progress < 0.5 then
		UI.imagePart("cards", x, y, width, height, 0, 4 * CARD_H, CARD_W, CARD_H)
	else
		local rank, suit = Casino.getCard(card)
		UI.imagePart("cards", x, y, width, height, (rank - 1) * CARD_W, (suit - 1) * CARD_H, CARD_W, CARD_H)
	end
end

local function drawCards(key, cards, centerX, y, height, step)
	local x = centerX - (height * CARD_W / CARD_H + (#cards - 1) * step) / 2
	for index, card in ipairs(cards) do
		drawCard(key .. index, card, x + (index - 1) * step, y, height)
	end
end

local function getTotalText(cards)
	local total, isSoft = Casino.getHandTotal(cards)
	return isSoft and total < 21 and (total - 10) .. " / " .. total or tostring(total)
end

-- A name for each hand that stays the same during a round
local function getHandKeys(state)
	local keys, count = {}, {}
	for index, hand in ipairs(state.hands) do
		count[hand.name] = (count[hand.name] or 0) + 1
		keys[index] = hand.name .. count[hand.name] .. ":"
	end
	return keys, count
end

local function getMyHand()
	for _, hand in ipairs(Play.state.hands) do
		if hand.seat == Play.seat and not hand.hasLeft then
			return hand
		end
	end
end

local function canBet()
	return (Play.state.phase == "idle" or Play.state.phase == "bet") and not getMyHand()
end

local function bet()
	if canBet() and amount >= Play.game.limits.min then
		triggerServerEvent("casino:deal", resourceRoot, amount)
	end
end

local function act(action)
	triggerServerEvent("casino:act", resourceRoot, action)
end

local function drawBadge(text, centerX, y, color)
	UI.rect(centerX - 44, y, 88, 30, tocolor(0, 0, 0, 190))
	UI.text(text, centerX - 44, y, 88, 30, 15, color or UI.WHITE, "center")
end

local function drawSeat(seat, centerX, y)
	local state = Play.state
	local hands = {}
	local keys = getHandKeys(state)
	for index, hand in ipairs(state.hands) do
		if hand.seat == seat then
			table.insert(hands, { hand = hand, key = keys[index], isTurn = state.phase == "turns" and state.turn == index })
		end
	end
	local name = hands[1] and hands[1].hand.name or state.players[seat]
	local isMe = seat == Play.seat
	UI.rect(centerX - 140, y, 280, 250, tocolor(0, 0, 0, isMe and 60 or 30))
	UI.frame(centerX - 140, y, 280, 250, isMe and UI.GOLD or tocolor(255, 255, 255, 40))
	UI.text(name or "Free place", centerX - 130, y + 256, 260, 30, 15, isMe and UI.GOLD or name and UI.WHITE or tocolor(255, 255, 255, 80), "center")
	for place, entry in ipairs(hands) do
		local hand = entry.hand
		local isSplit = #hands > 1
		local handX = isSplit and centerX + (place * 2 - 3) * 68 or centerX
		local height = isSplit and 116 or 150
		local space = (isSplit and 128 or 260) - height * CARD_W / CARD_H
		if entry.isTurn then
			UI.frame(handX - (isSplit and 68 or 138), y + 4, isSplit and 136 or 276, 242, UI.WHITE, 4)
		end
		drawCards(entry.key, hand.cards, handX, y + 14, height, math.min(isSplit and 30 or 46, space / math.max(1, #hand.cards - 1)))
		if #hand.cards > 0 then
			drawBadge(getTotalText(hand.cards), handX, y + 14 + height - 18)
		end
		UI.chip(hand.bet, handX, y + 212, 56)
		if hand.outcome then
			local color = hand.payout > hand.bet and UI.GREEN or hand.payout == hand.bet and UI.WHITE or tocolor(255, 130, 120)
			UI.rect(handX - 66, y + 60, 132, 44, tocolor(0, 0, 0, 215))
			UI.text(hand.outcome, handX - 66, y + 60, 132, 44, 17, color, "center")
		end
	end
end

local function getStatus()
	local state = Play.state
	local seconds = math.ceil(math.max(0, Play.ends - getTickCount()) / 1000)
	if state.phase == "bet" then
		return ("The cards are dealt in %d seconds"):format(seconds), UI.WHITE
	elseif state.phase == "turns" and state.hands[state.turn] then
		local hand = state.hands[state.turn]
		if hand.seat == Play.seat and not hand.hasLeft then
			return ("Your turn: %d seconds"):format(seconds), UI.GOLD
		end
		return hand.name .. "'s turn", UI.WHITE
	elseif state.phase == "dealer" then
		return "The dealer's turn", UI.WHITE
	elseif state.phase == "result" then
		local stake, payout = 0, 0
		for _, hand in ipairs(state.hands) do
			if hand.seat == Play.seat and not hand.hasLeft then
				stake, payout = stake + hand.bet, payout + hand.payout
			end
		end
		if payout > stake then
			return "You win $" .. UI.money(payout - stake), UI.GREEN
		elseif stake > 0 then
			return payout == stake and "You get your bet back" or "You lose $" .. UI.money(stake - payout), UI.WHITE
		end
		return "The round is over", UI.WHITE
	elseif state.phase == "deal" then
		return "Dealing the cards", UI.WHITE
	end
	return "Place your bet, the first bet starts the round", UI.GREY
end

local function setAmount(value)
	amount = value
	UI.sound("chip")
end

Screens.blackjack = {
	onOpen = function()
		amount, dealtAt = Play.game.limits.min, {}
	end,

	onState = function(old, state, isNew)
		local before = dealtAt
		dealtAt = {}
		local hasNewCard = false
		local function check(key, cards)
			for index in ipairs(cards) do
				dealtAt[key .. index] = before[key .. index] or (isNew and 0 or getTickCount())
				hasNewCard = hasNewCard or not before[key .. index]
			end
		end
		check("dealer", state.dealer)
		local keys = getHandKeys(state)
		for index, hand in ipairs(state.hands) do
			check(keys[index], hand.cards)
		end
		if hasNewCard and not isNew then
			UI.sound("card")
		end
		if state.phase == "result" and old.phase ~= "result" then
			local mine = getMyHand()
			if mine and mine.payout > mine.bet then
				UI.sound("win")
			end
		elseif #state.hands > #old.hands then
			UI.sound("chip")
		end
	end,

	onKey = function(key)
		if key == "space" or key == "enter" then
			bet()
		end
	end,

	draw = function()
		UI.dim(120)
		local state, limits = Play.state, Play.game.limits
		local x, y = 160, 80
		UI.panel(x, y, 1600, 910)
		UI.header(x, y, 1600)

		UI.imagePart("cards", SHOE_X, SHOE_Y - 10, 104, 150, 0, 4 * CARD_H, CARD_W, CARD_H)
		UI.imagePart("cards", SHOE_X + 6, SHOE_Y - 16, 104, 150, 0, 4 * CARD_H, CARD_W, CARD_H)
		if #state.dealer > 0 then
			drawCards("dealer", state.dealer, 960, y + 76, 170, 76)
			drawBadge(getTotalText(state.dealer), 960, y + 232)
		end
		UI.text("Blackjack pays 3 to 2     -     The dealer stands on 17", 460, y + 276, 1000, 36, 16, tocolor(255, 206, 90, 170), "center")
		local status, color = getStatus()
		UI.text(status, 460, y + 314, 1000, 44, 22, color, "center")
		if state.phase == "bet" then
			UI.timeBar(710, y + 362, 500, Casino.ROUND.blackjack.bet)
		elseif state.phase == "turns" then
			UI.timeBar(710, y + 362, 500, Casino.ROUND.blackjack.turn)
		end
		for seat = 1, Casino.KINDS.blackjack.seats do
			drawSeat(seat, 960 + (seat - 3) * 304, y + 384 + SEAT_LIFT[seat])
		end

		local buttonY = y + 804
		local hand = state.phase == "turns" and state.hands[state.turn]
		if hand and hand.seat == Play.seat and not hand.hasLeft then
			local isFirst = not hand.isDone and #hand.cards == 2
			local canRaise = exports.global:hasMoney(localPlayer, hand.base)
			UI.button("Hit", 564, buttonY, 180, 70, not hand.isDone, function() act("hit") end, { 34, 130, 70 })
			UI.button("Stand", 768, buttonY, 180, 70, not hand.isDone, function() act("stand") end, { 180, 40, 48 })
			UI.button("Double", 972, buttonY, 180, 70, isFirst and canRaise, function() act("double") end)
			UI.button("Split", 1176, buttonY, 180, 70, isFirst and canRaise and Casino.canSplit(hand), function() act("split") end)
		elseif canBet() then
			UI.chips(limits.chips, nil, 470, buttonY - 4, function(value)
				setAmount(math.min(limits.max, amount == limits.min and value or amount + value))
			end)
			UI.button("Bet $" .. UI.money(amount), 850, buttonY, 260, 70, true, bet, { 34, 130, 70 })
			UI.button("Lowest", 1130, buttonY, 150, 70, amount > limits.min, function() setAmount(limits.min) end)
			UI.button("Highest", 1300, buttonY, 150, 70, amount < limits.max, function() setAmount(limits.max) end)
		end
	end,
}
