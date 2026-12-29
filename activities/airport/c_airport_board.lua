--[[
	The big flight boards in the reception and the lounge: who has started and landed, the runway and the wind.
]]

AirportBoard = {}

local WIDTH, HEIGHT = 1024, 512
local TEXTURE = "va_board"
local SHADER = "airport/shaders/picture.fx"
local DISTANCE, INTERVAL = 160, 5000
local ROWS, ROW_HEIGHT, TOP = 7, 48, 128
local GOLD, WHITE, GRAY = { 224, 184, 104 }, { 240, 240, 244 }, { 150, 154, 166 }
local KINDS = { DEPARTED = { "DEPARTED", { 120, 200, 255 } }, LANDED = { "LANDED", { 110, 230, 140 } }, APPROACH = { "ON APPROACH", { 255, 205, 95 } } }
local COLUMNS = { time = 40, sign = 170, name = 420, kind = 720 }

local shader, picture
local isWanted = true

local function draw()
	local now = VipAirport.now()
	local direction, speed = VipAirport.getWind(now)
	local hour, minute = getTime()
	local oldScale = SportUI.setScale(1)
	dxSetRenderTarget(picture, true)
	dxDrawRectangle(0, 0, WIDTH, HEIGHT, tocolor(9, 11, 18))
	dxDrawRectangle(0, 0, WIDTH, 76, tocolor(20, 24, 38))
	dxDrawRectangle(0, 76, WIDTH, 3, tocolor(unpack(GOLD)))
	SportUI.text("FLIGHTS", 40, 8, 400, 60, GOLD, 44)
	SportUI.text(("%02d:%02d"):format(hour, minute), WIDTH - 340, 8, 300, 60, WHITE, 44, "right")
	for name, title in pairs({ time = "TIME", sign = "CALLSIGN", name = "AIRCRAFT", kind = "STATUS" }) do
		SportUI.text(title, COLUMNS[name], 84, 260, 40, GRAY, 22)
	end
	local flights = getElementData(resourceRoot, "airport:flights") or {}
	for index = 1, ROWS do
		local y = TOP + (index - 1) * ROW_HEIGHT
		if index % 2 == 1 then
			dxDrawRectangle(24, y, WIDTH - 48, ROW_HEIGHT, tocolor(255, 255, 255, 10))
		end
		local flight = flights[index]
		if flight then
			local kind = KINDS[flight.kind] or KINDS.LANDED
			SportUI.text(flight.time, COLUMNS.time, y, 130, ROW_HEIGHT, WHITE, 30)
			SportUI.text(flight.sign, COLUMNS.sign, y, 245, ROW_HEIGHT, GOLD, 30)
			SportUI.text(flight.name, COLUMNS.name, y, 290, ROW_HEIGHT, WHITE, 30)
			SportUI.text(kind[1], COLUMNS.kind, y, 270, ROW_HEIGHT, kind[2], 30)
		elseif index == 1 then
			SportUI.text("No flights yet today", COLUMNS.time, y, 600, ROW_HEIGHT, GRAY, 30)
		end
	end
	local isClosed = VipAirport.isRunwayClosed()
	SportUI.text(isClosed and "RUNWAY CLOSED" or "RUNWAY " .. VipAirport.getLandingEnd(now) .. " OPEN", 40, HEIGHT - 44, 400, 40, isClosed and { 255, 110, 100 } or { 110, 230, 140 }, 26)
	SportUI.text(("WIND %03d / %d KT"):format(direction == 0 and 360 or direction, speed), WIDTH - 440, HEIGHT - 44, 400, 40, WHITE, 26, "right")
	dxSetRenderTarget()
	SportUI.setScale(oldScale)
end

local function isClose()
	local u, v = VipAirport.getPlace(localPlayer)
	return VipAirport.isInWorld(localPlayer) and getDistanceBetweenPoints2D(u, v, -31, -95) < DISTANCE
end

local function update()
	if not isClose() then
		return
	end
	if not picture then
		picture = dxCreateRenderTarget(WIDTH, HEIGHT, false) or nil
		if picture and shader then
			dxSetShaderValue(shader, "picture", picture)
		end
	end
	if picture then
		draw()
	end
end

function AirportBoard.start()
	-- 11: goes before the shader of the lighting resource, which wants to have every texture
	shader = dxCreateShader(SHADER, 11, 0, false, "world,object")
	if not shader then
		return outputDebugString("[VIP Airport] The shader of the flight board doesn't work.", 1)
	end
	engineApplyShaderToWorldTexture(shader, TEXTURE)
	setTimer(function()
		isWanted = true
	end, INTERVAL, 0)
	addEventHandler("onClientRender", root, function()
		if isWanted then
			isWanted = false
			update()
		end
	end)
end

VipAirport.onChange(function(key)
	isWanted = isWanted or key ~= "airport:open"
end)

addEventHandler("onClientRestore", root, function(isCleared)
	isWanted = isWanted or isCleared
end)
