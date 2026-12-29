--[[
	The display during a round and on the driving range: the hole from above, the wind, the swing bar, the scorecard.
	It also knows the state of the own round, which the server sends after everything that happens.
]]

GolfHud = {}

local MAP_FILE, ARROW_FILE = "golf/map.png", "golf/arrow.png"
local MAP_WIDTH, MAP_HEIGHT = 250, 290
local NEWS_TIME = 5000
local CARD_TIME = 8000 -- the scorecard after each hole
local END_TIME = 20000 -- and after the round

local state -- of the round, see send() in s_golf.lua
local own -- the entry of the player in it
local bucket = 0 -- balls for the driving range
local mapTarget
local news -- { title =, text =, rgb =, tick = }
local cardUntil = 0
local isCardOpen = false
local ended -- the last state of a round that is over: { state =, own =, tick = }

local function getHole()
	return own and not own.isDone and Golf.HOLES[own.hole] or nil
end

function GolfHud.getRound()
	return state, own
end

function GolfHud.getBucket()
	return bucket
end

local function getScore(entry)
	local score, strokes = 0, 0
	for hole, count in ipairs(entry.scores) do
		score, strokes = score + count - Golf.HOLES[hole].par, strokes + count
	end
	return score, strokes
end

local function announce(title, text, rgb)
	news = { title = title, text = text, rgb = rgb or SportUI.WHITE, tick = getTickCount() }
end

---- From the server

addEvent("golf:state", true)
addEventHandler("golf:state", resourceRoot, function(new)
	local last = state
	if not new and last and last.phase == "over" and own then
		ended = { state = last, own = own, tick = getTickCount() }
	end
	state, own = new or nil, nil
	if state then
		ended = nil
		for _, entry in ipairs(state.players) do
			if entry.player == localPlayer then
				own = entry
			end
		end
		if state.phase == "playing" and (not last or last.phase ~= "playing") then
			announce("Hole 1", Golf.HOLES[1].name, SportUI.TEAL)
		end
	else
		isCardOpen, cardUntil = false, 0
		local info = GolfPlay.getInfo()
		if info and info.isRound and info.mode ~= "watch" then -- a ball that still rolls can be seen until it stops
			GolfPlay.stop()
		end
	end
end)

addEvent("golf:balls", true)
addEventHandler("golf:balls", resourceRoot, function(count)
	bucket = tonumber(count) or 0
end)

addEvent("golf:landed", true)
addEventHandler("golf:landed", resourceRoot, function(surface, distance, note)
	local where = Golf.SURFACES[surface] and Golf.SURFACES[surface].name or "Ground"
	local rest = distance < 10 and string.format("%.1f m to the hole", distance) or math.floor(distance + 0.5) .. " m to the hole"
	if note == "water" then
		announce("Water", "One stroke more. " .. rest, SportUI.BAD)
	elseif note == "out" then
		announce("Out of bounds", "One stroke more, play again from the same place", SportUI.BAD)
	else
		announce(where, rest, (surface == "bunker" or surface == "wild" or surface == "sand") and SportUI.GOLD or SportUI.WHITE)
	end
end)

addEvent("golf:holeEnd", true)
addEventHandler("golf:holeEnd", resourceRoot, function(hole, strokes, isIn)
	local par = Golf.HOLES[hole].par
	local difference = strokes - par
	if isIn then
		announce(Golf.getResultName(strokes, par) .. (difference < 0 and "!" or ""), "Hole " .. hole .. " in " .. strokes .. (strokes == 1 and " stroke" or " strokes"),
			difference < 0 and SportUI.GOOD or difference == 0 and SportUI.WHITE or SportUI.GOLD)
		if difference < 0 then
			playSoundFrontEnd(44)
		end
	else
		announce("Ball picked up", "On to the next hole", SportUI.GOLD)
	end
	cardUntil = getTickCount() + CARD_TIME
end)

---- The hole from above, turned so that the way goes up

