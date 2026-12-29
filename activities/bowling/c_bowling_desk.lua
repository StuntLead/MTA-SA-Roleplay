--[[
	The bowling part of the window at the desk: the eight lanes, a new game with or without a bet, and the best scores.
	The window itself is in hall/c_hall_windows.lua.
]]

BowlingDesk = {}

local betIndex = 1

local function formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function send(name, ...)
	triggerServerEvent("bowling:" .. name, resourceRoot, ...)
	playSoundFrontEnd(41)
end

local function getNames(state)
	local names = {}
	for _, entry in ipairs(state.players) do
		table.insert(names, entry.name)
	end
	return table.concat(names, ", ")
end

local function drawLane(number, x, y, width, own, ownLane)
	local state = BowlingView.lanes[number].shown
	local isOwn = ownLane and ownLane.number == number
	local isFree = not state or state.phase == "over"
	local textWidth = width - 250
	SportUI.box(x, y, width, 40, isOwn and SportUI.PINK or SportUI.WHITE, isOwn and 40 or 14)
	SportUI.text("Lane " .. number, x + 16, y, 90, 40, SportUI.WHITE, 17)
	local action, name
	if isFree then
		SportUI.text("Free", x + 108, y, textWidth, 40, SportUI.GOOD, 16)
		if not own then
			name, action = "Play here", function()
				send("open", number, betIndex)
			end
		end
	else
		local bet = state.bet > 0 and "Bet " .. formatMoney(state.bet) .. ": " or ""
		SportUI.text(bet .. getNames(state), x + 108, y, textWidth, 40, state.phase == "waiting" and SportUI.GOLD or SportUI.GRAY, 16)
		if isOwn and state.phase == "waiting" and state.players[1].player == localPlayer then
			name, action = "Start", function()
				send("start")
			end
		elseif not own and state.phase == "waiting" and #state.players < Bowling.MAX_PLAYERS then
			name, action = "Join " .. formatMoney(Bowling.PRICE + state.bet), function()
				send("join", number)
			end
		end
	end
	if action then
		SportUI.button(name, x + width - 134, y + 4, 128, 32, action, isOwn and "main" or nil, 15)
	end
end

local function drawBestScores(x, y, width)
	SportUI.text("Best scores", x, y, width, 34, SportUI.PINK, 20)
	local records = BowlingScreen.getRecords()
	for index = 1, 5 do
		local record = records[index]
		local top = y + 42 + (index - 1) * 45
		SportUI.box(x, top, width, 40, SportUI.WHITE, 14)
		SportUI.text(index .. ".  " .. (record and record.name or "Nobody yet"), x + 14, top, width - 80, 40, record and SportUI.WHITE or SportUI.GRAY, 16)
		if record then
			SportUI.text(record.score, x + width - 74, top, 60, 40, SportUI.GOLD, 19, "right")
		end
	end
end

function BowlingDesk.draw(x, y)
	local state, lane = BowlingView.getOwn()
	if state and state.phase == "over" then
		state, lane = nil, nil
	end
	for number = 1, #Bowling.LANES do
		drawLane(number, x, y + (number - 1) * 45, 620, state, lane)
	end
	drawBestScores(x + 644, y - 6, 264)
	local bottom = y + 372
	if state then
		local text = state.phase ~= "waiting" and "You play on lane " .. lane.number .. "."
			or state.players[1].player == localPlayer and "Others can join you now. Press start when all are there, you can also play alone." or state.players[1].name .. " starts the game."
		SportUI.text(text, x, bottom, 640, 38, SportUI.WHITE, 16)
		SportUI.button("Leave the game", x + 712, bottom, 196, 38, function()
			send("leave")
		end)
		return
	end
	SportUI.text("Bet of each player", x, bottom, 150, 38, SportUI.GRAY, 16)
	for index, bet in ipairs(Bowling.BETS) do
		SportUI.button(bet == 0 and "None" or formatMoney(bet), x + 158 + (index - 1) * 94, bottom, 86, 38, function()
			betIndex = index
			playSoundFrontEnd(41)
		end, index == betIndex and "chosen" or nil, 15)
	end
	SportUI.text("You pay " .. formatMoney(Bowling.PRICE + Bowling.BETS[betIndex]), x + 644, bottom, 264, 38, SportUI.GOLD, 18, "right")
end
