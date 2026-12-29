--[[
	At the desk of the club house: starting or joining a round, the golf carts and the best rounds. Also the "E" prompts of
	the golf club.
]]

local REFRESH = 1500
local WIDTH, HEIGHT = 980, 640

local isOpen = false
local desk -- what the server knows, see sendDesk() in s_golf.lua
local askedTick = 0
local bet = 1

local function close()
	if isOpen then
		isOpen = false
		showCursor(false)
		setElementData(localPlayer, "exclusiveGUI", false, false)
	end
end

local function ask()
	askedTick = getTickCount()
	triggerServerEvent("golf:desk", resourceRoot)
end

local function open()
	if isOpen or getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	isOpen, desk = true, nil
	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
	ask()
end

addEvent("golf:desk", true)
addEventHandler("golf:desk", resourceRoot, function(content)
	desk = content
end)

local function send(event, value)
	return function()
		triggerServerEvent(event, resourceRoot, value)
		playSoundFrontEnd(41)
	end
end

local function money(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function drawRounds(x, y, width)
	SportUI.text("Play a round", x, y, width, 34, SportUI.TEAL, 22)
	SportUI.text("9 holes for 1 to " .. Golf.MAX_PLAYERS .. " players, " .. money(Golf.ROUND_PRICE) .. " each. Clubs and balls are included.", x, y + 32, width, 24, SportUI.GRAY, 15)
	local top = y + 72
	if not desk then
		SportUI.text("One moment...", x, top, width, 40, SportUI.GRAY, 17)
		return
	elseif desk.isPlaying then
		SportUI.text("Your round is running. /golf shows the scorecard.", x, top, width, 30, SportUI.WHITE, 17)
		SportUI.button("Leave the round", x, top + 46, 230, 44, send("golf:leave"))
		return
	end
	local hasOwn = false
	for index, round in ipairs(desk.waiting) do
		hasOwn = hasOwn or round.isOwn
		if index <= 5 then
			local line = top + (index - 1) * 58
			SportUI.box(x, line, width, 52, SportUI.WHITE, round.isOwn and 28 or 13)
			SportUI.text(table.concat(round.names, ", "), x + 16, line + 4, width - 250, 26, SportUI.WHITE, 17)
			SportUI.text(#round.names .. " of " .. Golf.MAX_PLAYERS .. (round.bet > 0 and ", bet " .. money(round.bet) .. " each" or ", no bet"), x + 16, line + 28, width - 250, 20, round.bet > 0 and SportUI.GOLD or SportUI.GRAY, 14)
			if round.isOwn then
				if round.isHost then
					SportUI.button("Start", x + width - 226, line + 8, 104, 36, send("golf:start"), "coral")
				end
				SportUI.button("Leave", x + width - 114, line + 8, 104, 36, send("golf:leave"))
			elseif #round.names < Golf.MAX_PLAYERS then
				SportUI.button("Join", x + width - 114, line + 8, 104, 36, send("golf:join", round.id), "coral")
			end
		end
	end
	if #desk.waiting == 0 then
		SportUI.box(x, top, width, 52, SportUI.WHITE, 10)
		SportUI.text("Nobody is waiting for players.", x + 16, top, width, 52, SportUI.GRAY, 16)
	end
	if not hasOwn then
		local line = y + HEIGHT - 238
		SportUI.text("Bet for each player, the best one gets everything:", x, line, width, 26, SportUI.GRAY, 15)
		local buttonWidth = (width - (#Golf.BETS - 1) * 8) / #Golf.BETS
		for index, amount in ipairs(Golf.BETS) do
			SportUI.button(amount == 0 and "No bet" or money(amount), x + (index - 1) * (buttonWidth + 8), line + 32, buttonWidth, 38, function()
				bet = index
				playSoundFrontEnd(41)
			end, bet == index and "chosen" or nil, 15)
		end
		SportUI.button("New round for " .. money(Golf.ROUND_PRICE + Golf.BETS[bet]), x, line + 82, width, 46, send("golf:create", bet), "coral", 18)
	else
		SportUI.text("Your friends can join here at the desk. Then press Start.", x, y + HEIGHT - 150, width, 26, SportUI.GRAY, 15)
	end
end

local function drawSide(x, y, width)
	SportUI.text("Golf cart", x, y, width, 34, SportUI.TEAL, 22)
	local minutes = desk and desk.cartMinutes
	SportUI.text(minutes and "You have a cart for " .. minutes .. " more minutes." or Golf.CART_MINUTES .. " minutes for " .. money(Golf.CART_PRICE) .. ". It stays on the island.", x, y + 32, width, 24, SportUI.GRAY, 15)
	SportUI.button(minutes and "Give it back" or "Rent a cart", x, y + 68, width, 44, send("golf:cart"), not minutes and "coral" or nil)
	SportUI.text("Driving range", x, y + 142, width, 34, SportUI.TEAL, 22)
	SportUI.text(Golf.BUCKET_BALLS .. " balls cost " .. money(Golf.BUCKET_PRICE) .. " at the machine beside the parking lot. The putting green is free.", x, y + 172, width, 48, SportUI.GRAY, 15, "left", "top", true)
	SportUI.text("Best rounds", x, y + 240, width, 34, SportUI.TEAL, 22)
	local records = desk and desk.records or {}
	for index = 1, 5 do
		local record = records[index]
		local line = y + 278 + (index - 1) * 34
		SportUI.box(x, line, width, 30, SportUI.WHITE, 11)
		SportUI.text(index, x + 10, line, 24, 30, SportUI.GOLD, 16)
		SportUI.text(record and record.name or "-", x + 38, line, width - 110, 30, record and SportUI.WHITE or SportUI.GRAY, 16)
		if record then
			SportUI.text(Golf.formatScore(record.score), x + width - 70, line, 58, 30, SportUI.TEAL, 17, "right")
		end
	end
end

local function isAtDesk()
	local x, y, z = getElementPosition(localPlayer)
	return getElementDimension(localPlayer) == 0 and getDistanceBetweenPoints3D(x, y, z, Golf.DESK.x, Golf.DESK.y, Golf.DESK.z) <= Golf.DESK.reach + 1.5
end

addEventHandler("onClientRender", root, function()
	if not isOpen then
		return
	elseif not isAtDesk() or isPedDead(localPlayer) then
		close()
		return
	elseif getTickCount() - askedTick > REFRESH then
		ask()
	end
	local x, y = (SportUI.start() - WIDTH) / 2, (1080 - HEIGHT) / 2
	SportUI.panel(x, y, WIDTH, HEIGHT, 242, SportUI.TEAL, SportUI.CORAL)
	SportUI.text(Golf.NAME, x + 36, y + 18, 600, 42, SportUI.WHITE, 29)
	SportUI.button("Close", x + WIDTH - 156, y + 22, 120, 38, close)
	drawRounds(x + 36, y + 84, 540)
	drawSide(x + 620, y + 84, 324)
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if isOpen and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if isOpen and isDown and (key == "backspace" or key == "escape") and not isChatBoxInputActive() and not isConsoleActive() then
		cancelEvent()
		close()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, close)

---- The prompts

local function addPrompt(find)
	ParkPrompt.add(function(x, y, z)
		if not GolfLand.isNear() or isOpen or GolfPlay.isActive() or getElementDimension(localPlayer) ~= 0 then
			return nil
		end
		return find(x, y, z)
	end, true)
end

local calm = { angle = 0, speed = 0 }

local function playBall(state, entry)
	local ball, hole = entry.ball, Golf.HOLES[entry.hole]
	local angle
	if ball.surface == "tee" then -- along the hole, not over the corner
		angle = hole.angle
	end
	GolfPlay.start({
		x = ball.x, y = ball.y, surface = ball.surface, cup = hole.cup, wind = state.winds[entry.hole], isRound = true, angle = angle,
		onHit = function(shot)
			triggerServerEvent("golf:hit", resourceRoot, shot)
		end,
	})
end

addPrompt(function()
	local place = Golf.DESK
	return { place.x - 1.6, place.y, place.z + 0.4, text = "Golf club", radius = place.reach, action = open }
end)

addPrompt(function(x, y)
	local state, entry = GolfHud.getRound()
	if not entry or state.phase ~= "playing" or entry.isDone or entry.isFlying then
		return nil
	elseif entry.ball then
		local ball = entry.ball
		local ground = Golf.getHeight(ball.x, ball.y)
		return { ball.x, ball.y, ground + 0.9, text = "Hit the ball", radius = 3.6, action = function()
			playBall(state, entry)
		end }
	end
	local tee = Golf.HOLES[entry.hole].tee
	return { tee[1], tee[2], tee[3] + 0.9, text = "Put your ball on the tee", radius = 5, action = function()
		triggerServerEvent("golf:tee", resourceRoot)
	end }
end)

addPrompt(function()
	local machine = Golf.MACHINE
	return { machine.x, machine.y, machine.z, text = Golf.BUCKET_BALLS .. " golf balls for " .. money(Golf.BUCKET_PRICE), radius = 2, action = function()
		triggerServerEvent("golf:bucket", resourceRoot)
	end }
end)

-- True if somebody else already stands there
local function isTaken(x, y)
	for _, player in ipairs(getElementsByType("player", root, true)) do
		if player ~= localPlayer then
			local otherX, otherY = getElementPosition(player)
			if Golf.getDistance(x, y, otherX, otherY) < 1.6 then
				return true
			end
		end
	end
	return false
end

local lastClub = 1

addPrompt(function(x, y)
	if GolfHud.getBucket() < 1 then
		return nil
	end
	for number, bay in ipairs(Golf.BAYS) do
		if Golf.getDistance(x, y, bay[1], bay[2]) < 3 and not isTaken(bay[1], bay[2] - 0.8) then
			return { bay[1] + 0.6, bay[2], bay[3] + 1, text = "Practice (" .. GolfHud.getBucket() .. " balls)", radius = 3.2, action = function()
				local info
				GolfPlay.start({
					x = bay[1], y = bay[2], z = bay[3], surface = "tee", wind = calm, angle = Golf.BAY_ANGLE, isRange = true, club = lastClub,
					onHit = function(shot)
						lastClub = shot.club
						triggerServerEvent("golf:practice", resourceRoot, shot, { bay = number })
					end,
				})
			end }
		end
	end
end)

addPrompt(function(x, y)
	local cup = Golf.PRACTICE_CUPS[1]
	if Golf.getDistance(x, y, cup[1], cup[2]) > 16 or Golf.getSurface(x, y) ~= "green" then
		return nil
	end
	return { x, y, Golf.getHeight(x, y) + 1, text = "Practice putting", radius = 2, action = function()
		-- the ball lies in front of the player, the cup is the one that is furthest away
		local _, _, rotation = getElementRotation(localPlayer)
		local ballX, ballY = x - math.sin(math.rad(rotation)) * 0.8, y + math.cos(math.rad(rotation)) * 0.8
		if Golf.getSurface(ballX, ballY) ~= "green" then
			ballX, ballY = x, y
		end
		local number, furthest = 1, 0
		for index, place in ipairs(Golf.PRACTICE_CUPS) do
			local distance = Golf.getDistance(ballX, ballY, place[1], place[2])
			if distance > furthest then
				number, furthest = index, distance
			end
		end
		GolfPlay.start({
			x = ballX, y = ballY, surface = "green", cup = Golf.PRACTICE_CUPS[number], wind = calm, isPuttingOnly = true,
			onHit = function(shot)
				triggerServerEvent("golf:practice", resourceRoot, shot, { x = ballX, y = ballY, cup = number })
			end,
		})
	end }
end)
