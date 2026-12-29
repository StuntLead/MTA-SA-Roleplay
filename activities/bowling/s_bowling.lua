--[[
	The games on the bowling lanes: who plays, whose turn it is, the money and the best scores.

	A lane with a game has an element "bowlinglane". Its data "bowling:state" is what the players in the hall see.
	The clients show a throw. They calculate it from the same shot as this file and get the same pins.
]]

local RECORDS_FILE = "bowling/records.json"
local MAX_RECORDS = 5
local CHECK_INTERVAL = 1000
local END_DELAY = 25000 -- the result stays on the screen for so long
local REACH = 4.2 -- metres between a player and the middle of the run-up

local games = {} -- [lane] = game
local playing = {} -- [player] = game
local records = {}

---- Small helpers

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
		and getElementData(player, "restrain") ~= 1 and Hall.isInside(player)
end

local function isAtDesk(player)
	local desk = Hall.PEOPLE.desk
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, desk.x, desk.y, desk.z) <= desk.reach + 2
end

local function getEntry(game, player)
	for index, entry in ipairs(game.players) do
		if entry.player == player then
			return entry, index
		end
	end
end

---- Money

local function pay(entry, amount)
	if amount <= 0 then
		return
	elseif isElement(entry.player) and getElementData(entry.player, "loggedin") == 1 and getElementData(entry.player, "dbid") == entry.character then
		exports.global:giveMoney(entry.player, amount)
	else
		exports.mysql:query_free("UPDATE characters SET money = money + " .. math.floor(amount) .. " WHERE id = " .. tonumber(entry.character))
	end
end

---- The best scores

local function showRecords()
	setElementData(resourceRoot, "bowling:records", records)
end

local function loadRecords()
	local file = fileExists(RECORDS_FILE) and fileOpen(RECORDS_FILE, true)
	if file then
		local content = fromJSON(fileRead(file, fileGetSize(file)))
		fileClose(file)
		records = type(content) == "table" and content or {}
	end
	showRecords()
end

-- Returns the place among the best scores, or nothing
local function saveRecord(entry, score)
	local record = { name = entry.name, score = score, date = getRealTime().timestamp }
	table.insert(records, record)
	table.sort(records, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.date < b.date
	end)
	records[MAX_RECORDS + 1] = nil
	local place
	for index, other in ipairs(records) do
		if other == record then
			place = index
		end
	end
	if not place then
		return nil
	end
	if fileExists(RECORDS_FILE) then
		fileDelete(RECORDS_FILE)
	end
	local file = fileCreate(RECORDS_FILE)
	if file then
		fileWrite(file, toJSON(records, true))
		fileClose(file)
	end
	return place
end

---- The state of a lane

local function send(game)
	local players = {}
	for index, entry in ipairs(game.players) do
		players[index] = { player = entry.player, name = entry.name, throws = entry.throws, color = entry.color, isDone = entry.isDone or false }
	end
	setElementData(game.element, "bowling:state", {
		lane = game.lane, phase = game.phase, bet = game.bet, players = players, turn = game.turn, pins = game.pins,
		number = game.number, throw = game.throw or false, message = game.message or false, isGood = game.isGood or false, winners = game.winners or false,
	})
end

local function forget(game, entry)
	if playing[entry.player] == game then
		playing[entry.player] = nil
	end
end

local function close(game)
	if games[game.lane] ~= game then
		return
	end
	games[game.lane] = nil
	for _, entry in ipairs(game.players) do
		forget(game, entry)
	end
	for _, name in ipairs({ "timer", "endTimer" }) do
		if isTimer(game[name]) then
			killTimer(game[name])
		end
	end
	destroyElement(game.element)
end