local function drawMap(left, top, scale)
	local hole = getHole()
	mapTarget = mapTarget or dxCreateRenderTarget(MAP_WIDTH * 2, MAP_HEIGHT * 2, false)
	if not mapTarget then
		return
	end
	local width, height = MAP_WIDTH * 2, MAP_HEIGHT * 2
	local tee, cup = hole.tee, hole.cup
	local angle = math.atan2(cup[2] - tee[2], cup[1] - tee[1])
	local cos, sin = math.cos(angle), math.sin(angle)
	local zoom = math.min(2.6, (height - 110) / Golf.getDistance(tee[1], tee[2], cup[1], cup[2]))
	local middleX, middleY = (tee[1] + cup[1]) / 2, (tee[2] + cup[2]) / 2
	local function toMap(x, y)
		local dx, dy = x - middleX, y - middleY
		return width / 2 + (dx * sin - dy * cos) * zoom, height / 2 - (dx * cos + dy * sin) * zoom
	end
	dxSetRenderTarget(mapTarget, true)
	dxDrawRectangle(0, 0, width, height, tocolor(38, 134, 150))
	local map = Golf.MAP
	local imageX, imageY = width / 2 - (middleX - map.x) * zoom, height / 2 - (map.y + map.height - middleY) * zoom
	local imageWidth, imageHeight = map.width * zoom, map.height * zoom
	dxDrawImage(imageX, imageY, imageWidth, imageHeight, MAP_FILE, math.deg(angle) - 90, width / 2 - (imageX + imageWidth / 2), height / 2 - (imageY + imageHeight / 2))
	local info = GolfPlay.getInfo()
	if info and info.isRound then
		local reach = GolfPlay.getReach()
		local fromX, fromY = toMap(info.x, info.y)
		local toX, toY = toMap(info.x + math.cos(info.angle) * reach, info.y + math.sin(info.angle) * reach)
		dxDrawLine(fromX, fromY, toX, toY, tocolor(255, 255, 255, 200), 3)
		dxDrawCircle(toX, toY, 9, 0, 360, tocolor(255, 137, 116, 200), tocolor(255, 137, 116, 90), 16)
	end
	local cupX, cupY = toMap(cup[1], cup[2])
	dxDrawLine(cupX, cupY, cupX, cupY - 30, tocolor(255, 255, 255), 3)
	dxDrawRectangle(cupX, cupY - 30, 20, 13, tocolor(216, 52, 47))
	for _, entry in ipairs(state.players) do
		if entry.ball and entry.hole == own.hole then
			local x, y = entry.ball.x, entry.ball.y
			if entry.isFlying and isElement(entry.ball.element) then
				x, y = getElementPosition(entry.ball.element)
			end
			local ballX, ballY = toMap(x, y)
			dxDrawCircle(ballX, ballY, 8, 0, 360, tocolor(20, 30, 34), tocolor(20, 30, 34), 14)
			dxDrawCircle(ballX, ballY, 6, 0, 360, entry == own and tocolor(255, 255, 255) or tocolor(255, 205, 95), entry == own and tocolor(255, 255, 255) or tocolor(255, 205, 95), 14)
		end
	end
	local x, y = getElementPosition(localPlayer)
	local playerX, playerY = toMap(x, y)
	dxDrawCircle(playerX, playerY, 5, 0, 360, tocolor(95, 215, 255), tocolor(95, 215, 255), 12)
	dxSetRenderTarget()
	dxDrawImage(left * scale, top * scale, MAP_WIDTH * scale, MAP_HEIGHT * scale, mapTarget)
end

local function getViewAngle()
	local x, y, _, lookX, lookY = getCameraMatrix()
	return math.atan2(lookY - y, lookX - x)
end

local function drawWind(wind, x, y, size, scale)
	dxDrawImage(x * scale, y * scale, size * scale, size * scale, ARROW_FILE, math.deg(getViewAngle() - wind.angle), 0, 0,
		tocolor(255, 255, 255, wind.speed < 0.5 and 70 or 255))
end

