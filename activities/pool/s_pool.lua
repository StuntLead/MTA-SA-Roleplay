--[[
	The games on the pool tables: who plays, whose turn it is, the bets, and how every shot ends.

	A table with a game has an element "pooltable". Its data "pool:state" is what the players near it see.
]]

local CHECK_INTERVAL = 1000
local START_DELAY = 3000
local END_DELAY = 9000 -- the result stays on the table for so long
local PAUSE = 500 -- after the balls lie still

local games = {} -- [key of the table] = game
local playing = {} -- [player] = game

local function getName(player)
	return (getPlayerName(player):gsub("_", " "))
end

local function money(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function tell(player, text, isError)
	if isElement(player) then
		outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
	end
end

local function tellAll(game, text)
	for _, entry in ipairs(game.players) do
		tell(entry.player, text)
	end
end

local function canPlay(player)
	return isElement(player) and getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player)
		and getElementData(player, "restrain") ~= 1
end

local function isAt(player, place, distance)
	if getElementInterior(player) ~= place.interior or getElementDimension(player) ~= place.dimension then
		return false
	end
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, place.x, place.y, place.z + 1) <= distance
end

---- Teams and turns

local function getTeam(game, team)
	local members = {}
	for _, entry in ipairs(game.players) do
		if entry.team == team then
			table.insert(members, entry)
		end
	end
	return members
end

