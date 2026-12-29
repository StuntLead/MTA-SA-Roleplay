--[[
	The rounds of golf: who plays, the money, and where every ball lies. Everybody of a round plays the own ball without
	waiting for the others, hole by hole. The fewest strokes win.

	The clients show the flight. They calculate it from the same shot as this file and get the same result.
]]

local RECORDS_FILE = "golf/records.json"
local MAX_RECORDS = 5
local CHECK_INTERVAL = 5000
local FLUSH_INTERVAL = 10 * 60 * 1000 -- one line in the finances of the Government for everything in ten minutes
local TRANSACTION_TYPE = 6
local REACH = 4.5 -- metres between a player and the ball or tee
local AWAY_TIME = 3 * 60 * 1000 -- so long somebody can be away from the island before the round is over for them
local MIN_POWER = 0.01
local PAUSE = 400 -- after the ball lies still
local SHOW_DISTANCE = 450 -- who sees a shot

local rounds = {}
local playing = {} -- [player] = round
local records = {}
local pending = 0 -- not yet in the bank account of the Government
local lastID = 0

---- Small helpers

local function money(amount)
	return "$" .. exports.global:formatMoney(amount)
end

function Golf.tell(player, text, isError)
	if isElement(player) then
		outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
	end
end
local tell = Golf.tell

function Golf.canPlay(player)
	return isElement(player) and getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player)
		and getElementData(player, "restrain") ~= 1 and getElementDimension(player) == 0 and getElementInterior(player) == 0
end
local canPlay = Golf.canPlay

function Golf.isNumber(value, lowest, highest)
	return type(value) == "number" and value == value and value >= lowest and value <= highest
end
local isNumber = Golf.isNumber

function Golf.isAtDesk(player)
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, Golf.DESK.x, Golf.DESK.y, Golf.DESK.z) <= Golf.DESK.reach + 2
end

