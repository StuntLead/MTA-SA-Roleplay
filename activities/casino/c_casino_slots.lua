-- The screen of the slot machines.

local SYMBOL_SIZE = 160 -- in the picture
local CELL = 190 -- on the screen
local REEL_HEIGHT = 330
local STOP_TIMES = { 1100, 1700, 2300 }

local bet = Casino.SLOT_BETS[1]
local reels, spinStart, lastWin
local stopped = 0

local function getRandomSymbol()
	return math.random(#Casino.SYMBOLS)
end

local function spin()
	if Play.state.phase == "idle" then
		triggerServerEvent("casino:spin", resourceRoot, bet)
	end
end

-- A symbol, cut off where it leaves the window of the reel
local function drawSymbol(symbol, x, y, windowTop, windowBottom)
	local from, to = math.max(y, windowTop), math.min(y + CELL, windowBottom)
	if to > from then
		local zoom = SYMBOL_SIZE / CELL
		UI.imagePart("symbols", x, from, CELL, to - from, (symbol - 1) * SYMBOL_SIZE, (from - y) * zoom, SYMBOL_SIZE, (to - from) * zoom)
	end
end

local function drawReel(index, x, y)
	local reel = reels[index]
	local position = #reel - 1 -- the symbol in the middle of the window
	if spinStart then
		local progress = math.min(1, (getTickCount() - spinStart) / STOP_TIMES[index])
		position = 2 + (#reel - 3) * (1 - (1 - progress) ^ 2)
	end
	UI.rect(x, y, 210, REEL_HEIGHT, tocolor(244, 240, 230))
	local first = math.floor(position) - 1
	for number = first, first + 3 do
		if reel[number] then
			drawSymbol(reel[number], x + 10, y + REEL_HEIGHT / 2 - CELL / 2 + (position - number) * CELL, y, y + REEL_HEIGHT)
		end
	end
	UI.rect(x, y, 210, 34, tocolor(0, 0, 0, 60))
	UI.rect(x, y + REEL_HEIGHT - 34, 210, 34, tocolor(0, 0, 0, 60))
end

Screens.slots = {
	onOpen = function()
		reels, spinStart, lastWin, stopped = {}, nil, nil, 3
		for index = 1, 3 do
			reels[index] = { getRandomSymbol(), getRandomSymbol(), getRandomSymbol() }
		end
	end,

	onState = function(old, state)
		if state.phase == "spin" and (old.phase ~= "spin" or old == state) then
			for index = 1, 3 do
				local reel, shown = {}, reels[index]
				for number = 1, 3 do
					reel[number] = shown[#shown - 3 + number]
				end
				for _ = 1, 10 + 7 * index do
					table.insert(reel, getRandomSymbol())
				end
				table.insert(reel, state.symbols[index])
				table.insert(reel, getRandomSymbol())
				reels[index] = reel
			end
			spinStart, lastWin, stopped = getTickCount(), nil, 0
			UI.sound("chip")
		elseif state.phase == "idle" and old.phase == "spin" then
			spinStart, stopped = nil, 3
			lastWin = old.payout
			if lastWin > 0 then
				UI.sound("win")
			end
		end
	end,

	onKey = function(key)
		if key == "space" or key == "enter" then
			spin()
		end
	end,

	draw = function()
		UI.dim(120)
		local x, y = 390, 200
		UI.panel(x, y, 1140, 660, tocolor(34, 22, 44))
		UI.header(x, y, 1140)
		for index = 1, 3 do
			drawReel(index, x + 30 + (index - 1) * 226, y + 90)
			if spinStart and stopped < index and getTickCount() - spinStart >= STOP_TIMES[index] then
				stopped = index
				UI.sound("tick")
			end
		end
		UI.rect(x + 22, y + 90 + REEL_HEIGHT / 2 - 2, 678, 4, tocolor(220, 40, 50, 150))

		local text, color = "Choose your bet and spin", UI.GREY
		if spinStart then
			text = "Good luck!"
		elseif lastWin and lastWin > 0 then
			text, color = "You get $" .. UI.money(lastWin), UI.GREEN
		elseif lastWin then
			text = "No win this time"
		end
		UI.text(text, x + 30, y + 434, 662, 50, 24, color, "center")

		local isIdle = Play.state.phase == "idle"
		UI.chips(Casino.SLOT_BETS, bet, x + 30, y + 510, function(value)
			if Play.state.phase == "idle" then
				bet = value
				UI.sound("chip")
			end
		end)
		UI.button("Spin for $" .. UI.money(bet), x + 482, y + 516, 210, 68, isIdle, spin, { 180, 40, 48 })
		UI.text("Space = spin, Esc = leave", x + 30, y + 606, 662, 30, 13, UI.GREY, "center")

		local tableX = x + 730
		UI.text("Three of a kind", tableX, y + 84, 380, 34, 18, UI.GOLD)
		for index = #Casino.SYMBOLS, 1, -1 do
			local symbol = Casino.SYMBOLS[index]
			local lineY = y + 122 + (#Casino.SYMBOLS - index) * 50
			for number = 0, 2 do
				UI.imagePart("symbols", tableX + number * 46, lineY + 3, 42, 42, (index - 1) * SYMBOL_SIZE, 0, SYMBOL_SIZE, SYMBOL_SIZE)
			end
			UI.text("$" .. UI.money(symbol.pays * bet), tableX + 150, lineY, 230, 48, 18, UI.WHITE, "right")
		end
		for number = 2, 1, -1 do
			local lineY = y + 482 + (2 - number) * 50
			for place = 0, number - 1 do
				UI.imagePart("symbols", tableX + place * 46, lineY + 3, 42, 42, (Casino.CHERRY - 1) * SYMBOL_SIZE, 0, SYMBOL_SIZE, SYMBOL_SIZE)
			end
			UI.text("$" .. UI.money(Casino.CHERRIES_PAY[number] * bet), tableX + 150, lineY, 230, 48, 18, UI.WHITE, "right")
		end
		UI.text("Cherries count on every reel", tableX, y + 590, 380, 30, 13, UI.GREY)
	end,
}
