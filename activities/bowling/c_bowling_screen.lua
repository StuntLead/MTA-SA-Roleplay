--[[
	The scores: on the screens above the lanes for everybody in the hall, and on the own screen during a game.
	Also the bar for the throw, and the sign over the lane when it's the player's turn.
]]

BowlingScreen = {}

local PICTURE_WIDTH, PICTURE_HEIGHT = 576, 320
local WIDTH = 1.17 -- of a screen, in metres
local TOP, BOTTOM = 3.705, 3.055
local SCREEN_Y = 0.46 -- behind the foul line
local DISTANCE = 26 -- the scores can't be read from further away
local IDLE_TIME = 9000 -- a free lane shows its sign and the best scores in turns
local NEWS_TIME = 2600
local CARD_TIME = 7000 -- the scorecard after each throw
local END_TIME = 20000 -- and after the game

local targets = {} -- [lane] = { picture =, key = what is on it }

local function getRecords()
	local records = getElementData(resourceRoot, "bowling:records")
	return type(records) == "table" and records or {}
end
BowlingScreen.getRecords = getRecords

local function getNews(lane)
	local news = lane.announcement
	return news and news.text and getTickCount() - news.tick < NEWS_TIME and news or nil
end

---- The scorecard, for the screens and the display

local function getShortName(name, width, size)
	if SportUI.getTextWidth(name, size) <= width then
		return name
	end
	local first, last = name:match("^(%S+)%s+(%S)")
	return first and first .. " " .. last .. "." or name
end

-- One row for each player. size: of the letters
local function drawCard(state, x, y, width, rowHeight, size)
	local nameWidth, totalWidth = width * 0.22, width * 0.1
	local frameWidth = (width - nameWidth - totalWidth) / (Bowling.FRAMES + 0.5)
	for index, entry in ipairs(state.players) do
		local top = y + (index - 1) * (rowHeight + 3)
		local isTurn = state.phase == "playing" and state.turn == index
		SportUI.box(x, top, width, rowHeight, isTurn and SportUI.PINK or SportUI.WHITE, isTurn and 60 or 16)
		SportUI.text(getShortName(entry.name, nameWidth - size * 0.6, size), x + size * 0.5, top, nameWidth - size * 0.6, rowHeight, isTurn and SportUI.WHITE or SportUI.GRAY, size)
		local frames, sum = Bowling.getCard(entry.throws)
		for number, frame in ipairs(frames) do
			local left = x + nameWidth + (number - 1) * frameWidth
			local own = number == Bowling.FRAMES and frameWidth * 1.5 or frameWidth
			SportUI.box(left, top, 1, rowHeight, SportUI.WHITE, 45)
			local places = number == Bowling.FRAMES and 3 or 2
			for place = 1, places do
				local mark = frame.marks[place]
				if number < Bowling.FRAMES and frame.marks[1] == "X" then
					mark = place == 2 and "X" or nil
				end
				if mark then
					SportUI.text(mark, left + (place - 1) * own / places, top, own / places, rowHeight * 0.48,
						mark == "X" and SportUI.PINK or mark == "/" and SportUI.BLUE or SportUI.WHITE, size * 0.82, "center")
				end
			end
			if frame.total then
				SportUI.text(frame.total, left, top + rowHeight * 0.44, own, rowHeight * 0.54, SportUI.WHITE, size * 0.88, "center")
			end
		end
		SportUI.text(sum, x + width - totalWidth, top, totalWidth - size * 0.5, rowHeight, SportUI.GOLD, size * 1.25, "right")
	end
end

---- The screens above the lanes

-- Returns something that changes with everything that the picture shows
local function getKey(lane, now)
	local news = getNews(lane)
	if news then
		return lane.changed .. " news " .. news.tick
	elseif not lane.shown then
		return "free " .. math.floor(now / IDLE_TIME) % 2 .. #getRecords()
	end
	return lane.changed .. " card"
end