-- After the last throw: the money, the result, and the lane is free again a bit later
local function finish(game)
	game.phase = "over"
	local best, winners = -1, {}
	for _, entry in ipairs(game.players) do
		local _, score = Bowling.getCard(entry.throws)
		if score > best then
			best, winners = score, { entry }
		elseif score == best then
			table.insert(winners, entry)
		end
		local place = saveRecord(entry, score)
		tell(entry.player, "Bowling: you have " .. score .. " points." .. (place and " That is place " .. place .. " of the best scores!" or ""))
	end
	showRecords()
	local names = {}
	for _, entry in ipairs(winners) do
		table.insert(names, entry.name)
	end
	game.winners = names
	if #game.players > 1 then
		game.message = table.concat(names, " and ") .. (#names > 1 and " win" or " wins") .. " with " .. best .. " points!"
		tellAll(game, "Bowling: " .. game.message)
	else
		game.message = best .. " points"
	end
	game.isGood = true
	if game.pot > 0 then
		local share = math.floor(game.pot / #winners)
		game.pot = 0
		for _, entry in ipairs(winners) do
			pay(entry, share)
			tell(entry.player, "You won " .. money(share) .. ".")
			exports.logs:dbLog(entry.player, 25, entry.player, "Won " .. share .. " with a game of bowling")
		end
	end
	for _, entry in ipairs(game.players) do -- they can play again at once
		forget(game, entry)
	end
	send(game)
	game.endTimer = setTimer(close, END_DELAY, 1, game)
end

-- Whose turn it is from now on. from: the place in the list where the search starts
local function setTurn(game, from)
	for step = 0, #game.players - 1 do
		local index = (from - 1 + step) % #game.players + 1
		if not game.players[index].isDone then
			game.turn = index
			game.pins = Bowling.getAllPins()
			game.deadline = math.max(getTickCount(), game.busyUntil) + Bowling.THROW_TIME * 1000
			return true
		end
	end
	return false
end

-- Nobody has a throw left: the result comes when the last pins have fallen
local function endGame(game)
	game.phase = "ending"
	if isTimer(game.timer) then
		killTimer(game.timer)
	end
	game.timer = setTimer(finish, math.max(50, game.busyUntil - getTickCount()), 1, game)
end

-- Counts a throw of the player whose turn it is
local function count(game, down, standing)
	local entry = game.players[game.turn]
	local before = Bowling.getNext(entry.throws)
	table.insert(entry.throws, down)
	local after = Bowling.getNext(entry.throws)
	game.message, game.isGood = Bowling.describe(entry.throws)
	game.message = entry.name .. ": " .. game.message
	entry.isDone = after.frame > Bowling.FRAMES
	if after.frame == before.frame then
		game.pins = after.isFresh and Bowling.getAllPins() or standing
		game.deadline = math.max(getTickCount(), game.busyUntil) + Bowling.THROW_TIME * 1000
	elseif not setTurn(game, game.turn + 1) then
		endGame(game)
	end
end

---- Joining and leaving

local function join(game, player)
	local price = Bowling.PRICE + game.bet
	if not exports.global:takeMoney(player, price) then
		tell(player, "You need " .. money(price) .. " in cash.", true)
		return false
	end
	game.pot = game.pot + game.bet
	local used = {}
	for _, entry in ipairs(game.players) do
		used[entry.color] = true
	end
	local color = 1
	while used[color] do
		color = color + 1
	end
	table.insert(game.players, {
		player = player, name = (getPlayerName(player):gsub("_", " ")), character = getElementData(player, "dbid"), throws = {}, color = color, timeouts = 0,
	})
	playing[player] = game
	return true
end

local function leave(player, reason)
	local game = playing[player]
	local entry, index = getEntry(game or { players = {} }, player)
	if not entry then
		return
	end
	forget(game, entry)
	if game.phase == "waiting" then
		pay(entry, Bowling.PRICE + game.bet)
		game.pot = game.pot - game.bet
		tell(player, "You have your money back.")
	elseif entry.isDone then -- the result counts, also for the bet
		return
	elseif reason then
		tell(player, "You are out of the bowling game: you " .. reason .. ".", true)
	else
		tell(player, "You left the bowling game.")
	end
	local wasTurn = game.phase == "playing" and game.turn == index
	table.remove(game.players, index)
	if game.turn > index then
		game.turn = game.turn - 1
	end
	if #game.players == 0 then
		if game.phase ~= "waiting" and game.pot > 0 then -- the last one gives up, nobody has won
			Hall.earn(game.pot)
			game.pot = 0
		end
		close(game)
		return
	end
	game.message, game.isGood = entry.name .. " has left the game.", false
	tellAll(game, "Bowling: " .. game.message)
	if wasTurn and not setTurn(game, index) then
		endGame(game)
	end
	send(game)
end

---- At the desk

addEvent("bowling:open", true)
addEventHandler("bowling:open", resourceRoot, function(lane, betIndex)
	lane = tonumber(lane)
	local bet = Bowling.BETS[tonumber(betIndex) or 0]
	if not bet or not lane or not Bowling.LANES[lane] or playing[client] or not canPlay(client) or not isAtDesk(client) then
		return
	elseif games[lane] and games[lane].phase ~= "over" then
		tell(client, "Somebody else was faster, this lane is taken.", true)
		return
	end
	local game = { lane = lane, bet = bet, pot = 0, phase = "waiting", players = {}, turn = 1, number = 0, busyUntil = 0, deadline = 0, pins = Bowling.getAllPins() }
	if not join(game, client) then
		return
	end
	if games[lane] then -- the result of the last game was still on the screen
		close(games[lane])
	end
	game.element = createElement("bowlinglane")
	games[lane] = game
	send(game)
end)

addEvent("bowling:join", true)
addEventHandler("bowling:join", resourceRoot, function(lane)
	local game = games[tonumber(lane) or 0]
	if not game or game.phase ~= "waiting" or playing[client] or not canPlay(client) or not isAtDesk(client) then
		return
	elseif #game.players >= Bowling.MAX_PLAYERS then
		tell(client, "This lane is full.", true)
	elseif join(game, client) then
		tellAll(game, "Bowling: " .. getPlayerName(client):gsub("_", " ") .. " plays with you on lane " .. game.lane .. ".")
		send(game)
	end
end)

addEvent("bowling:start", true)
addEventHandler("bowling:start", resourceRoot, function()
	local game = playing[client]
	if not game or game.phase ~= "waiting" or game.players[1].player ~= client or not canPlay(client) then
		return
	end
	game.phase = "playing"
	Hall.earn(Bowling.PRICE * #game.players)
	setTurn(game, 1)
	game.message = game.players[1].name .. " starts."
	tellAll(game, "Bowling: the game on lane " .. game.lane .. " has started. " .. game.message)
	send(game)
end)

addEvent("bowling:leave", true)
addEventHandler("bowling:leave", resourceRoot, function()
	leave(client)
end)

---- Playing

-- Who is in the hall sees how somebody holds a ball
addEvent("bowling:pose", true)
addEventHandler("bowling:pose", resourceRoot, function(isReady)
	local game = playing[client]
	local entry = game and getEntry(game, client)
	if isReady and not (entry and canPlay(client)) then
		return
	end
	local others = {}
	for _, player in ipairs(getElementsByType("player")) do
		if player ~= client and Hall.isInside(player) then
			table.insert(others, player)
		end
	end
	if #others > 0 then
		triggerClientEvent(others, "bowling:pose", resourceRoot, client, isReady == true, entry and entry.color or 1)
	end
end)

addEvent("bowling:throw", true)
addEventHandler("bowling:throw", resourceRoot, function(sent)
	local game = playing[client]
	local entry = game and game.phase == "playing" and game.players[game.turn]
	local shot = Bowling.readShot(sent)
	if not entry or entry.player ~= client or not shot or not canPlay(client) or getTickCount() < game.busyUntil - 300 then
		return
	end
	local x, y, z = getElementPosition(client)
	local laneX, laneY, laneZ = Bowling.toWorld(game.lane, 0, -1.8, 1)
	if getDistanceBetweenPoints3D(x, y, z, laneX, laneY, laneZ) > REACH then
		return
	end
	local before = game.pins
	local result = Bowling.simulate(before, shot)
	game.number = game.number + 1
	game.throw = { pins = before, shot = shot, player = client, color = entry.color }
	game.busyUntil = getTickCount() + Bowling.RUN_TIME + result.time * 1000 + Bowling.CLEAR_TIME
	entry.timeouts = 0
	count(game, result.down, result.pins)
	send(game)
end)

---- Who takes too long, or isn't there any more

setTimer(function()
	local now = getTickCount()
	for _, game in pairs(games) do
		if game.phase == "waiting" or game.phase == "playing" then
			local gone = {}
			for _, entry in ipairs(game.players) do
				if not isElement(entry.player) or getElementData(entry.player, "loggedin") ~= 1 or getElementData(entry.player, "dbid") ~= entry.character then
					table.insert(gone, { entry.player, "are not there any more" })
				elseif entry.isDone or Hall.isInside(entry.player) then
					entry.awaySince = nil
				elseif not entry.awaySince then
					entry.awaySince = now
					tell(entry.player, "Come back to " .. Hall.NAME .. " within " .. Bowling.LEAVE_TIME .. " seconds, or you are out of the bowling game.", true)
				elseif now - entry.awaySince > Bowling.LEAVE_TIME * 1000 then
					table.insert(gone, { entry.player, "were away for too long" })
				end
			end
			for _, who in ipairs(gone) do
				leave(who[1], who[2])
			end
			local entry = games[game.lane] == game and game.phase == "playing" and #game.players > 1 and game.players[game.turn]
			if entry and now > game.deadline then -- somebody who plays alone has all the time
				entry.timeouts = entry.timeouts + 1
				if entry.timeouts >= Bowling.MAX_TIMEOUTS then
					leave(entry.player, "took too long")
				else
					tell(entry.player, "Bowling: you took too long, this throw doesn't count any pins.", true)
					game.number, game.throw = game.number + 1, nil
					count(game, 0, game.pins)
					game.message, game.isGood = entry.name .. " took too long.", false
					send(game)
				end
			end
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	leave(source, "have left")
	playing[source] = nil
end)

addEventHandler("onResourceStart", resourceRoot, loadRecords)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, game in pairs(games) do
		if game.phase ~= "over" then -- nobody has won, everyone gets the bet back
			for _, entry in ipairs(game.players) do
				pay(entry, game.bet + (game.phase == "waiting" and Bowling.PRICE or 0))
			end
		end
	end
end)
