-- Drawing for the casino games. Everything is placed on a screen of 1920 x 1080 and scaled to the real one.

UI = {}

UI.WHITE = tocolor(255, 255, 255)
UI.GREY = tocolor(185, 185, 190)
UI.GOLD = tocolor(255, 206, 90)
UI.GREEN = tocolor(120, 230, 130)
UI.FELT = tocolor(14, 84, 56)

local FONT = ":fonts/helveticastrong.ttf"
local PICTURES = { "cards", "symbols", "roulette", "chip", "ball" }
local CHIP_COLORS = {
	[50] = { 150, 160, 175 }, [100] = { 70, 120, 220 }, [250] = { 210, 90, 170 }, [500] = { 120, 70, 190 }, [1000] = { 225, 150, 40 },
	[5000] = { 205, 45, 50 }, [10000] = { 40, 150, 90 }, [25000] = { 60, 60, 70 }, [50000] = { 215, 180, 60 },
}

local screenWidth, screenHeight = guiGetScreenSize()
local scale = math.min(screenWidth / 1920, screenHeight / 1080)
local left, top = (screenWidth - 1920 * scale) / 2, (screenHeight - 1080 * scale) / 2

local fonts, textures = {}, {}
local areas = {} -- of this frame: { x, y, w, h, onClick, onRightClick }

function UI.load()
	for _, name in ipairs(PICTURES) do
		textures[name] = dxCreateTexture("casino/files/" .. name .. ".png", "argb", true, "clamp")
	end
end

function UI.unload()
	for _, element in pairs(textures) do
		destroyElement(element)
	end
	for _, font in pairs(fonts) do
		if isElement(font) then
			destroyElement(font)
		end
	end
	textures, fonts, areas = {}, {}, {}
end

function UI.begin()
	areas = {}
end

function UI.click(isRight)
	for index = #areas, 1, -1 do
		local area = areas[index]
		if UI.isOver(area.x, area.y, area.w, area.h) then
			local callback = isRight and area.onRightClick or not isRight and area.onClick
			if callback then
				callback()
			end
			return
		end
	end
end

function UI.isOver(x, y, w, h)
	if not isCursorShowing() then
		return false
	end
	local cursorX, cursorY = getCursorPosition()
	cursorX, cursorY = (cursorX * screenWidth - left) / scale, (cursorY * screenHeight - top) / scale
	return cursorX >= x and cursorX < x + w and cursorY >= y and cursorY < y + h
end

function UI.area(x, y, w, h, onClick, onRightClick)
	table.insert(areas, { x = x, y = y, w = w, h = h, onClick = onClick, onRightClick = onRightClick })
end

function UI.sound(name)
	playSound("casino/files/" .. name .. ".wav")
end

function UI.money(amount)
	return exports.global:formatMoney(amount)
end

function UI.shortMoney(amount)
	if amount >= 1000 then
		return (("%.1f"):format(amount / 1000):gsub("%.0$", "")) .. "K"
	end
	return tostring(amount)
end

---- Shapes

function UI.dim(alpha)
	dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(0, 0, 0, alpha))
end

function UI.rect(x, y, w, h, color)
	dxDrawRectangle(left + x * scale, top + y * scale, w * scale, h * scale, color)
end

function UI.frame(x, y, w, h, color, thickness)
	thickness = thickness or 2
	UI.rect(x, y, w, thickness, color)
	UI.rect(x, y + h - thickness, w, thickness, color)
	UI.rect(x, y, thickness, h, color)
	UI.rect(x + w - thickness, y, thickness, h, color)
end

function UI.panel(x, y, w, h, color)
	UI.rect(x - 14, y - 14, w + 28, h + 28, tocolor(58, 30, 16))
	UI.frame(x - 14, y - 14, w + 28, h + 28, tocolor(190, 150, 70), 3)
	UI.rect(x, y, w, h, color or UI.FELT)
	UI.area(x - 14, y - 14, w + 28, h + 28)
end

