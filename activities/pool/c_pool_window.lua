--[[
	The window to open a pool table or to join one, the score above, and the signs while playing.
]]

local BETS = { 0, 100, 500, 1000, 5000, 10000, 25000, 50000 }
local WIDTH, HEIGHT = 700, 560
local SCORE_DISTANCE = 7 -- metres, for the score of a table where others play

local window -- { view, kind, size, bet }

local function money(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function close()
	if window then
		window = nil
		showCursor(false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function open(view)
	if window or getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	window = { view = view, kind = "eight", size = 1, bet = 0 }
	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
end

local function send(name, ...)
	triggerServerEvent(name, resourceRoot, ...)
	playSoundFrontEnd(41)
end

---- To open a table

local function drawNew(x, y)
	SportUI.text("Pool", x + 36, y + 22, 300, 44, SportUI.WHITE, 30)
	SportUI.text("Choose a game for this table", x + 36, y + 62, 500, 24, SportUI.GRAY, 16)
	for index, kind in ipairs(Pool.KIND_ORDER) do
		local info = Pool.KINDS[kind]
		local left = x + 36 + (index - 1) * 212
		local isChosen = window.kind == kind
		local isHovered = SportUI.area(left, y + 104, 204, 138, function()
			window.kind = kind
		end)
		SportUI.box(left, y + 104, 204, 138, SportUI.WHITE, isChosen and 40 or isHovered and 30 or 16)
		SportUI.box(left, y + 239, 204, 3, isChosen and SportUI.PINK or SportUI.WHITE, isChosen and 255 or 30)
		SportUI.ball(kind == "eight" and 8 or kind == "nine" and 9 or 3, left + 26, y + 130, 11)
		SportUI.text(info.name, left + 48, y + 116, 150, 28, isChosen and SportUI.PINK or SportUI.WHITE, 20)
		SportUI.text(info.text, left + 14, y + 152, 178, 80, SportUI.GRAY, 15, "left", "top", true)
	end

	local isMatch = Pool.KINDS[window.kind].isMatch
	if isMatch then
		SportUI.text("Players", x + 36, y + 262, 200, 24, SportUI.GRAY, 15)
		for size = 1, 2 do
			SportUI.button(size == 1 and "1 against 1" or "2 against 2", x + 36 + (size - 1) * 160, y + 290, 152, 40, function()
				window.size = size
			end, window.size == size and "chosen")
		end
		SportUI.text("Bet of each player", x + 36, y + 348, 400, 24, SportUI.GRAY, 15)
		for index, bet in ipairs(BETS) do
			SportUI.button(bet == 0 and "No bet" or money(bet), x + 36 + (index - 1) * 79, y + 376, 74, 40, function()
				window.bet = bet
			end, window.bet == bet and "chosen", 14)
		end
		if window.bet > 0 then
			SportUI.text("The winners share " .. money(window.bet * window.size * 2) .. ". Whoever leaves loses the bet.", x + 36, y + 424, 628, 26, SportUI.GOLD, 15)
		end
	end
	if Hall.isInside(localPlayer) then
		SportUI.text("The table costs " .. money(Hall.POOL_PRICE) .. " for each game.", x + 36, y + 452, 628, 26, SportUI.GRAY, 15)
	end
	SportUI.button(isMatch and "Open the table" or "Start", x + 36, y + 488, 420, 46, function()
		send("pool:open", window.view.place, window.kind, window.size, isMatch and window.bet or 0)
		close()
	end, "main", 19)
	SportUI.button("Close", x + 468, y + 488, 196, 46, close)
end

---- To join, or to leave

local function drawGame(x, y, state)
	local isMember = select(2, PoolView.isShooter(state, localPlayer))
	SportUI.text(Pool.KINDS[state.kind].name, x + 36, y + 22, 400, 44, SportUI.WHITE, 30)
	SportUI.text(Pool.KINDS[state.kind].text, x + 36, y + 62, 628, 24, SportUI.GRAY, 16)
	SportUI.text(state.bet > 0 and "Bet: " .. money(state.bet) .. " each. The winners share " .. money(state.bet * state.size * 2) .. "." or "Without a bet",
		x + 36, y + 96, 628, 28, state.bet > 0 and SportUI.GOLD or SportUI.WHITE, 17)
	for team = 1, 2 do
		local left = x + 36 + (team - 1) * 320
		SportUI.box(left, y + 140, 308, 230, SportUI.WHITE, 14)
		SportUI.text("Team " .. team, left + 16, y + 148, 200, 34, team == 1 and SportUI.PINK or SportUI.BLUE, 18)
		local row = 0
		for _, entry in ipairs(state.players) do
			if entry.team == team then
				SportUI.text(entry.name, left + 16, y + 190 + row * 56, 276, 44, SportUI.WHITE, 19)
				row = row + 1
			end
		end
		if state.phase == "waiting" then
			for free = row, state.size - 1 do
				if isMember then
					SportUI.text("Free place", left + 16, y + 190 + free * 56, 276, 44, SportUI.GRAY, 17)
				else
					SportUI.button("Take this place", left + 16, y + 190 + free * 56, 276, 44, function()
						send("pool:join", state.key, team)
					end)
				end
			end
		end
	end
	SportUI.text(state.message or "", x + 36, y + 392, 628, 60, state.isBad and SportUI.BAD or SportUI.WHITE, 17, "left", "top", true)
	if isMember and state.phase ~= "over" then
		SportUI.button(state.phase == "playing" and state.bet > 0 and "Give up and lose the bet" or "Leave the game", x + 36, y + 488, 420, 46, function()
			send("pool:leave")
			close()
		end)
	end
	SportUI.button("Close", x + 468, y + 488, 196, 46, close)
end

---- The score

local function drawTeam(view, state, team, x, y, width, isRight)
	local names = {}
	for _, entry in ipairs(state.players) do
		if entry.team == team then
			table.insert(names, entry.name)
		end
	end
	local isTurn = state.phase == "playing" and state.team == team and not state.winner
	SportUI.text(table.concat(names, " & "), x, y + 12, width, 28, isTurn and (team == 1 and SportUI.PINK or SportUI.BLUE) or SportUI.WHITE, 18, isRight and "right" or "left")
	local group = state.groups[team]
	if state.kind ~= "eight" or state.phase == "waiting" then
		return
	elseif not group then
		SportUI.text("Open table", x, y + 40, width, 24, SportUI.GRAY, 14, isRight and "right" or "left")
		return
	end
	local first = group == "solids" and 1 or 9
	for index = 0, 7 do
		local number = index == 7 and 8 or first + index
		SportUI.ball(number, isRight and x + width - 10 - index * 25 or x + 10 + index * 25, y + 53, 9, view.balls[number] and 255 or 45)
	end
end

local function drawScore(view, screenWidth, info)
	local state = view.state
	local width = 820
	local x, y = (screenWidth - width) / 2, 18
	SportUI.panel(x, y, width, 78, 215)
	if state.kind == "practice" then
		local count = 0
		for number in pairs(view.balls) do
			count = count + (number ~= 0 and 1 or 0)
		end
		SportUI.text(state.players[1].name, x + 20, y + 12, 300, 28, SportUI.WHITE, 18)
		SportUI.text("Practice, " .. count .. " balls left", x + 20, y + 40, 400, 24, SportUI.GRAY, 15)
	else
		drawTeam(view, state, 1, x + 20, y, 300, false)
		drawTeam(view, state, 2, x + width - 320, y, 300, true)
		if state.kind == "nine" and state.phase ~= "waiting" then
			for number = 1, 9 do
				SportUI.ball(number, x + width / 2 - 100 + (number - 1) * 25, y + 53, 9, view.balls[number] and 255 or 45)
			end
		end
		local seconds = info and info.mode ~= "watch" and math.max(0, math.ceil(info.seconds))
		SportUI.text(seconds and seconds .. " s" or Pool.KINDS[state.kind].name, x + width / 2 - 80, y + 10, 160, 32,
			seconds and seconds <= 10 and SportUI.BAD or SportUI.WHITE, seconds and 22 or 17, "center")
	end
	if state.message and not view.isMoving then
		local textWidth = math.min(width, SportUI.getTextWidth(state.message, 16) + 40)
		SportUI.box((screenWidth - textWidth) / 2, y + 84, textWidth, 32, SportUI.DARK, 205)
		SportUI.text(state.message, (screenWidth - textWidth) / 2, y + 84, textWidth, 32, state.isBad and SportUI.BAD or SportUI.WHITE, 16, "center")
	end
end

---- Power, spin and the keys

local function drawTools(screenWidth, info)
	local state = info.view.state
	local x = screenWidth - 150
	if info.mode == "aim" then
		SportUI.panel(x, 420, 110, 420, 215)
		SportUI.text("Power", x, 430, 110, 24, SportUI.GRAY, 14, "center")
		SportUI.box(x + 43, 460, 24, 210, SportUI.WHITE, 24)
		local height = 210 * info.power
		SportUI.box(x + 43, 670 - height, 24, height, info.power > 0.8 and SportUI.BAD or info.power > 0.45 and SportUI.GOLD or SportUI.GOOD)
		SportUI.text("Spin", x, 690, 110, 24, SportUI.GRAY, 14, "center")
		SportUI.circle(x + 55, 768, 42, Pool.COLORS[0])
		SportUI.circle(x + 55 + info.side * 32, 768 - info.height * 32, 6, SportUI.BAD)
	end
	local hint
	if info.mode == "place" then
		hint = info.canPlace and "Move the mouse, and click to put the cue ball down" or "The cue ball can't lie here"
	elseif info.mode == "aim" then
		hint = info.isPulling and "Pull the mouse towards you for power, let go to shoot   |   Right click: not now"
			or "Mouse: aim   |   Shift: exact   |   Hold left click and pull back: shoot   |   Arrow keys: spin   |   Space: from above   |   Backspace: stand up"
		if not info.isPulling and state.kind == "practice" then
			hint = hint .. "   |   C: move the cue ball   |   R: all balls again"
		elseif not info.isPulling and info.hasPlaced then
			hint = hint .. "   |   Right click: move the cue ball"
		end
	end
	if hint then
		local width = SportUI.getTextWidth(hint, 15) + 44
		SportUI.box((screenWidth - width) / 2, 1022, width, 36, SportUI.DARK, 215)
		SportUI.text(hint, (screenWidth - width) / 2, 1022, width, 36, SportUI.WHITE, 15, "center")
	end
end

addEventHandler("onClientRender", root, function()
	local info = PoolPlay.getInfo()
	local view = info and info.view
	if not view and not window then
		local x, y, z = getElementPosition(localPlayer)
		local shortest = SCORE_DISTANCE
		for _, other in pairs(PoolView.views) do
			local distance = getDistanceBetweenPoints3D(x, y, z, other.place.x, other.place.y, other.place.z + 1)
			if other.state and other.state.phase ~= "waiting" and distance < shortest then
				view, shortest = other, distance
			end
		end
	end
	if not view and not window then
		return
	end
	local screenWidth = SportUI.start()
	if view and view.state then
		drawScore(view, screenWidth, info)
	end
	if info and view.state then
		drawTools(screenWidth, info)
	end
	if window then
		if PoolView.views[window.view.key] ~= window.view or isPedDead(localPlayer) then
			close()
			return
		end
		local x, y = (screenWidth - WIDTH) / 2, (1080 - HEIGHT) / 2
		SportUI.panel(x, y, WIDTH, HEIGHT)
		if window.view.state then
			drawGame(x, y, window.view.state)
		else
			drawNew(x, y)
		end
	end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if window and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if window and isDown and (key == "backspace" or key == "escape") and not isChatBoxInputActive() and not isConsoleActive() then
		cancelEvent()
		close()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, close)

---- "E" at a table

ParkPrompt.add(function(x, y, z)
	local view = not window and not PoolPlay.isActive() and PoolView.getNearest(x, y, z)
	if not view or view.isMoving then
		return nil
	end
	local state = view.state
	local isShooter, isMember = PoolView.isShooter(state, localPlayer)
	local text = "Play pool"
	local action = function()
		open(view)
	end
	if state and state.phase == "over" then
		return nil
	elseif state and state.phase == "playing" then
		if not isMember then
			return nil
		end
		text = isShooter and "Take your shot" or "Your game"
		if isShooter then
			action = function()
				PoolPlay.start(view)
			end
		end
	elseif state then
		text = isMember and "Waiting for others" or "Join: " .. Pool.KINDS[state.kind].name .. (state.bet > 0 and ", bet " .. money(state.bet) or "")
	end
	local place = view.place
	return { place.x, place.y, place.z + 1.15, text = text, radius = Pool.REACH, action = action }
end, true)
