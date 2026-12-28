--[[
	The dark panel with golden buttons, for looking at a bag (c_mall_shop.lua) and at a car (c_mall_designer.lua).

	Everything is drawn again in each frame: MallPanel.start() first, then the parts. Whatever can be clicked is an area
	with an action, and MallPanel.press() calls the one under the cursor.
]]

MallPanel = {
	GOLD = { 226, 186, 98 }, WHITE = { 245, 245, 245 }, GRAY = { 165, 165, 170 },
	GOOD = { 120, 225, 135 }, BAD = { 255, 110, 100 }, BLACK = { 18, 18, 20 },
}

local areas = {} -- of this frame: { x, y, width, height, action }
local scale, isBlocked = 1, false

-- blocked: a window lies over the panel, so nothing in it reacts. Returns how big a pixel of a 1080 high screen is.
function MallPanel.start(blocked)
	local _, height = guiGetScreenSize()
	areas, isBlocked = {}, blocked
	scale = math.max(0.62, math.min(1.6, height / 1080))
	return scale
end

function MallPanel.color(rgb, alpha)
	return tocolor(rgb[1], rgb[2], rgb[3], alpha or 255)
end

-- Returns whether the cursor is on it
function MallPanel.area(x, y, width, height, action)
	table.insert(areas, { x, y, width, height, action })
	if isBlocked or not isCursorShowing() then
		return false
	end
	local screenWidth, screenHeight = guiGetScreenSize()
	local cursorX, cursorY = getCursorPosition()
	cursorX, cursorY = cursorX * screenWidth, cursorY * screenHeight
	return cursorX >= x and cursorX < x + width and cursorY >= y and cursorY < y + height
end

function MallPanel.press(x, y)
	for index = #areas, 1, -1 do
		local area = areas[index]
		if x >= area[1] and x < area[1] + area[3] and y >= area[2] and y < area[2] + area[4] then
			area[5]()
			return true
		end
	end
	return false
end

function MallPanel.line(text, x, y, width, height, rgb, alignX)
	local size = 1.25 * scale
	local textWidth = dxGetTextWidth(text, size, "default")
	dxDrawText(text, x, y, x + width, y + height, MallPanel.color(rgb), size * math.min(1, width / math.max(1, textWidth)), "default", alignX or "left", "center")
end

function MallPanel.button(text, x, y, width, height, action, isStrong)
	local isHovered = MallPanel.area(x, y, width, height, action)
	dxDrawRectangle(x, y, width, height, isStrong and MallPanel.color(MallPanel.GOLD, isHovered and 255 or 225) or tocolor(255, 255, 255, isHovered and 60 or 28))
	MallPanel.line(text, x + 8, y, width - 16, height, isStrong and MallPanel.BLACK or MallPanel.WHITE, "center")
end

-- A square with a color to choose
function MallPanel.swatch(rgb, x, y, size, isSelected, action)
	local isHovered = MallPanel.area(x, y, size, size, action)
	dxDrawRectangle(x, y, size, size, isSelected and MallPanel.color(MallPanel.GOLD) or tocolor(255, 255, 255, isHovered and 150 or 60))
	dxDrawRectangle(x + 3, y + 3, size - 6, size - 6, MallPanel.color(rgb))
end

-- The background with the logo of the store. Returns where the content starts, and how wide it is.
function MallPanel.background(store, x, y, width, height)
	local padding = 26 * scale
	dxDrawRectangle(x, y, width, height, tocolor(16, 16, 18, 232))
	dxDrawRectangle(x, y, width, 3 * scale, MallPanel.color(MallPanel.GOLD))
	local left, top, inner = x + padding, y + 24 * scale, width - padding * 2
	if not MallTools.drawLogo(store, left, top, inner, 78 * scale, MallPanel.WHITE) then
		MallTools.drawText(MallTools.toUpper(Mall.STORES[store].boutique), left, top, inner, 78 * scale, MallPanel.color(MallPanel.WHITE), 30)
	end
	return left, top + 96 * scale, inner
end
