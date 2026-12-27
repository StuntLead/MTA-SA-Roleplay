-- Who plays where. Each game has its own file, this one has the seats and everything that the games share.

Games = {} -- [kind] = { leave(session), getState(game), cancel(game) }, filled by the file of each game

local CHECK_INTERVAL = 2000
local REQUEST_INTERVAL = 100 -- ms between two requests of a player
local IDLE_TIME = 4 * 60 * 1000 -- without a bet, then the seat is free for someone else
local LOG_ACTION = 25

local ANIMATIONS = { slots = "Slot_Plyr", blackjack = "cards_loop", roulette = "Roulette_loop", wheel = "cards_loop" }

local sessions = {} -- [player] = { player, characterID, name, game, seat, rounds, bets, wins, openBets, lastBet }
local seats = {} -- [game] = { [seat] = session }
local lastRequest = {} -- [player] = tick
for _, game in ipairs(Casino.games) do
	seats[game] = {}
end

---- Shared by the games

function Casino.tell(session, text)
	if not session.hasLeft and isElement(session.player) then
		triggerClientEvent(session.player, "casino:message", resourceRoot, text)
	end
end

function Casino.sendState(game)
	local state = Games[game.kind].getState(game)
	state.left = math.max(0, (game.endsAt or 0) - getTickCount())
	state.players = {}
	for seat, session in pairs(seats[game]) do
		state.players[seat] = session.name
	end
	for seat, session in pairs(seats[game]) do
		triggerClientEvent(session.player, "casino:state", resourceRoot, game.id, seat, state)
	end
end

-- Each game has one timer, a new one replaces it.
function Casino.schedule(game, time, callback)
	if isTimer(game.timer) then
		killTimer(game.timer)
	end
	game.endsAt = getTickCount() + time
	game.timer = setTimer(function() -- not as an argument of the timer: MTA would give the callback a copy of the table
		callback(game)
	end, time, 1)
end

function Casino.hasEveryoneBet(game, bets)
	local hasBet = {}
	for _, bet in ipairs(bets) do
		hasBet[bet.session.characterID] = true
	end
	for _, session in pairs(seats[game]) do
		if not hasBet[session.characterID] then
			return false
		end
	end
	return true
end

function Casino.isWholeNumber(amount, lowest, highest)
	return type(amount) == "number" and amount >= lowest and amount <= highest and amount % 1 == 0
end

-- highestPayout: the most that the whole table can win with this bet, isRunning: for a hand that is already being played
function Casino.takeBet(session, amount, highestPayout, isRunning)
	local gameID = session.game.id
	local previous = Bank.getReserved(gameID)
	if not Bank.isOpen and not isRunning then
		Casino.tell(session, "The casino is closed at the moment.")
	elseif not exports.global:hasMoney(session.player, amount) then
		Casino.tell(session, "You don't have enough cash.")
	elseif not Bank.reserve(gameID, highestPayout, amount, isRunning) then
		Casino.tell(session, "The bank of the casino can't cover this bet at the moment.")
	elseif not Bank.takeBet(session.player, amount) then
		Bank.reserve(gameID, previous, 0, true)
		Casino.tell(session, "You don't have enough cash.")
	else
		session.bets = session.bets + amount
		session.openBets = session.openBets + amount
		session.lastBet = getTickCount()
		return true
	end
	return false
end

local function logSession(session)
	if session.rounds > 0 then
		local source = "ch" .. session.characterID
		exports.logs:dbLog(source, LOG_ACTION, source, ("CASINO %s #%d: %d ROUNDS, BETS $%d, WON $%d"):format(
			session.game.kind:upper(), session.game.id, session.rounds, session.bets, session.wins))
	end
end

local function announce(session, payout)
	local text = ("* The lights flash at the %s: %s wins $%s!"):format(
		Casino.KINDS[session.game.kind].name:lower(), session.name, exports.global:formatMoney(payout))
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 and Casino.isInside(player) then
			outputChatBox(text, player, 255, 194, 14)
		end
	end
end

-- The end of a bet. The money goes to the character that made it, also when the player has left.
function Casino.settle(session, stake, payout, isBigWin)
	Bank.pay(session.player, session.characterID, payout)
	session.wins = session.wins + payout
	session.openBets = session.openBets - stake
	session.rounds = session.rounds + 1
	if payout - stake >= Casino.BIG_WIN or isBigWin then
		announce(session, payout)
		local source = "ch" .. session.characterID
		exports.logs:dbLog(source, LOG_ACTION, source, ("CASINO BIG WIN %s #%d: BET $%d, WON $%d"):format(
			session.game.kind:upper(), session.game.id, stake, payout))
	end
	if session.hasLeft and session.openBets == 0 then
		logSession(session)
	end