local function drawPicture(lane, now)
	local state = lane.shown
	local width, height = PICTURE_WIDTH, PICTURE_HEIGHT
	SportUI.box(0, 0, width, height, SportUI.DARK, 255)
	SportUI.box(0, 0, width / 2, 5, SportUI.PINK)
	SportUI.box(width / 2, 0, width / 2, 5, SportUI.BLUE)
	local news = getNews(lane)
	if news then
		SportUI.box(0, 5, width, height - 5, news.isGood and SportUI.PINK or SportUI.BLUE, news.isGood and 70 or 26)
		SportUI.text(news.text, 24, 20, width - 48, height - 40, news.isGood and SportUI.GOLD or SportUI.WHITE, news.isGood and 58 or 44, "center", "center", true)
		return
	end
	SportUI.text(lane.number, 20, 14, 60, 48, SportUI.BLUE, 44)
	if state then
		local entry = state.players[state.turn]
		local title = state.phase == "waiting" and "Waiting for the start" or state.phase == "playing" and entry and entry.name .. "'s turn" or state.message or "The game is over"
		SportUI.text(title, 72, 14, width - 92, 48, state.phase == "playing" and SportUI.WHITE or SportUI.GOLD, 27, "right")
		local rowHeight = math.min(60, (height - 84) / #state.players - 3)
		drawCard(state, 14, 74, width - 28, rowHeight, math.min(20, rowHeight * 0.47))
		return
	end
	local records = getRecords()
	if records[1] and math.floor(now / IDLE_TIME) % 2 == 1 then
		SportUI.text("Best scores", 72, 14, width - 92, 48, SportUI.PINK, 30, "right")
		for index, record in ipairs(records) do
			local top = 72 + (index - 1) * 48
			SportUI.box(20, top, width - 40, 43, SportUI.WHITE, 16)
			SportUI.text(index .. ".  " .. record.name, 36, top, width - 160, 43, SportUI.WHITE, 24)
			SportUI.text(record.score, width - 140, top, 104, 43, SportUI.GOLD, 28, "right")
		end
	else
		SportUI.text("Strike & Cue", 0, 86, width, 80, SportUI.PINK, 66, "center")
		SportUI.text("This lane is free", 0, 176, width, 42, SportUI.WHITE, 32, "center")
		SportUI.text("$" .. Bowling.PRICE .. " for each player, ask at the desk", 0, 222, width, 36, SportUI.BLUE, 24, "center")
	end
end

local function drawScreens()
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local now = getTickCount()
	for number, lane in ipairs(BowlingView.lanes) do
		local x, y, z = Bowling.toWorld(number, 0, SCREEN_Y, (TOP + BOTTOM) / 2)
		if cameraY < y and getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ) < DISTANCE then
			local target = targets[number]
			if not target then
				target = { picture = dxCreateRenderTarget(PICTURE_WIDTH, PICTURE_HEIGHT, false) or nil }
				targets[number] = target
			end
			local key = getKey(lane, now)
			if target.picture and target.key ~= key then
				target.key = key
				local scale = SportUI.setScale(1)
				dxSetRenderTarget(target.picture, true)
				drawPicture(lane, now)
				dxSetRenderTarget()
				SportUI.setScale(scale)
			end
			if target.picture then
				dxDrawMaterialLine3D(x, y, Hall.Z + TOP, x, y, Hall.Z + BOTTOM, target.picture, WIDTH, tocolor(255, 255, 255), x, y - 1, z)
			end
		end
	end
end

addEventHandler("onClientRestore", root, function(didClear)
	if didClear then
		for _, target in pairs(targets) do
			target.key = nil
		end
	end
end)

---- The own display

local function drawKeys(x, y, list)
	for _, entry in ipairs(list) do
		local keyWidth = SportUI.getTextWidth(entry[1], 13) + 14
		SportUI.box(x, y, keyWidth, 22, SportUI.WHITE, 34)
		SportUI.text(entry[1], x, y, keyWidth, 22, SportUI.WHITE, 13, "center")
		SportUI.text(entry[2], x + keyWidth + 7, y, 200, 22, SportUI.GRAY, 14)
		x = x + keyWidth + 7 + SportUI.getTextWidth(entry[2], 14) + 20
	end