function UI.text(text, x, y, w, h, size, color, alignX, alignY)
	local font = fonts[size]
	if not font then
		font = dxCreateFont(FONT, math.max(6, math.floor(size * scale + 0.5)), false, "antialiased") or "default-bold"
		fonts[size] = font
	end
	x, y = left + x * scale, top + y * scale
	dxDrawText(tostring(text), x, y, x + w * scale, y + h * scale, color or UI.WHITE, 1, font, alignX or "left", alignY or "center", true)
end

function UI.image(name, x, y, w, h, rotation, color)
	if textures[name] then
		dxDrawImage(left + x * scale, top + y * scale, w * scale, h * scale, textures[name], rotation or 0, 0, 0, color or UI.WHITE)
	end
end

function UI.imagePart(name, x, y, w, h, u, v, uw, vh, color)
	if textures[name] then
		dxDrawImageSection(left + x * scale, top + y * scale, w * scale, h * scale, u, v, uw, vh, textures[name], 0, 0, 0, color or UI.WHITE)
	end
end

function UI.button(text, x, y, w, h, isEnabled, onClick, color)
	local isHovered = isEnabled and UI.isOver(x, y, w, h)
	local red, green, blue = unpack(color or { 178, 132, 44 })
	if not isEnabled then
		red, green, blue = 60, 64, 66
	elseif isHovered then
		red, green, blue = math.min(255, red + 30), math.min(255, green + 30), math.min(255, blue + 30)
	end
	UI.rect(x, y, w, h, tocolor(red, green, blue))
	UI.rect(x, y + h - 4, w, 4, tocolor(0, 0, 0, 70))
	UI.text(text, x, y, w, h, 18, isEnabled and UI.WHITE or tocolor(130, 134, 136), "center")
	if isEnabled then
		UI.area(x, y, w, h, onClick)
	end
end

function UI.chip(amount, x, y, size, alpha)
	local color = CHIP_COLORS[50]
	for value, chipColor in pairs(CHIP_COLORS) do -- the biggest chip that fits in the amount
		if value <= amount and value >= (color.value or 0) then
			color = { chipColor[1], chipColor[2], chipColor[3], value = value }
		end
	end
	UI.image("chip", x - size / 2, y - size / 2, size, size, 0, tocolor(color[1], color[2], color[3], alpha or 255))
	UI.text(UI.shortMoney(amount), x - size, y - size / 2, size * 2, size, size >= 60 and 16 or 11, tocolor(20, 20, 24, alpha or 255), "center")
end

-- A row of chips to choose from
function UI.chips(values, selected, x, y, onSelect)
	for index, value in ipairs(values) do
		local centerX = x + (index - 1) * 88 + 40
		local isSelected = value == selected
		if isSelected then
			UI.image("chip", centerX - 44, y - 4, 88, 88, 0, tocolor(255, 230, 130))
		end
		UI.chip(value, centerX, y + 40, 76, (isSelected or UI.isOver(centerX - 40, y, 80, 80)) and 255 or 190)
		UI.area(centerX - 40, y, 80, 80, function() onSelect(value) end)
	end
end

---- Parts that every game has

function UI.header(x, y, w)
	local game = Play.game
	UI.text(Casino.KINDS[game.kind].name .. (game.isHigh and "  -  high roller" or ""), x + 24, y + 12, 700, 44, 24, UI.GOLD)
	UI.text("Cash: $" .. UI.money(getElementData(localPlayer, "money") or 0), x + w - 580, y + 12, 400, 44, 18, UI.WHITE, "right")
	UI.button("Leave", x + w - 160, y + 14, 140, 40, true, Casino.standUp, { 130, 44, 44 })
end

-- The time that is left in this phase
function UI.timeBar(x, y, w, total)
	local rest = math.max(0, Play.ends - getTickCount())
	UI.rect(x, y, w, 8, tocolor(0, 0, 0, 90))
	UI.rect(x, y, w * math.min(1, rest / total), 8, rest < 5000 and tocolor(230, 80, 60) or UI.GOLD)
	return math.ceil(rest / 1000)
end