local function drawRound(screenWidth, scale)
	local hole = getHole()
	if not hole then
		return
	end
	local x, y = screenWidth - MAP_WIDTH - 44, 250
	SportUI.panel(x, y, MAP_WIDTH + 24, MAP_HEIGHT + 132 + #state.players * 24, 225, SportUI.TEAL, SportUI.CORAL)
	SportUI.text(own.hole, x + 14, y + 8, 40, 48, SportUI.TEAL, 38)
	local offset = 24 + SportUI.getTextWidth(own.hole, 38)
	SportUI.text(hole.name, x + offset, y + 10, MAP_WIDTH - offset + 14, 24, SportUI.WHITE, 18)
	SportUI.text("Par " .. hole.par .. "   " .. hole.length .. " m", x + offset, y + 32, 160, 20, SportUI.GRAY, 15)
	drawMap(x + 12, y + 62, scale)
	local wind = state.winds[own.hole]
	local bottom = y + 62 + MAP_HEIGHT + 8
	drawWind(wind, x + 14, bottom, 38, scale)
	SportUI.text(string.format("Wind %.1f m/s", wind.speed), x + 60, bottom, 130, 38, SportUI.WHITE, 16)
	SportUI.text("Stroke " .. own.strokes + (own.isFlying and 0 or 1), x + 150, bottom, MAP_WIDTH - 140, 38, SportUI.GOLD, 16, "right")
	for index, entry in ipairs(state.players) do
		local top = bottom + 40 + (index - 1) * 24
		SportUI.text(entry.name, x + 14, top, 160, 22, entry == own and SportUI.WHITE or SportUI.GRAY, 15)
		SportUI.text(entry.isDone and "done" or "hole " .. entry.hole, x + 150, top, 60, 22, SportUI.GRAY, 14, "right")
		SportUI.text(Golf.formatScore((getScore(entry))), x + 214, top, MAP_WIDTH - 204, 22, SportUI.TEAL, 16, "right")
	end
end

---- The swing

local function drawKeys(x, y, list)
	for _, entry in ipairs(list) do
		local keyWidth = SportUI.getTextWidth(entry[1], 13) + 14
		SportUI.box(x, y, keyWidth, 22, SportUI.WHITE, 34)
		SportUI.text(entry[1], x, y, keyWidth, 22, SportUI.WHITE, 13, "center")
		SportUI.text(entry[2], x + keyWidth + 7, y, 200, 22, SportUI.GRAY, 14)
		x = x + keyWidth + 7 + SportUI.getTextWidth(entry[2], 14) + 20
	end
end

local function formatMetres(distance)
	return distance < 10 and string.format("%.1f m", distance) or math.floor(distance + 0.5) .. " m"
end

local function drawSwing(screenWidth)
	local info = GolfPlay.getInfo()
	if not info or info.mode == "watch" then
		return
	end
	local club = Golf.CLUBS[info.club]
	local width, height = 760, 172
	local x, y = (screenWidth - width) / 2, 1080 - height - 46
	SportUI.panel(x, y, width, height, 225, SportUI.TEAL, SportUI.CORAL)
	SportUI.text(club.name, x + 24, y + 12, 240, 30, SportUI.WHITE, 22)
	local reach = GolfPlay.getReach()
	local power = Golf.getPower(club, info.surface)
	local lie = Golf.SURFACES[info.surface]
	SportUI.text(lie.name .. (power < 1 and "  " .. math.floor(power * 100 + 0.5) .. "% power" or ""), x + 24, y + 40, 260, 22, power < 0.8 and SportUI.GOLD or SportUI.GRAY, 15)
	if info.cup then
		SportUI.text(formatMetres(GolfPlay.getDistance()), x + 260, y + 10, 240, 34, SportUI.TEAL, 27, "center")
		local up = Golf.getHeight(info.cup[1], info.cup[2]) - Golf.getHeight(info.x, info.y)
		local step = club.isPutter and "%.2f m " or "%.1f m "
		SportUI.text("to the hole, " .. string.format(step, math.abs(up)) .. (up >= 0 and "up" or "down"), x + 260, y + 41, 240, 20, SportUI.GRAY, 14, "center")
	else
		SportUI.text(bucket .. (bucket == 1 and " ball" or " balls") .. " left", x + 260, y + 14, 240, 34, SportUI.TEAL, 24, "center")
	end
	if info.wind and info.wind.speed > 0 then
		SportUI.text(string.format("Wind %.1f m/s", info.wind.speed), x + 520, y + 12, 170, 40, SportUI.WHITE, 16, "right")
		local _, screenHeight = guiGetScreenSize()
		drawWind(info.wind, x + 700, y + 12, 40, screenHeight / 1080)
	end

	-- the bar: the line of the hit is at zero
	local left, barWidth, top = x + 24, width - 48, y + 76
	local zero = left + barWidth * 0.12
	local length = barWidth * 0.88
	SportUI.box(left, top, barWidth, 34, SportUI.WHITE, 26)
	SportUI.box(zero - length * 0.11, top, length * 0.22, 34, SportUI.TEAL, 40)
	SportUI.box(zero - length * 0.016, top, length * 0.032, 34, SportUI.TEAL, 150)
	for part = 1, 4 do
		SportUI.box(zero + length * part / 4 - 1, top, 2, 34, SportUI.WHITE, 60)
		SportUI.text(formatMetres(reach * part / 4), zero + length * part / 4 - 84, top + 35, 80, 18, SportUI.GRAY, 13, "right")
	end
	if info.cup then
		local wanted = GolfPlay.getDistance() / reach
		if wanted <= 1.001 then
			SportUI.box(zero + length * wanted - 1, top - 9, 3, 43, SportUI.CORAL)
			SportUI.box(zero + length * wanted + 2, top - 9, 13, 8, SportUI.CORAL)
		end
	end
	local mark = GolfPlay.getMark()
	if info.power then
		SportUI.box(zero, top + 8, length * info.power, 18, SportUI.CORAL, 130)
		SportUI.box(zero + length * info.power - 2, top - 4, 4, 42, SportUI.WHITE)
	end
	if mark then
		SportUI.box(zero + length * math.max(-0.12, math.min(1, mark)) - 3, top - 7, 6, 48, SportUI.GOLD)
	elseif info.mode == "sent" and info.side then
		SportUI.box(zero + length * info.side * 0.11 - 3, top - 7, 6, 48, info.side == 0 and SportUI.GOOD or SportUI.GOLD)
	end
	SportUI.box(zero - 1, top - 4, 3, 42, SportUI.WHITE)
	if info.mode == "swing" then
		SportUI.text(info.power and "Click on the line" or "Click for the power", x, y + height - 32, width, 24, SportUI.WHITE, 16, "center")
	elseif info.mode == "sent" then
		SportUI.text(info.side == 0 and "Perfect!" or info.side > 0 and "A little early: to the right" or "A little late: to the left", x, y + height - 32, width, 24, info.side == 0 and SportUI.GOOD or SportUI.GOLD, 16, "center")
	else
		local list = { { "Click", "swing" }, { "Mouse", "aim" }, { "A D", "turn" }, { "Wheel", "club" }, { "Right click", "look" }, { "Backspace", "back" } }
		if info.isPuttingOnly then
			table.remove(list, 4)
		end
		drawKeys(x + 24, y + height - 32, list)
	end
end

-- How far the ball of the driving range has come
local function drawFlight(screenWidth)
	local info = GolfPlay.getInfo()
	local flight = info and info.mode == "watch" and info.flight
	if not flight or not flight.hasStarted then
		return
	end
	local distance = Golf.getDistance(flight.x, flight.y, info.x, info.y)
	SportUI.text(formatMetres(distance), 0, 860, screenWidth, 60, SportUI.WHITE, 44, "center")
	if flight.isFinished and not info.isRound then
		local text = flight.result.isIn and "In the hole!" or string.format("%d m through the air", flight.result.carry)
		for _, target in ipairs(Golf.TARGETS) do
			if info.isRange and Golf.getDistance(flight.x, flight.y, target[1], target[2]) < 8 and flight.result.surface == "green" then
				text = "On the green at " .. target[3] .. " m!"
			end
		end
		if not flight.isPutter or flight.result.isIn then
			SportUI.text(text, 0, 912, screenWidth, 30, SportUI.TEAL, 20, "center")
		end
	end
end

---- Where to go

local function drawPlace(x, y, z, text)
	local screenX, screenY = getScreenFromWorldPosition(x, y, z, 0.05)
	if not screenX then
		return
	end
	local playerX, playerY = getElementPosition(localPlayer)
	local distance = Golf.getDistance(playerX, playerY, x, y)
	local label = text .. "  " .. math.floor(distance + 0.5) .. " m"
	local width = dxGetTextWidth(label, 1, "default-bold") + 18
	GolfView.drawLine(x, y, z - 2.6, x, y, z - 0.2, tocolor(255, 137, 116, 200), 3)
	dxDrawRectangle(screenX - width / 2, screenY - 11, width, 22, tocolor(16, 15, 28, 215))
	dxDrawRectangle(screenX - width / 2, screenY + 9, width, 2, tocolor(255, 137, 116))
	dxDrawText(label, screenX - width / 2, screenY - 11, screenX + width / 2, screenY + 10, tocolor(255, 255, 255), 1, "default-bold", "center", "center")
end

local function drawWay()
	local hole = getHole()
	if not hole or GolfPlay.isActive() then
		return
	elseif own.ball then
		if not own.isFlying then
			local x, y = own.ball.x, own.ball.y
			drawPlace(x, y, Golf.getHeight(x, y) + 2.7, "Your ball")
		end
	else
		drawPlace(hole.tee[1], hole.tee[2], hole.tee[3] + 2.9, "Tee " .. own.hole)
	end
end

---- The scorecard

local function drawCard(screenWidth, state, own)
	local width, height = 900, 178 + #state.players * 46
	local x, y = (screenWidth - width) / 2, 130
	SportUI.panel(x, y, width, height, 240, SportUI.TEAL, SportUI.CORAL)
	SportUI.text(Golf.NAME, x + 30, y + 16, 500, 34, SportUI.WHITE, 24)
	if state.bet > 0 then
		SportUI.text("Bet $" .. exports.global:formatMoney(state.bet) .. " each", x + width - 330, y + 16, 300, 34, SportUI.GOLD, 17, "right")
	end
	local first, column = x + 290, 54
	SportUI.text("Hole", x + 30, y + 64, 200, 30, SportUI.GRAY, 15)
	SportUI.text("Par", x + 30, y + 94, 200, 30, SportUI.GRAY, 15)
	local par = 0
	for hole, data in ipairs(Golf.HOLES) do
		SportUI.text(hole, first + (hole - 1) * column, y + 64, column, 30, SportUI.TEAL, 18, "center")
		SportUI.text(data.par, first + (hole - 1) * column, y + 94, column, 30, SportUI.GRAY, 16, "center")
		par = par + data.par
	end
	SportUI.text("Total", first + 9 * column, y + 64, 110, 30, SportUI.TEAL, 16, "center")
	SportUI.text(par, first + 9 * column, y + 94, 110, 30, SportUI.GRAY, 16, "center")
	for index, entry in ipairs(state.players) do
		local top = y + 132 + (index - 1) * 46
		SportUI.box(x + 20, top, width - 40, 40, SportUI.WHITE, entry == own and 26 or 12)
		SportUI.text(entry.name, x + 34, top, 245, 40, SportUI.WHITE, 18)
		for hole, data in ipairs(Golf.HOLES) do
			local strokes = entry.scores[hole]
			if strokes then
				local difference = strokes - data.par
				SportUI.text(strokes, first + (hole - 1) * column, top, column, 40, difference < 0 and SportUI.GOOD or difference == 0 and SportUI.WHITE or SportUI.GOLD, 19, "center")
			elseif hole == entry.hole and not entry.isDone then
				SportUI.text(entry.strokes > 0 and entry.strokes or "-", first + (hole - 1) * column, top, column, 40, SportUI.GRAY, 16, "center")
			end
		end
		local score, strokes = getScore(entry)
		SportUI.text(strokes .. "  (" .. Golf.formatScore(score) .. ")", first + 9 * column, top, 110, 40, SportUI.WHITE, 18, "center")
	end
	SportUI.text(state.phase == "over" and "The round is over" or "/golf shows or hides the scorecard", x + 30, y + height - 38, 500, 26, SportUI.GRAY, 14)
end

local function isCardShown()
	return isCardOpen or getTickCount() < cardUntil and not GolfPlay.isActive()
end

local function drawNews(screenWidth)
	local age = getTickCount() - news.tick
	if age > NEWS_TIME then
		news = nil
		return
	end
	local alpha = 255 * math.min(1, age / 200, (NEWS_TIME - age) / 700)
	SportUI.text(news.title, 0, 742, screenWidth, 62, news.rgb, 46, "center", "center", false, alpha)
	SportUI.text(news.text, 0, 800, screenWidth, 34, SportUI.WHITE, 21, "center", "center", false, alpha)
end

addEventHandler("onClientRender", root, function()
	local isPlaying = state and state.phase ~= "waiting" and own
	if ended and getTickCount() - ended.tick > END_TIME then
		ended = nil
	end
	if not isPlaying and not GolfPlay.isActive() and not news and not ended then
		return
	end
	local screenWidth = SportUI.start()
	local _, screenHeight = guiGetScreenSize()
	if isPlaying then
		drawWay()
		drawRound(screenWidth, screenHeight / 1080)
		if isCardShown() then
			drawCard(screenWidth, state, own)
		end
	elseif ended and not GolfPlay.isActive() then
		drawCard(screenWidth, ended.state, ended.own)
	end
	drawSwing(screenWidth)
	drawFlight(screenWidth)
	local info = GolfPlay.getInfo()
	if news and (not info or info.mode == "watch") then
		drawNews(screenWidth)
	end
end)

---- /golf

local wayBlip

addCommandHandler("golf", function()
	if state and state.phase ~= "waiting" and own then
		isCardOpen, cardUntil = not isCardShown(), 0
		return
	elseif ended then
		ended = nil
		return
	end
	outputChatBox(Golf.NAME .. ": it has its own island beside Verdant Bluffs in Los Santos. The gate with the turquoise sign is on the coast road, it is on your map now.", 120, 230, 130)
	outputChatBox("Ask " .. Golf.DESK.name .. " in the club house for a round, or buy balls for the driving range.", 120, 230, 130)
	if not isElement(wayBlip) then
		wayBlip = createBlip(1030, -2290, 13, 41)
		setTimer(function()
			if isElement(wayBlip) then
				destroyElement(wayBlip)
			end
		end, 5 * 60000, 1)
	end
end)
