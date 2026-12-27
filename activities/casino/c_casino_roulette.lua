-- The screen of the roulette tables.

local WHEEL_SIZE = 400
local PICTURE_SIZE = 640
local ROLL_TIME = 6600
local CELL_W, CELL_H, ROW_H = 76, 84, 64
local RED, BLACK, GREEN = tocolor(186, 24, 32), tocolor(24, 24, 28), tocolor(16, 128, 62)
local LINE = tocolor(235, 225, 190)

local cells = {} -- { key, x, y, w, h, color, text }, from the corner of the numbers
local pockets = {} -- [number] = its place on the wheel in degrees
for index, number in ipairs(Casino.ROULETTE_ORDER) do
	pockets[number] = (index - 1) * 360 / #Casino.ROULETTE_ORDER
end

local function getColor(number)
	return number == 0 and GREEN or Casino.RED[number] and RED or BLACK
end

local function addCell(key, x, y, w, h, text, color)
	table.insert(cells, { key = key, x = x, y = y, w = w, h = h, text = text, color = color })
end

addCell("n0", -64, 0, 64, 3 * CELL_H, "0", GREEN)
for number = 1, 36 do
	addCell("n" .. number, math.floor((number - 1) / 3) * CELL_W, (2 - (number - 1) % 3) * CELL_H, CELL_W, CELL_H, tostring(number), getColor(number))
end
for index = 1, 3 do
	addCell("column" .. index, 12 * CELL_W, (3 - index) * CELL_H, 84, CELL_H, "2 to 1")
	addCell("dozen" .. index, (index - 1) * 4 * CELL_W, 3 * CELL_H, 4 * CELL_W, ROW_H, ({ "1st 12", "2nd 12", "3rd 12" })[index])
end
for index, spot in ipairs({ { "low", "1 to 18" }, { "even", "Even" }, { "red", "Red", RED }, { "black", "Black", BLACK }, { "odd", "Odd" }, { "high", "19 to 36" } }) do
	addCell(spot[1], (index - 1) * 2 * CELL_W, 3 * CELL_H + ROW_H, 2 * CELL_W, ROW_H, spot[2], spot[3])
end

local function drawWheel(centerX, centerY)
	local state = Play.state
	local wheelAngle = (getTickCount() / 50) % 360
	UI.image("roulette", centerX - WHEEL_SIZE / 2, centerY - WHEEL_SIZE / 2, WHEEL_SIZE, WHEEL_SIZE, wheelAngle)
	local result = state.result or state.history[1]
	if not result then
		return
	end
	local progress = 1
	if state.phase == "spin" then
		progress = math.min(1, math.max(0, (Casino.ROUND.roulette.spin - (Play.ends - getTickCount())) / ROLL_TIME))
	end
	local angle = math.rad(wheelAngle + pockets[result] - 360 * 7 * (1 - progress) ^ 2)
	local fall = math.max(0, (progress - 0.65) / 0.35) -- the ball leaves the edge and jumps a little
	local radius = 290 - 97 * fall + 26 * math.abs(math.sin(fall * math.pi * 3)) * (1 - fall)
	radius = radius * WHEEL_SIZE / PICTURE_SIZE
	UI.image("ball", centerX + math.sin(angle) * radius - 9, centerY - math.cos(angle) * radius - 9, 18, 18)
end

local function getResultText()
	local number = Play.state.result
	return number and (number == 0 and "0" or number .. (Casino.RED[number] and " red" or " black")) or ""
end

Screens.roulette = {
	onOpen = Bets.open,

	onState = function(old, state)
		Bets.onState()
		if state.phase == "result" and old.phase == "spin" then
			local mine = Bets.getMine()
			UI.sound(mine and mine.payout > 0 and "win" or "tick")
		elseif #state.bets > #old.bets then
			UI.sound("chip")
		end
	end,

	onKey = Bets.onKey,

	draw = function()
		UI.dim(120)
		local x, y = 160, 110
		UI.panel(x, y, 1600, 830)
		UI.header(x, y, 1600)
		drawWheel(x + 230, y + 300)

		-- The table. The numbers that belong to the place under the cursor are lit up.
		local state = Play.state
		local gridX, gridY = x + 528, y + 90
		local hovered
		for _, cell in ipairs(cells) do
			if UI.isOver(gridX + cell.x, gridY + cell.y, cell.w, cell.h) then
				hovered = cell
			end
		end
		local wins = hovered and Casino.SPOTS.roulette[hovered.key].wins
		for index, cell in ipairs(cells) do
			local cellX, cellY = gridX + cell.x, gridY + cell.y
			local number = index <= 37 and index - 1
			if cell.color then
				UI.rect(cellX, cellY, cell.w, cell.h, cell.color)
			end
			if hovered == cell or (number and wins and wins[number]) then
				UI.rect(cellX, cellY, cell.w, cell.h, tocolor(255, 255, 255, 60))
			end
			UI.frame(cellX, cellY, cell.w, cell.h, LINE)
			UI.text(cell.text, cellX, cellY, cell.w, cell.h, number and 20 or 16, UI.WHITE, "center")
			if state.phase == "result" and Casino.SPOTS.roulette[cell.key].wins[state.result] then
				UI.frame(cellX, cellY, cell.w, cell.h, number and UI.GOLD or tocolor(255, 206, 90, 150), number and 7 or 4)
			end
			Bets.area(cell.key, cellX, cellY, cell.w, cell.h)
		end
		for index, cell in ipairs(cells) do
			local side = index <= 37 and 0.5 or cell.w > 100 and 0.82 or 0.7 -- next to the words, on top of the numbers
			Bets.drawChips(cell.key, gridX + cell.x + cell.w * side, gridY + cell.y + cell.h / 2, 48)
		end

		local status, color = Bets.getStatus(getResultText(), "The wheel spins")
		UI.text(status, x + 464, y + 482, 1100, 44, 20, color)
		if state.phase == "bet" then
			UI.timeBar(x + 464, y + 526, 1060, Casino.ROUND.roulette.bet)
		end
		Bets.drawControls(x + 464, y + 548)
		UI.text(("Left click adds a chip, right click takes it back. One number: up to $%s. All bets together: up to $%s."):format(
			UI.money(Play.game.limits.number), UI.money(Play.game.limits.max)), x + 464, y + 636, 1100, 28, 13, UI.GREY)
		Bets.drawPlayers(x + 464, y + 676, 1076, 2)

		UI.text("Last numbers", x + 30, y + 540, 400, 30, 14, UI.GREY)
		for index, number in ipairs(state.history) do
			local cellX, cellY = x + 30 + (index - 1) % 6 * 66, y + 576 + math.floor((index - 1) / 6) * 56
			UI.rect(cellX, cellY, 60, 48, getColor(number))
			UI.text(number, cellX, cellY, 60, 48, 18, UI.WHITE, "center")
		end
	end,
}
