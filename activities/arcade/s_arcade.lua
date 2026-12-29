--[[
	The money and the best scores of the arcade machines. The games run on the computer of the player, so a score is only
	kept if it's possible in the time since the start. There's nothing to win but a place in the list.

	The element data "arcade:playing" of a player says { game, x, y, z, score }, the others see it at the machine.
]]

local RECORDS_FILE = "arcade/records.json"
local FREE_SECONDS = 10 -- added to the time of a game when a score is checked
local CHECK_INTERVAL = 3000

local playing = {} -- [player] = { game =, x =, y =, z =, startTick =, isOver =, score = }
local records = {} -- [game] = { { name =, character =, score =, date = }, ... }

local function tell(player, text, isError)
	outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
end

local function canPlay(player)
	return isElement(player) and getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player)
		and getElementData(player, "restrain") ~= 1
end

local function showRecords()
	local list = {}
	for name in pairs(Arcade.GAMES) do
		list[name] = {}
		for index, record in ipairs(records[name] or {}) do
			list[name][index] = { name = record.name, score = record.score }
		end
	end
	setElementData(resourceRoot, "arcade:records", list)
end

addEventHandler("onResourceStart", resourceRoot, function()
	local file = fileExists(RECORDS_FILE) and fileOpen(RECORDS_FILE, true)
	if file then
		local content = fromJSON(fileRead(file, fileGetSize(file)))
		fileClose(file)
		records = type(content) == "table" and content or {}
	end
	showRecords()
end)

local function saveRecords()
	if fileExists(RECORDS_FILE) then
		fileDelete(RECORDS_FILE)
	end
	local file = fileCreate(RECORDS_FILE)
	if file then
		fileWrite(file, toJSON(records, true))
		fileClose(file)
	end
	showRecords()
end

-- Everybody is in the list only once. Returns the place, or nothing
local function addRecord(player, name, score)
	if score <= 0 then
		return nil
	end
	local list = records[name] or {}
	records[name] = list
	local character = getElementData(player, "dbid")
	for index, record in ipairs(list) do
		if record.character == character then
			if record.score >= score then
				return nil
			end
			table.remove(list, index)
			break
		end
	end
	local new = { name = (getPlayerName(player):gsub("_", " ")), character = character, score = score, date = getRealTime().timestamp }
	local place = #list + 1
	while place > 1 and list[place - 1].score < score do
		place = place - 1
	end
	table.insert(list, place, new)
	list[Arcade.MAX_RECORDS + 1] = nil
	if place > Arcade.MAX_RECORDS then
		return nil
	end
	saveRecords()
	return place
end

local function send(player)
	local game = playing[player]
	setElementData(player, "arcade:playing", game and { game = game.game, x = game.x, y = game.y, z = game.z, score = game.score } or false)
end

local function stop(player)
	if playing[player] then
		playing[player] = nil
		if isElement(player) then
			send(player)
		end
	end
end

addEvent("arcade:start", true)
addEventHandler("arcade:start", resourceRoot, function(name, x, y, z)
	local old = playing[client]
	x, y, z = tonumber(x), tonumber(y), tonumber(z)
	local playerX, playerY, playerZ = getElementPosition(client)
	if type(name) ~= "string" or not Arcade.GAMES[name] or not x or not y or not z or not canPlay(client) or old and not old.isOver
		or not (getDistanceBetweenPoints3D(x, y, z, playerX, playerY, playerZ) <= Arcade.REACH) then
		triggerClientEvent(client, "arcade:begin", resourceRoot, false)
		return
	end
	for player, game in pairs(playing) do
		if player ~= client and getElementDimension(player) == getElementDimension(client) and getDistanceBetweenPoints3D(x, y, z, game.x, game.y, game.z) < 0.5 then
			tell(client, "Somebody else plays on this machine.", true)
			triggerClientEvent(client, "arcade:begin", resourceRoot, false)
			return
		end
	end
	if Hall.isInside(client) then
		if not exports.global:takeMoney(client, Arcade.PRICE) then
			tell(client, "You need $" .. Arcade.PRICE .. " in cash.", true)
			triggerClientEvent(client, "arcade:begin", resourceRoot, false)
			return
		end
		Hall.earn(Arcade.PRICE)
	end
	playing[client] = { game = name, x = x, y = y, z = z, startTick = getTickCount(), score = 0, isOver = false }
	send(client)
	triggerClientEvent(client, "arcade:begin", resourceRoot, true)
end)

-- Returns the score as a whole number if it's possible
local function check(game, score)
	score = tonumber(score)
	if not score or not (score >= 0) then
		return nil
	end
	local seconds = (getTickCount() - game.startTick) / 1000 + FREE_SECONDS
	return score <= seconds * Arcade.GAMES[game.game].maxRate and math.floor(score) or nil
end

-- The score so far, for those who watch
addEvent("arcade:score", true)
addEventHandler("arcade:score", resourceRoot, function(score)
	local game = playing[client]
	score = game and not game.isOver and check(game, score)
	if score and score ~= game.score then
		game.score = score
		send(client)
	end
end)

addEvent("arcade:over", true)
addEventHandler("arcade:over", resourceRoot, function(score)
	local game = playing[client]
	if not game or game.isOver then
		return
	end
	game.isOver = true
	score = check(game, score)
	local place = score and canPlay(client) and addRecord(client, game.game, score) or nil
	if score then
		game.score = score
		send(client)
	end
	triggerClientEvent(client, "arcade:result", resourceRoot, place or false)
	if place == 1 then
		local text = getPlayerName(client):gsub("_", " ") .. " has the new best score on " .. Arcade.GAMES[game.game].name .. ": " .. exports.global:formatMoney(score) .. "!"
		for _, player in ipairs(getElementsByType("player")) do
			if player == client or Hall.isInside(client) and Hall.isInside(player) then
				tell(player, text)
			end
		end
	end
end)

addEvent("arcade:leave", true)
addEventHandler("arcade:leave", resourceRoot, function()
	stop(client)
end)

setTimer(function()
	for player, game in pairs(playing) do
		local x, y, z = getElementPosition(player)
		if not canPlay(player) or getDistanceBetweenPoints3D(x, y, z, game.x, game.y, game.z) > Arcade.REACH + 2 then
			stop(player)
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	playing[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(playing) do
		setElementData(player, "arcade:playing", false)
	end
end)