end

function Casino.refund(session, stake)
	Bank.pay(session.player, session.characterID, stake, true)
	session.bets = session.bets - stake
	session.openBets = session.openBets - stake
end

---- Seats

local function isAllowed(player, game)
	if getElementData(player, "loggedin") ~= 1 or isPedDead(player) or isPedInVehicle(player) or not Casino.isInside(player) then
		return false
	end
	local _, _, z = getElementPosition(player)
	return math.abs(z - game.z) < 3 and Casino.getDistance(player, game) <= Casino.KINDS[game.kind].reach + 1
end

local function face(player, game)
	local angle = game.rotation -- in front of a machine or a wheel
	if game.kind == "roulette" or game.kind == "blackjack" then
		local x, y = getElementPosition(player)
		angle = -math.deg(math.atan2(game.x - x, game.y - y))
	end
	setElementRotation(player, 0, 0, angle % 360, "default", true)
end

local function leave(player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	seats[session.game][session.seat] = nil
	session.hasLeft = true
	Games[session.game.kind].leave(session)
	if session.openBets == 0 then
		logSession(session)
	end
	setPedAnimation(player)
	triggerClientEvent(player, "casino:left", resourceRoot)
	Casino.sendState(session.game)
end

local function isTooFast(player)
	local tick = getTickCount()
	if lastRequest[player] and tick - lastRequest[player] < REQUEST_INTERVAL then
		return true
	end
	lastRequest[player] = tick
	return false
end

addEvent("casino:join", true)
addEventHandler("casino:join", resourceRoot, function(gameID)
	local player, game = client, Casino.games[gameID]
	if not player or not game or sessions[player] or isTooFast(player) or not isAllowed(player, game) then
		return
	end
	if getElementData(player, "restrain") == 1 then
		outputChatBox("You can't play with your hands tied.", player, 255, 0, 0)
		return
	end
	if not Bank.isOpen then
		outputChatBox("The casino is closed at the moment.", player, 255, 0, 0)
		return
	end
	local seat = 1
	while seats[game][seat] do
		seat = seat + 1
	end
	if seat > Casino.KINDS[game.kind].seats or (game.kind == "slots" and Games.slots.getState(game).phase ~= "idle") then
		outputChatBox(game.kind == "slots" and "Someone is already playing on this machine." or "There is no free place at this table.", player, 255, 0, 0)
		return
	end
	local session = {
		player = player, characterID = getElementData(player, "dbid"), name = exports.global:getPlayerName(player), game = game, seat = seat,
		rounds = 0, bets = 0, wins = 0, openBets = 0, lastBet = getTickCount(),
	}
	sessions[player] = session
	seats[game][seat] = session
	face(player, game)
	setPedAnimation(player, "CASINO", ANIMATIONS[game.kind], -1, true, false, false, false)
	Casino.sendState(game)
end)

addEvent("casino:leave", true)
addEventHandler("casino:leave", resourceRoot, function()
	if client then
		leave(client)
	end
end)

-- An event that only counts for a player who sits at this kind of game
function Casino.addRequest(name, kinds, callback)
	addEvent(name, true)
	addEventHandler(name, resourceRoot, function(...)
		local session = client and sessions[client]
		if session and kinds[session.game.kind] and not isTooFast(client) and session.characterID == getElementData(client, "dbid")
				and isAllowed(client, session.game) then
			callback(session, ...)
		end
	end)
end

setTimer(function()
	local tick, leaving = getTickCount(), {}
	for player, session in pairs(sessions) do
		local isIdle = session.openBets == 0 and tick - session.lastBet > IDLE_TIME
		if isIdle or session.characterID ~= getElementData(player, "dbid") or not isAllowed(player, session.game) then
			table.insert(leaving, player)
		end
	end
	for _, player in ipairs(leaving) do
		leave(player)
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	leave(source)
	lastRequest[source] = nil
end)

addEvent("accounts:characters:change", true)
addEventHandler("accounts:characters:change", root, function()
	if client and client == source then
		leave(client)
	end
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, game in ipairs(Casino.games) do
		Games[game.kind].cancel(game)
	end
	for player, session in pairs(sessions) do
		logSession(session)
		setPedAnimation(player)
	end
	Bank.flush()
end)
