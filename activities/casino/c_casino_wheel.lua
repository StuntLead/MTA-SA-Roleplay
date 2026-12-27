-- The screen of the wheels of fortune: the camera looks at the real wheel, the bets are below it.

local CAMERA_DISTANCE, CAMERA_HEIGHT = 4, 1.4
local CARD_W = 238

local function setCamera()
	local game = Play.game
	local x, y = Casino.getOffsetPosition(game, 0, -0.2)
	local cameraX, cameraY = Casino.getOffsetPosition(game, 0, -CAMERA_DISTANCE)
	local cameraZ = game.z + CAMERA_HEIGHT
	local isHit, hitX, hitY, hitZ = processLineOfSight(x, y, game.z, cameraX, cameraY, cameraZ, true, false, false, false, false)
	local part = 1
	if isHit then -- a wall or the ceiling: stay in front of it, and look wider
		part = math.max(0.4, getDistanceBetweenPoints3D(x, y, game.z, hitX, hitY, hitZ) / getDistanceBetweenPoints3D(x, y, game.z, cameraX, cameraY, cameraZ) - 0.08)
		cameraX, cameraY, cameraZ = x + (cameraX - x) * part, y + (cameraY - y) * part, game.z + (cameraZ - game.z) * part
	end
	local fov = math.min(110, math.deg(2 * math.atan(math.tan(math.rad(35)) / part)))
	setCameraMatrix(cameraX, cameraY, cameraZ, x, y, game.z - 0.5, 0, fov)
end

local function getColor(part)
	return Casino.WHEEL_COLORS[Casino.WHEEL_PARTS[part]]
end

Screens.wheel = {
	onOpen = function()
		Bets.open()
		setCamera()
	end,

	onClose = function()
		setCameraTarget(localPlayer)
	end,

	onState = function(old, state)
		Bets.onState()
		if state.phase == "result" and old.phase == "spin" then
			local mine = Bets.getMine()
			if mine and mine.payout > 0 then
				UI.sound("win")
			end
		elseif #state.bets > #old.bets then
			UI.sound("chip")
		end
	end,

	onKey = Bets.onKey,

	draw = function()
		local state = Play.state
		local x, y = 210, 690
		UI.panel(x, y, 1500, 366, tocolor(30, 26, 40, 245))
		UI.header(x, y, 1500)

		for index, color in ipairs(Casino.WHEEL_COLORS) do
			local key = "color" .. index
			local cardX, cardY = x + 24 + (index - 1) * (CARD_W + 5), y + 66
			local red, green, blue = unpack(color.color)
			local isWinner = state.phase == "result" and Casino.WHEEL_PARTS[state.result] == index
			UI.rect(cardX, cardY, CARD_W, 96, tocolor(red, green, blue))
			if UI.isOver(cardX, cardY, CARD_W, 96) then
				UI.rect(cardX, cardY, CARD_W, 96, tocolor(255, 255, 255, 35))
			end
			UI.frame(cardX, cardY, CARD_W, 96, isWinner and UI.GOLD or tocolor(235, 225, 190, 120), isWinner and 6 or 2)
			UI.text(color.name, cardX + 14, cardY + 10, 150, 30, 18, UI.WHITE)
			UI.text(("Pays %d times"):format(color.pays), cardX + 14, cardY + 38, 170, 24, 14, UI.WHITE)
			UI.text(("%d of %d parts"):format(color.parts, #Casino.WHEEL_PARTS), cardX + 14, cardY + 60, 170, 24, 12, tocolor(255, 255, 255, 190))
			Bets.area(key, cardX, cardY, CARD_W, 96)
			Bets.drawChips(key, cardX + CARD_W - 44, cardY + 48, 60)
		end

		local status, textColor = Bets.getStatus(state.result and getColor(state.result).name or "", "The wheel turns")
		UI.text(status, x + 24, y + 170, 880, 40, 18, textColor)
		if state.phase == "bet" then
			UI.timeBar(x + 24, y + 208, 880, Casino.ROUND.wheel.bet)
		end
		Bets.drawControls(x + 24, y + 222)
		UI.text(("Left click adds a chip, right click takes it back. Red and Jackpot: up to $%s. Together: up to $%s."):format(
			UI.money(Casino.WHEEL_NUMBER_LIMIT), UI.money(Play.game.limits.max)), x + 24, y + 312, 900, 28, 13, UI.GREY)
		Bets.drawPlayers(x + 930, y + 176, 562, 2)

		-- What is at the pointer now, and what came before
		local top = getColor(Casino.getTopPart(Play.game.id))
		UI.rect(760, 26, 400, 50, tocolor(20, 18, 28, 230))
		UI.rect(766, 32, 38, 38, tocolor(unpack(top.color)))
		UI.text(("%s  -  pays %d times"):format(top.name, top.pays), 820, 26, 330, 50, 16, UI.WHITE)
		for index, part in ipairs(state.history) do
			UI.rect(760 + (index - 1) * 34, 84, 28, 20, tocolor(unpack(getColor(part).color)))
		end
	end,
}