end

-- The pins from above, the first one is at the bottom
local function drawPins(packed, x, y)
	local pins = Bowling.unpackPins(packed)
	for number, spot in ipairs(Bowling.SPOTS) do
		local left = x + spot[1] / Bowling.PIN_GAP * 25
		local top = y - (spot[2] - Bowling.FIRST_PIN) / Bowling.PIN_ROW * 21
		SportUI.circle(left, top, 8, SportUI.WHITE, pins[number] and 255 or 34)
	end
end

local function drawThrow(screenWidth, state)
	local info = BowlingPlay.getInfo()
	if not info or info.mode == "watch" then
		return
	end
	local width, height = 760, 178
	local x, y = (screenWidth - width) / 2, 1080 - height - 46
	SportUI.panel(x, y, width, height, 225)
	local entry = state.players[state.turn]
	local place = Bowling.getNext(entry and entry.throws or {})
	SportUI.text("Round " .. math.min(place.frame, Bowling.FRAMES), x + 24, y + 12, 200, 30, SportUI.WHITE, 22)
	SportUI.text("Throw " .. place.ball, x + 24, y + 40, 200, 22, SportUI.GRAY, 15)
	drawPins(state.pins, x + width - 72, y + 92)

	-- the curve
	local middle = x + width / 2
	SportUI.text(info.curve == 0 and "No curve" or "Curve to the " .. (info.curve > 0 and "right" or "left"), middle - 130, y + 10, 260, 24, info.curve == 0 and SportUI.GRAY or SportUI.BLUE, 16, "center")
	SportUI.box(middle - 110, y + 45, 220, 6, SportUI.WHITE, 34)
	SportUI.box(middle + math.min(0, info.curve) * 110, y + 45, math.abs(info.curve) * 110, 6, SportUI.BLUE)
	SportUI.box(middle - 1, y + 41, 2, 14, SportUI.WHITE, 120)
	SportUI.circle(middle + info.curve * 110, y + 48, 8, SportUI.BLUE)

	-- the bar: the line of the throw is at zero
	local left, barWidth, top = x + 24, width - 170, y + 80
	local zero = left + barWidth * 0.14
	local length = barWidth * 0.86
	SportUI.box(left, top, barWidth, 34, SportUI.WHITE, 26)
	SportUI.box(zero - length * BowlingPlay.WORST, top, length * BowlingPlay.WORST * 2, 34, SportUI.BLUE, 40)
	SportUI.box(zero - length * BowlingPlay.PERFECT, top, length * BowlingPlay.PERFECT * 2, 34, SportUI.BLUE, 160)
	for part = 1, 4 do
		local speed = (Bowling.MIN_SPEED + (Bowling.MAX_SPEED - Bowling.MIN_SPEED) * part / 4) * 3.6
		SportUI.box(zero + length * part / 4 - 1, top, 2, 34, SportUI.WHITE, 60)
		SportUI.text(math.floor(speed + 0.5) .. " km/h", zero + length * part / 4 - 84, top + 35, 80, 18, SportUI.GRAY, 13, "right")
	end
	local mark = BowlingPlay.getMark()
	if info.power then
		SportUI.box(zero, top + 8, length * info.power, 18, SportUI.PINK, 130)
		SportUI.box(zero + length * info.power - 2, top - 4, 4, 42, SportUI.WHITE)
	end
	if mark then
		SportUI.box(zero + length * math.max(-BowlingPlay.WORST, math.min(1, mark)) - 3, top - 7, 6, 48, SportUI.GOLD)
	elseif info.mode == "sent" and info.side then
		SportUI.box(zero + length * info.side * BowlingPlay.WORST - 3, top - 7, 6, 48, info.side == 0 and SportUI.GOOD or SportUI.GOLD)
	end
	SportUI.box(zero - 1, top - 4, 3, 42, SportUI.WHITE)

	if info.mode == "swing" then
		SportUI.text(info.power and "Click on the line" or "Click for the power", x, y + height - 34, width, 24, SportUI.WHITE, 16, "center")
	elseif info.mode == "sent" then
		SportUI.text(info.side == 0 and "Perfect!" or info.side > 0 and "A little early: to the right" or "A little late: to the left", x, y + height - 34, width, 24, info.side == 0 and SportUI.GOOD or SportUI.GOLD, 16, "center")
	else
		drawKeys(x + 24, y + height - 34, { { "Click", "throw" }, { "Mouse", "aim" }, { "A D", "step" }, { "Wheel", "curve" }, { "Right click", "pins" }, { "Backspace", "back" } })
	end
	local seconds = BowlingPlay.getTimeLeft()
	if seconds and seconds < 20 then
		SportUI.text(math.ceil(seconds) .. " s", 0, y - 52, screenWidth, 40, seconds < 10 and SportUI.BAD or SportUI.GOLD, 32, "center")
	end