-- Whose turn it is
local function getShooter(game)
	if game.phase ~= "playing" or game.winner then
		return nil
	end
	local members = getTeam(game, game.team)
	return members[(game.turns[game.team] - 1) % math.max(1, #members) + 1]
end

local function send(game)
	local players = {}
	local shooter = getShooter(game)
	for _, entry in ipairs(game.players) do
		table.insert(players, { player = entry.player, name = entry.name, team = entry.team, isShooter = entry == shooter })
	end
	setElementData(game.element, "pool:state", {
		key = game.key, place = game.place, kind = game.kind, size = game.size, bet = game.bet, phase = game.phase,
		players = players, team = game.team, groups = { game.groups[1] or false, game.groups[2] or false },
		balls = Pool.pack(game.balls), hasBallInHand = game.hasBallInHand, isBreak = game.isBreak,
		number = game.number, shot = game.shot, message = game.message, isBad = game.isBad, winner = game.winner,
	})
end

---- Money

local function pay(entry, amount)
	if isElement(entry.player) and getElementData(entry.player, "loggedin") == 1 and getElementData(entry.player, "dbid") == entry.character then
		exports.global:giveMoney(entry.player, amount)
	else
		exports.mysql:query_free("UPDATE characters SET money = money + " .. math.floor(amount) .. " WHERE id = " .. tonumber(entry.character))
	end
end

-- The money of everyone goes to the winners who are still there
local function payWinners(game)
	if game.pot <= 0 then
		return
	end
	local winners = getTeam(game, game.winner)
	local share = math.floor(game.pot / math.max(1, #winners))
	game.pot = 0
	for _, entry in ipairs(winners) do
		pay(entry, share)
		tell(entry.player, "You won " .. money(share) .. ".")
		exports.logs:dbLog(entry.player, 25, entry.player, "Won " .. share .. " with a game of pool")
	end
end

---- The end of a game

local function close(game)
	if games[game.key] ~= game then
		return
	end
	games[game.key] = nil
	for _, entry in ipairs(game.players) do
		if playing[entry.player] == game then
			playing[entry.player] = nil
		end
	end
	if isTimer(game.timer) then
		killTimer(game.timer)
	end
	destroyElement(game.element)
end

local function finish(game, team, reason)
	if game.winner then
		return
	end
	game.winner = team
	local names = {}
	for _, entry in ipairs(getTeam(game, team)) do
		table.insert(names, entry.name)
	end
	game.message, game.isBad = (reason and reason .. " " or "") .. table.concat(names, " and ") .. (#names > 1 and " win!" or " wins!"), false
	if isTimer(game.timer) then
		killTimer(game.timer)
	end
	-- nobody gets the money before the balls have stopped
	game.timer = setTimer(function()
		game.phase = "over"
		payWinners(game)
		send(game)
		game.timer = setTimer(close, END_DELAY, 1, game)
	end, math.max(50, game.busyUntil - getTickCount()), 1)
	send(game)
end

---- Joining and leaving

local function leave(player, reason)
	local game = playing[player]
	if not game then
		return
	end
	playing[player] = nil
	local index, entry
	for i, other in ipairs(game.players) do
		if other.player == player then
			index, entry = i, other
		end
	end
	if not entry or game.winner then
		return -- they can go, the winners are known
	end
	local wasShooter = getShooter(game) == entry
	table.remove(game.players, index)
	if #game.players == 0 or game.kind == "practice" then
		close(game)
		return
	end
	if game.phase == "waiting" then
		if isTimer(game.timer) then
			killTimer(game.timer)
		end
		game.message = entry.name .. " has left."
		send(game)
		return
	end
	tellAll(game, "Pool: " .. entry.name .. " " .. (reason or "has left the game") .. ".")
	if #getTeam(game, entry.team) == 0 then
		finish(game, 3 - entry.team, entry.name .. " " .. (reason or "has left the game") .. ".")
		return
	end
	if wasShooter then
		game.deadline = math.max(getTickCount(), game.busyUntil) + (Pool.SHOT_TIME + 3) * 1000
	end
	game.message, game.isBad = entry.name .. " " .. (reason or "has left the game") .. ".", true
	send(game)
end

local function nextTurn(game)
	game.turns[game.team] = game.turns[game.team] + 1
	game.team = 3 - game.team
end

local function rack(game)
	game.balls = Pool.unpack(Pool.pack(Pool.rack(game.kind, math.random)))
	game.hasBallInHand, game.isBreak, game.groups = true, true, {}
	game.shot = nil
	game.number = game.number + 2 -- not one more, so nobody waits for a shot
end

local function start(game)
	local fee = Hall.isInside(game.players[1].player) and Hall.POOL_PRICE or 0
	local host = game.players[1]
	for _, entry in ipairs(game.players) do
		local amount = game.bet + (entry == host and fee or 0)
		if not canPlay(entry.player) or not exports.global:hasMoney(entry.player, amount) then
			tellAll(game, "Pool: " .. entry.name .. " doesn't have the " .. money(amount) .. " for this game.")
			leave(entry.player)
			return false
		end
	end
	for _, entry in ipairs(game.players) do
		if game.bet > 0 and exports.global:takeMoney(entry.player, game.bet) then
			game.pot = game.pot + game.bet
		end
	end
	if fee > 0 and exports.global:takeMoney(host.player, fee) then
		Hall.earn(fee)
	end
	game.phase = "playing"
	game.team = game.kind == "practice" and 1 or math.random(2)
	rack(game)
	game.busyUntil = getTickCount()
	game.deadline = getTickCount() + (Pool.SHOT_TIME + 3) * 1000
	game.message, game.isBad = getShooter(game).name .. " starts.", false
	send(game)
	return true
end

local function join(game, player, team)
	table.insert(game.players, { player = player, name = getName(player), character = getElementData(player, "dbid"), team = team, timeouts = 0, away = 0 })
	playing[player] = game
	if game.kind == "practice" then
		start(game)
	elseif #game.players == game.size * 2 then
		game.message = "The game starts in a moment..."
		game.timer = setTimer(start, START_DELAY, 1, game)
		send(game)
	else
		game.message = "Waiting for " .. (game.size * 2 - #game.players) .. " more."
		send(game)
	end
end

local function isNumber(value)
	return type(value) == "number" and value == value and math.abs(value) < 1e8
end

-- The table that a player stands at, as their game sees it
local function readPlace(player, sent)
	if type(sent) ~= "table" or not (isNumber(sent.x) and isNumber(sent.y) and isNumber(sent.z) and isNumber(sent.rotation)) or not Pool.TABLES[sent.model] then
		return nil
	end
	local place = { x = sent.x, y = sent.y, z = sent.z, rotation = sent.rotation, model = sent.model,
		interior = getElementInterior(player), dimension = getElementDimension(player) }
	return isAt(player, place, Pool.REACH + 1.5) and place or nil
end

addEvent("pool:open", true)
addEventHandler("pool:open", resourceRoot, function(sentPlace, kind, size, bet)
	local place = canPlay(client) and not playing[client] and readPlace(client, sentPlace)
	if not place or not Pool.KINDS[kind] or not isNumber(bet) then
		return
	end
	local key = Pool.getKey(place)
	if games[key] then
		tell(client, "Somebody else was faster, this table is taken.", true)
		return
	end
	local isMatch = Pool.KINDS[kind].isMatch
	bet = isMatch and math.max(0, math.min(Pool.MAX_BET, math.floor(bet))) or 0
	local price = bet + (Hall.isInside(client) and Hall.POOL_PRICE or 0)
	if not exports.global:hasMoney(client, price) then
		tell(client, "You need " .. money(price) .. " in cash for that.", true)
		return
	end
	local game = {
		key = key, place = place, kind = kind, size = isMatch and size == 2 and 2 or 1, bet = bet, pot = 0, phase = "waiting",
		players = {}, team = 1, turns = { 1, 1 }, groups = {}, balls = {}, number = 0, busyUntil = 0, deadline = 0,
		element = createElement("pooltable"),
	}
	games[key] = game
	rack(game)
	join(game, client, 1)
end)

addEvent("pool:join", true)
addEventHandler("pool:join", resourceRoot, function(key, team)
	local game = games[key]
	if not game or game.phase ~= "waiting" or playing[client] or not canPlay(client) or not isAt(client, game.place, Pool.REACH + 1.5) then
		return
	end
	team = team == 2 and 2 or 1
	if #getTeam(game, team) >= game.size then
		tell(client, "This place is taken.", true)
	elseif not exports.global:hasMoney(client, game.bet) then
		tell(client, "You need " .. money(game.bet) .. " in cash for the bet.", true)
	else
		join(game, client, team)
	end
end)

addEvent("pool:leave", true)
addEventHandler("pool:leave", resourceRoot, function()
	leave(client)
end)

---- Playing

local function endShot(game, verdict, shooter, pottedCount)
	if verdict.winner then
		finish(game, verdict.winner, verdict.reason)
		return
	end
	game.isBad = verdict.isFoul
	local groupText = verdict.groups[game.team] and not game.groups[game.team] and " Your team has the " .. verdict.groups[game.team] .. "." or ""
	game.groups = verdict.groups
	if verdict.isNextTeam and game.kind ~= "practice" then
		nextTurn(game)
	end
	local following = getShooter(game)
	if verdict.isFoul then
		game.message = "Foul: " .. verdict.reason .. (game.kind ~= "practice" and " " .. following.name .. " can place the cue ball." or "")
	elseif game.kind == "practice" then
		game.message = pottedCount > 0 and pottedCount .. (pottedCount == 1 and " ball potted." or " balls potted.") or nil
	elseif verdict.isNextTeam then
		game.message = following.name .. "'s turn."
	else
		game.message = shooter.name .. " plays on." .. groupText
	end
	game.deadline = game.busyUntil + (Pool.SHOT_TIME + 3) * 1000
	send(game)
end

local function isWhole(value, lowest, highest)
	return isNumber(value) and value % 1 == 0 and value >= lowest and value <= highest
end

-- shot: from Pool.packShot. place: where the cue ball was put down, if it could be
addEvent("pool:shoot", true)
addEventHandler("pool:shoot", resourceRoot, function(shot, place)
	local game = playing[client]
	local shooter = game and getShooter(game)
	if not shooter or shooter.player ~= client or getTickCount() < game.busyUntil - 300 or type(shot) ~= "table"
		or not (isWhole(shot[1], 0, 1000000) and isWhole(shot[2], 1, 1000) and isWhole(shot[3], -100, 100) and isWhole(shot[4], -100, 100)) then
		return
	end
	if game.hasBallInHand and type(place) == "table" and isNumber(place[1]) and isNumber(place[2]) then
		if not Pool.canPlace(game.balls, place[1], place[2], game.isBreak and game.kind ~= "practice") then
			tell(client, "The cue ball can't lie there.", true)
			send(game)
			return
		end
		game.balls[0] = { place[1], place[2] }
	end

	local before = Pool.pack(game.balls)
	local result = Pool.simulate(before, shot)
	local verdict = Pool.judge(game, Pool.unpack(before), result)
	game.balls = result.balls
	for _, number in ipairs(verdict.back) do
		game.balls[number] = { Pool.findPlace(game.balls, Pool.SPOT, 0, number) }
	end
	game.hasBallInHand = verdict.hasBallInHand or false
	if not game.balls[0] then
		game.balls[0] = { Pool.findPlace(game.balls, Pool.HEAD_LINE, 0, 0) }
		game.hasBallInHand = true
	end
	game.balls = Pool.unpack(Pool.pack(game.balls))
	game.isBreak = false
	game.number = game.number + 1
	game.shot = { before = before, shot = shot }
	game.busyUntil = getTickCount() + result.time * 1000 + PAUSE
	shooter.timeouts = 0
	setPedAnimation(client, "POOL", "POOL_Long_Shot", -1, false, false, false, true)

	endShot(game, verdict, shooter, #result.potted)
	if game.kind == "practice" and not next(game.balls, next(game.balls)) then -- only the cue ball is left
		setTimer(function()
			if games[game.key] == game then
				rack(game)
				game.message = "All balls are potted. Well done!"
				send(game)
			end
		end, math.max(50, game.busyUntil - getTickCount()), 1)
	end
end)

-- Practice only: all balls again, or the cue ball in the hand
addEvent("pool:practice", true)
addEventHandler("pool:practice", resourceRoot, function(action)
	local game = playing[client]
	if not game or game.kind ~= "practice" or game.phase ~= "playing" or getTickCount() < game.busyUntil then
		return
	end
	if action == "rack" then
		rack(game)
		game.message = "The balls are ready."
	elseif action == "hand" then
		game.hasBallInHand = true
		game.message = nil
	end
	send(game)
end)

-- Bends over the table, or stands up again
addEvent("pool:pose", true)
addEventHandler("pool:pose", resourceRoot, function(isAiming)
	if not playing[client] and isAiming then
		return
	end
	if isAiming then
		setPedAnimation(client, "POOL", "POOL_Long_Start", -1, false, false, false, true)
	else
		setPedAnimation(client)
	end
end)

---- Who takes too long, or isn't there any more

setTimer(function()
	local now = getTickCount()
	for _, game in pairs(games) do
		if not game.winner then
			local gone = {}
			for _, entry in ipairs(game.players) do
				if not canPlay(entry.player) or getElementData(entry.player, "dbid") ~= entry.character then
					table.insert(gone, { entry.player, "can't play any more" })
				elseif isAt(entry.player, game.place, Pool.LEAVE_DISTANCE) then
					entry.away = 0
				else
					entry.away = entry.away + 1
					if entry.away == 1 and game.phase == "playing" then
						tell(entry.player, "Go back to the pool table within " .. Pool.LEAVE_TIME .. " seconds, or you leave the game.", true)
					elseif entry.away >= Pool.LEAVE_TIME then
						table.insert(gone, { entry.player, "has walked away" })
					end
				end
			end
			for _, who in ipairs(gone) do
				leave(who[1], who[2])
			end
			local shooter = games[game.key] == game and game.kind ~= "practice" and getShooter(game)
			if shooter and now > game.deadline then
				shooter.timeouts = shooter.timeouts + 1
				if shooter.timeouts >= Pool.MAX_TIMEOUTS then
					leave(shooter.player, "took too long")
				else
					nextTurn(game)
					game.hasBallInHand = true
					game.message, game.isBad = shooter.name .. " took too long. " .. getShooter(game).name .. " can place the cue ball.", true
					game.deadline = now + (Pool.SHOT_TIME + 3) * 1000
					send(game)
				end
			end
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	leave(source)
	playing[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, game in pairs(games) do
		if game.winner then
			payWinners(game)
		elseif game.pot > 0 then -- nobody has won, everyone gets the bet back
			for _, entry in ipairs(game.players) do
				pay(entry, game.bet)
			end
		end
	end
end)