-- Reads a shot of a player, or returns nothing if something is wrong with it
function Golf.readShot(sent)
	if type(sent) == "table" and isNumber(sent.club, 1, #Golf.CLUBS) and sent.club % 1 == 0 and isNumber(sent.angle, -10, 10)
		and isNumber(sent.power, MIN_POWER, 1) and isNumber(sent.side, -1, 1) then
		return { club = sent.club, angle = sent.angle, power = sent.power, side = sent.side }
	end
end

-- Everyone near the island sees it
function Golf.showToAll(event, ...)
	local list = {}
	for _, player in ipairs(getElementsByType("player")) do
		local x, y = getElementPosition(player)
		if getElementDimension(player) == 0 and getElementInterior(player) == 0 and Golf.isOnIsland(x, y, SHOW_DISTANCE) then
			table.insert(list, player)
		end
	end
	if #list > 0 then
		triggerClientEvent(list, event, resourceRoot, ...)
	end
end

---- Money

function Golf.earn(amount)
	pending = pending + math.floor(amount)
end

local function flush()
	local government = pending > 0 and exports.factions:getFactionFromID(Golf.GOVERNMENT)
	if government then
		exports.bank:giveBankMoney(government, pending)
		exports.bank:addBankTransactionLog(nil, -Golf.GOVERNMENT, pending, TRANSACTION_TYPE, Golf.NAME, "Income of the golf club")
		pending = 0
	end
end
setTimer(flush, FLUSH_INTERVAL, 0)

local function pay(entry, amount)
	if amount <= 0 then
		return
	elseif isElement(entry.player) and getElementData(entry.player, "loggedin") == 1 and getElementData(entry.player, "dbid") == entry.character then
		exports.global:giveMoney(entry.player, amount)
	else
		exports.mysql:query_free("UPDATE characters SET money = money + " .. math.floor(amount) .. " WHERE id = " .. tonumber(entry.character))
	end
end

---- The best rounds

local function loadRecords()
	local file = fileExists(RECORDS_FILE) and fileOpen(RECORDS_FILE, true)
	if file then
		local content = fromJSON(fileRead(file, fileGetSize(file)))
		fileClose(file)
		records = type(content) == "table" and content or {}
	end
end

local function saveRecord(entry, total)
	table.insert(records, { name = entry.name, score = total, date = getRealTime().timestamp })
	table.sort(records, function(a, b)
		if a.score ~= b.score then
			return a.score < b.score
		end
		return a.date < b.date
	end)
	records[MAX_RECORDS + 1] = nil
	if fileExists(RECORDS_FILE) then
		fileDelete(RECORDS_FILE)
	end
	local file = fileCreate(RECORDS_FILE)
	if file then
		fileWrite(file, toJSON(records, true))
		fileClose(file)
	end
	for place, record in ipairs(records) do
		if record.name == entry.name and record.score == total then
			return place
		end
	end
end

---- The state of a round

local function getEntry(round, player)
	for index, entry in ipairs(round.players) do
		if entry.player == player then
			return entry, index
		end
	end
end

-- Returns strokes minus par of all holes that are finished
local function getScore(entry)
	local score = 0
	for hole, strokes in ipairs(entry.scores) do
		score = score + strokes - Golf.HOLES[hole].par
	end
	return score
end

local function send(round)
	local players, targets = {}, {}
	for _, entry in ipairs(round.players) do
		if playing[entry.player] == round then
			table.insert(targets, entry.player)
		end
		table.insert(players, {
			player = entry.player, name = entry.name, hole = entry.hole, strokes = entry.strokes, scores = entry.scores, isDone = entry.isDone or false,
			ball = entry.ball and { x = entry.ball.x, y = entry.ball.y, surface = entry.ball.surface, element = entry.ball.element } or false,
			isFlying = entry.isFlying or false,
		})
	end
	if #targets > 0 then
		triggerClientEvent(targets, "golf:state", resourceRoot, { id = round.id, phase = round.phase, bet = round.bet, winds = round.winds, players = players })
	end
end

local function tellAll(round, text)
	for _, entry in ipairs(round.players) do
		tell(entry.player, text)
	end
end

local function removeBall(entry)
	if entry.ball and isElement(entry.ball.element) then
		destroyElement(entry.ball.element)
	end
	entry.ball = nil
end

local function placeBall(entry, x, y, surface)
	local z = Golf.getHeight(x, y) + 0.05
	if not entry.ball then
		entry.ball = { element = createObject(1974, x, y, z) }
		setElementCollisionsEnabled(entry.ball.element, false)
		setElementFrozen(entry.ball.element, true)
	else
		setElementPosition(entry.ball.element, x, y, z)
	end
	entry.ball.x, entry.ball.y, entry.ball.surface = x, y, surface or Golf.getSurface(x, y)
end

local function forget(round, entry)
	if playing[entry.player] == round then
		playing[entry.player] = nil
		if isElement(entry.player) then
			triggerClientEvent(entry.player, "golf:state", resourceRoot, false)
		end
	end
	if isTimer(entry.timer) then
		killTimer(entry.timer)
	end
	removeBall(entry)
end

---- The end of a round

local function close(round)
	for index, other in ipairs(rounds) do
		if other == round then
			table.remove(rounds, index)
			break
		end
	end
	for _, entry in ipairs(round.players) do
		forget(round, entry)
	end
end

-- Everybody who is still there has played all holes
local function finish(round)
	round.phase = "over"
	local best, winners = nil, {}
	for _, entry in ipairs(round.players) do
		local score = getScore(entry)
		if not best or score < best then
			best, winners = score, { entry }
		elseif score == best then
			table.insert(winners, entry)
		end
	end
	if #round.players > 1 then
		local names = {}
		for _, entry in ipairs(winners) do
			table.insert(names, entry.name)
		end
		tellAll(round, "The round is over. " .. table.concat(names, " and ") .. (#names > 1 and " win" or " wins") .. " with " .. Golf.formatScore(best) .. ".")
	end
	if round.pot > 0 then
		local share = math.floor(round.pot / #winners)
		round.pot = 0
		for _, entry in ipairs(winners) do
			pay(entry, share)
			tell(entry.player, "You won " .. money(share) .. ".")
			exports.logs:dbLog(entry.player, 25, entry.player, "Won " .. share .. " with a round of golf")
		end
	end
	send(round)
	close(round)
end

local function check(round)
	if round.phase ~= "playing" then
		return
	end
	for _, entry in ipairs(round.players) do
		if not entry.isDone then
			return
		end
	end
	finish(round)
end

local function leave(player, reason)
	local round = playing[player]
	local entry, index = getEntry(round or { players = {} }, player)
	if not entry then
		return
	end
	if round.phase == "waiting" then
		pay(entry, Golf.ROUND_PRICE + round.bet)
		round.pot = round.pot - round.bet
		tell(player, "You have your money back.")
	elseif reason then
		tell(player, "Your round of golf is over: you " .. reason .. ".", true)
	else
		tell(player, "You left the round.")
	end
	forget(round, entry)
	if entry.isDone then -- the result counts, also for the bet
		return
	end
	table.remove(round.players, index)
	if #round.players == 0 then
		if round.phase == "playing" and round.pot > 0 then -- the last one gives up, nobody has won
			Golf.earn(round.pot)
			round.pot = 0
		end
		close(round)
		return
	end
	tellAll(round, entry.name .. " has left the round.")
	send(round)
	check(round)
end

---- At the desk

local function sendDesk(player)
	local waiting = {}
	for _, round in ipairs(rounds) do
		if round.phase == "waiting" then
			local names = {}
			for _, entry in ipairs(round.players) do
				table.insert(names, entry.name)
			end
			table.insert(waiting, { id = round.id, names = names, bet = round.bet, isOwn = playing[player] == round, isHost = round.players[1].player == player })
		end
	end
	local round = playing[player]
	triggerClientEvent(player, "golf:desk", resourceRoot, {
		waiting = waiting, records = records, isPlaying = round and round.phase == "playing" or false, cartMinutes = Golf.getCartMinutes(player),
	})
end

addEvent("golf:desk", true)
addEventHandler("golf:desk", resourceRoot, function()
	if canPlay(client) and Golf.isAtDesk(client) then
		sendDesk(client)
	end
end)

local function join(round, player)
	if not exports.global:takeMoney(player, Golf.ROUND_PRICE + round.bet) then
		tell(player, "You need " .. money(Golf.ROUND_PRICE + round.bet) .. " in cash.", true)
		return false
	end
	round.pot = round.pot + round.bet
	table.insert(round.players, {
		player = player, name = (getPlayerName(player):gsub("_", " ")), character = getElementData(player, "dbid"), hole = 1, strokes = 0, scores = {},
		awaySince = false,
	})
	playing[player] = round
	return true
end

addEvent("golf:create", true)
addEventHandler("golf:create", resourceRoot, function(betIndex)
	local bet = Golf.BETS[tonumber(betIndex) or 0]
	if not bet or playing[client] or not canPlay(client) or not Golf.isAtDesk(client) then
		return
	end
	lastID = lastID + 1
	local round = { id = lastID, phase = "waiting", bet = bet, pot = 0, players = {}, winds = {} }
	for hole = 1, #Golf.HOLES do
		round.winds[hole] = { angle = math.random() * math.pi * 2, speed = math.floor(math.random() * Golf.MAX_WIND * 10) / 10 }
	end
	if join(round, client) then
		table.insert(rounds, round)
		send(round)
	end
	sendDesk(client)
end)

addEvent("golf:join", true)
addEventHandler("golf:join", resourceRoot, function(id)
	if playing[client] or not canPlay(client) or not Golf.isAtDesk(client) then
		return
	end
	for _, round in ipairs(rounds) do
		if round.id == id and round.phase == "waiting" then
			if #round.players >= Golf.MAX_PLAYERS then
				tell(client, "This round is full.", true)
			elseif join(round, client) then
				tellAll(round, getPlayerName(client):gsub("_", " ") .. " plays with you.")
				send(round)
			end
			break
		end
	end
	sendDesk(client)
end)

addEvent("golf:start", true)
addEventHandler("golf:start", resourceRoot, function()
	local round = playing[client]
	if not round or round.phase ~= "waiting" or round.players[1].player ~= client or not Golf.isAtDesk(client) then
		return
	end
	round.phase = "playing"
	for _ = 1, #round.players do
		Golf.earn(Golf.ROUND_PRICE)
	end
	tellAll(round, "The round has started. Go to the tee of hole 1, it is marked on your screen. /golf shows the scores.")
	send(round)
	sendDesk(client)
end)

addEvent("golf:leave", true)
addEventHandler("golf:leave", resourceRoot, function()
	leave(client)
	if canPlay(client) and Golf.isAtDesk(client) then
		sendDesk(client)
	end
end)

---- Playing

addEvent("golf:tee", true)
addEventHandler("golf:tee", resourceRoot, function()
	local round = playing[client]
	local entry = round and round.phase == "playing" and getEntry(round, client)
	if not entry or entry.isDone or entry.ball or not canPlay(client) then
		return
	end
	local tee = Golf.HOLES[entry.hole].tee
	local x, y = getElementPosition(client)
	if Golf.getDistance(x, y, tee[1], tee[2]) <= REACH + 2 then
		placeBall(entry, tee[1], tee[2], "tee")
		send(round)
	end
end)

local function endHole(round, entry, isIn)
	local hole = Golf.HOLES[entry.hole]
	local strokes = entry.strokes
	entry.scores[entry.hole] = strokes
	removeBall(entry)
	if isIn then
		tellAll(round, entry.name .. ": " .. Golf.getResultName(strokes, hole.par) .. " at hole " .. entry.hole .. " (" .. strokes .. (strokes == 1 and " stroke" or " strokes") .. ").")
	else
		tellAll(round, entry.name .. " picks up the ball at hole " .. entry.hole .. " after " .. strokes .. " strokes.")
	end
	triggerClientEvent(entry.player, "golf:holeEnd", resourceRoot, entry.hole, strokes, isIn)
	entry.strokes = 0
	if entry.hole == #Golf.HOLES then
		entry.isDone = true
		local total = getScore(entry)
		local place = saveRecord(entry, total)
		tell(entry.player, "You finished the course with " .. Golf.formatScore(total) .. "." .. (place and " That is place " .. place .. " of the best rounds!" or ""))
	else
		entry.hole = entry.hole + 1
	end
end

local function endShot(round, entry, from, result)
	entry.isFlying = false
	local hole = Golf.HOLES[entry.hole]
	local note
	if result.isIn then
		endHole(round, entry, true)
	else
		if result.isWater then
			entry.strokes = entry.strokes + 1
			placeBall(entry, result.dropX, result.dropY)
			note = "water"
		elseif result.isOut then
			entry.strokes = entry.strokes + 1
			placeBall(entry, from.x, from.y, from.surface)
			note = "out"
		else
			placeBall(entry, result.x, result.y)
		end
		if entry.strokes >= hole.par + Golf.EXTRA_STROKES then
			entry.strokes = hole.par + Golf.EXTRA_STROKES
			endHole(round, entry, false)
		else
			triggerClientEvent(entry.player, "golf:landed", resourceRoot, entry.ball.surface, Golf.getDistance(entry.ball.x, entry.ball.y, hole.cup[1], hole.cup[2]), note or false)
		end
	end
	send(round)
	check(round)
end

addEvent("golf:hit", true)
addEventHandler("golf:hit", resourceRoot, function(sent)
	local round = playing[client]
	local entry = round and round.phase == "playing" and getEntry(round, client)
	local shot = Golf.readShot(sent)
	if not entry or not entry.ball or entry.isFlying or not shot or not canPlay(client) then
		return
	end
	local ball = entry.ball
	local x, y = getElementPosition(client)
	if Golf.getDistance(x, y, ball.x, ball.y) > REACH then
		return
	end
	local from = { x = ball.x, y = ball.y, surface = ball.surface }
	local wind, cup = round.winds[entry.hole], Golf.HOLES[entry.hole].cup
	local result = Golf.simulate({ from.x, from.y, surface = from.surface }, shot, wind, cup)
	entry.strokes = entry.strokes + 1
	entry.isFlying = true
	Golf.showToAll("golf:shot", client, { x = from.x, y = from.y, surface = from.surface, shot = shot, wind = wind, hole = entry.hole, ball = ball.element })
	send(round)
	entry.timer = setTimer(function()
		if isElement(entry.player) and playing[entry.player] == round then
			endShot(round, entry, from, result)
		end
	end, math.max(50, result.time * 1000 + Golf.HIT_TIME + PAUSE), 1)
end)

---- Who isn't there any more

setTimer(function()
	local now = getTickCount()
	for _, round in ipairs({ unpack(rounds) }) do
		for _, entry in ipairs({ unpack(round.players) }) do
			if playing[entry.player] ~= round then
				-- has finished and left
			elseif not isElement(entry.player) or getElementData(entry.player, "loggedin") ~= 1 or getElementData(entry.player, "dbid") ~= entry.character then
				leave(entry.player, "are not there any more")
			elseif not entry.isDone then
				local x, y = getElementPosition(entry.player)
				if getElementDimension(entry.player) == 0 and getElementInterior(entry.player) == 0 and Golf.isOnIsland(x, y, 80) then
					entry.awaySince = false
				elseif not entry.awaySince then
					entry.awaySince = now
					tell(entry.player, "Come back to the golf course within three minutes, or your round is over.", true)
				elseif now - entry.awaySince > AWAY_TIME then
					leave(entry.player, "were away for too long")
				end
			end
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	leave(source, "have left")
	playing[source] = nil
end)

---- Start and stop

addEventHandler("onResourceStart", resourceRoot, function()
	Golf.loadGround()
	loadRecords()
	local desk = Golf.DESK
	local ped = createPed(desk.skin, desk.x, desk.y, desk.z, desk.rotation)
	setElementFrozen(ped, true)
	setElementData(ped, "name", desk.name)
	setElementData(ped, "talk", 0)
	setElementData(ped, "hall:person", true) -- c_hall.lua: nobody can hurt them
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, round in ipairs(rounds) do
		for _, entry in ipairs(round.players) do -- nobody has won, everyone gets the bet back
			pay(entry, round.bet + (round.phase == "waiting" and Golf.ROUND_PRICE or 0))
		end
	end
	flush()
end)