end

local function drawTurnSign(lane)
	local x, y, z = Bowling.toWorld(lane.number, 0, -2.6, 2.3)
	local screenX, screenY = getScreenFromWorldPosition(x, y, z, 0.05)
	if not screenX then
		return
	end
	local label = "Your turn, lane " .. lane.number
	local width = dxGetTextWidth(label, 1, "default-bold") + 20
	dxDrawRectangle(screenX - width / 2, screenY - 12, width, 24, tocolor(16, 15, 28, 215))
	dxDrawRectangle(screenX - width / 2, screenY + 10, width, 2, tocolor(255, 95, 208))
	dxDrawText(label, screenX - width / 2, screenY - 12, screenX + width / 2, screenY + 10, tocolor(255, 255, 255), 1, "default-bold", "center", "center")
end

local function drawGame()
	local state, lane, entry = BowlingView.getOwn()
	if not state or state.phase == "waiting" then
		return
	end
	local now = getTickCount()
	local screenWidth = SportUI.start()
	local age = now - (lane.shownTick or 0)
	local isPlaying = BowlingPlay.isActive()
	local isTurn = state.phase == "playing" and state.players[state.turn] == entry
	local isOver = state.phase == "over"
	if isPlaying or age < (isOver and END_TIME or CARD_TIME) then
		local width, x = 860, (screenWidth - 860) / 2
		local rows = #state.players * 45
		SportUI.panel(x, 34, width, rows + (isOver and 62 or 26), 225)
		if isOver then
			SportUI.text(state.message or "The game is over", x + 16, 44, width - 32, 34, SportUI.GOLD, 24, "center")
		end
		drawCard(state, x + 14, isOver and 84 or 48, width - 28, 42, 18)
	elseif state.phase == "playing" then
		local turn = state.players[state.turn]
		local text = "Lane " .. lane.number .. ": " .. (isTurn and "your turn" or turn and turn.name .. "'s turn" or "")
		local width = SportUI.getTextWidth(text, 18) + 48
		SportUI.panel((screenWidth - width) / 2, 34, width, 44, 225)
		SportUI.text(text, (screenWidth - width) / 2, 36, width, 42, isTurn and SportUI.PINK or SportUI.WHITE, 18, "center")
	end
	local news = getNews(lane)
	if news then
		SportUI.text(news.text, 0, 400, screenWidth, 90, news.isGood and SportUI.GOLD or SportUI.WHITE, news.isGood and 64 or 40, "center")
	end
	if isPlaying then
		drawThrow(screenWidth, state)
	elseif isTurn and not lane.play then
		drawTurnSign(lane)
	end
end

addEventHandler("onClientPreRender", root, function()
	if BowlingView.isThere() then
		drawScreens()
	end
end)

addEventHandler("onClientRender", root, function()
	if BowlingView.isThere() then
		drawGame()
	end
end)
