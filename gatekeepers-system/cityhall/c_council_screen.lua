--[[
	The screen of the council chamber (also in the meeting room and at the counter): the money of the city, the taxes and the
	welfare. A picture that is drawn again when a number has changed, and shown by a shader in place of the texture. It exists
	only while the player is in the building.
]]

local FONT = ":vehicle_manager/vehicle-library/segoe.ttf"
local TEXTURE = "ch_board"
local WIDTH, HEIGHT = 1024, 576
local CHECK, ASK_EVERY = 1000, 30000
local NAVY, DARK, TILE, GOLD, WHITE, SOFT = { 26, 44, 80 }, { 15, 26, 50 }, { 34, 55, 96 }, { 217, 184, 104 }, { 244, 245, 248 }, { 170, 184, 212 }

local numbers -- { money, tax, wageTax, welfare }
local picture, effect
local isDirty, isShown, isBroken = false, false, false
local lastAsk = 0
local fonts = {}

local function getFont(size)
	fonts[size] = fonts[size] or dxCreateFont(FONT, size, true, "antialiased") or nil
	return fonts[size] or "default-bold"
end

local function box(x, y, width, height, ink)
	dxDrawRectangle(x, y, width, height, tocolor(ink[1], ink[2], ink[3]))
end

local function write(text, x, y, width, height, ink, size, align)
	dxDrawText(text, x, y, x + width, y + height, tocolor(ink[1], ink[2], ink[3]), 1, getFont(size), align or "left", "center", true)
end

local function formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

local function draw()
	box(0, 0, WIDTH, HEIGHT, NAVY)
	box(0, 0, WIDTH, 92, DARK)
	box(0, 90, WIDTH, 4, GOLD)
	write("CITY OF LOS SANTOS", 44, 0, 700, 90, GOLD, 30)
	write("The numbers of the city", 600, 0, 380, 90, SOFT, 17, "right")
	box(44, 126, 936, 176, TILE)
	box(44, 126, 8, 176, GOLD)
	write("Money of the Government", 84, 138, 800, 50, SOFT, 20)
	write(formatMoney(numbers.money), 84, 188, 870, 100, WHITE, 54)
	local tiles = { { "Tax on goods", numbers.tax .. "%" }, { "Tax on wages", numbers.wageTax .. "%" }, { "Welfare per payday", formatMoney(numbers.welfare) } }
	for index, tile in ipairs(tiles) do
		local x = 44 + (index - 1) * 320
		box(x, 332, 296, 176, TILE)
		box(x, 332, 296, 5, GOLD)
		write(tile[1], x + 24, 346, 260, 50, SOFT, 18)
		write(tile[2], x + 24, 402, 260, 90, WHITE, 40)
	end
	write("Los Santos City Hall", 44, 518, 600, 50, SOFT, 15)
end

local function destroy()
	for _, element in ipairs({ effect or false, picture or false }) do
		if isElement(element) then
			destroyElement(element)
		end
	end
	picture, effect, isShown = nil, nil, false
end

local function create()
	picture = dxCreateRenderTarget(WIDTH, HEIGHT) or nil
	effect = picture and dxCreateShader("cityhall/screen.fx", 5, 0, false, "world,object") or nil
	if not effect then -- an old graphics card: the picture of the model stays
		isBroken = true
		return destroy()
	end
	dxSetShaderValue(effect, "picture", picture)
	isDirty = true
end

setTimer(function()
	if not CityHall.isInside(localPlayer) then
		return destroy()
	end
	if getTickCount() - lastAsk > ASK_EVERY then
		lastAsk = getTickCount()
		triggerServerEvent("cityhall:askNumbers", resourceRoot)
	end
	if numbers and not picture and not isBroken then
		create()
	end
end, CHECK, 0)

addEvent("cityhall:numbers", true)
addEventHandler("cityhall:numbers", resourceRoot, function(list)
	numbers, isDirty = list, true
end)

addEventHandler("onClientRender", root, function()
	if not isDirty or not picture or not numbers then
		return
	end
	isDirty = false
	dxSetRenderTarget(picture, true)
	draw()
	dxSetRenderTarget()
	isShown = isShown or engineApplyShaderToWorldTexture(effect, TEXTURE)
end)

addEventHandler("onClientRestore", root, function()
	isDirty = true
end)
