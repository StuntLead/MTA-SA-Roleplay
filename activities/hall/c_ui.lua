--[[
	The look of the windows and signs at the sports: dark, with neon pink and blue. Used by pool and
	bowling. Golf has the same windows in turquoise and coral.

	Everything is drawn again in each frame. SportUI.start() comes first, sizes are for a screen that is 1080 high. A button
	is an area with an action, and SportUI.press() calls the one under the cursor.
]]

SportUI = {
	PINK = { 255, 95, 208 }, BLUE = { 95, 215, 255 }, WHITE = { 240, 240, 248 }, GRAY = { 160, 160, 178 }, DARK = { 16, 15, 28 },
	GOOD = { 120, 230, 145 }, BAD = { 255, 115, 105 }, GOLD = { 255, 205, 95 },
	TEAL = { 64, 200, 192 }, CORAL = { 255, 137, 116 },
}

local FONT = ":npc/seguisb.ttf"
local fonts = {}
local areas = {}
local scale = 1
local frame, areasFrame = 0, 0

local function getFont(size)
	local pixels = math.max(7, math.floor(size * scale * 0.75 + 0.5))
	if fonts[pixels] == nil then
		fonts[pixels] = fileExists(FONT) and dxCreateFont(FONT, pixels, false, "cleartype_natural") or false
	end
	return fonts[pixels] or "default-bold"
end

-- Returns the width of the screen in units, the height is always 1080
function SportUI.start()
	local width, height = guiGetScreenSize()
	scale = height / 1080
	if areasFrame ~= frame then -- several windows and signs can be drawn in one frame
		areas, areasFrame = {}, frame
	end
	return width / scale
end

-- For drawing on a picture: how many pixels a unit has there. Returns the value from before, to set it back afterwards
function SportUI.setScale(new)
	local last = scale
	scale = new
	return last
end

addEventHandler("onClientPreRender", root, function()
	frame = frame + 1
end)

function SportUI.color(rgb, alpha)
	return tocolor(rgb[1], rgb[2], rgb[3], alpha or 255)
end

function SportUI.box(x, y, width, height, rgb, alpha)
	dxDrawRectangle(math.floor(x * scale), math.floor(y * scale), math.ceil(width * scale), math.ceil(height * scale), SportUI.color(rgb, alpha))
end

function SportUI.panel(x, y, width, height, alpha, first, second)
	SportUI.box(x, y, width, height, SportUI.DARK, alpha or 236)
	SportUI.box(x, y, width / 2, 3, first or SportUI.PINK)
	SportUI.box(x + width / 2, y, width / 2, 3, second or SportUI.BLUE)
end

function SportUI.text(text, x, y, width, height, rgb, size, alignX, alignY, isWrapped, alpha)
	dxDrawText(tostring(text), x * scale, y * scale, (x + width) * scale, (y + height) * scale, SportUI.color(rgb or SportUI.WHITE, alpha), 1,
		getFont(size or 17), alignX or "left", alignY or "center", true, isWrapped or false)
end

function SportUI.getTextWidth(text, size)
	return dxGetTextWidth(text, 1, getFont(size or 17)) / scale
end

function SportUI.circle(x, y, radius, rgb, alpha)
	dxDrawCircle(x * scale, y * scale, radius * scale, 0, 360, SportUI.color(rgb, alpha), SportUI.color(rgb, alpha), 24)
end

function SportUI.area(x, y, width, height, action)
	table.insert(areas, { x, y, width, height, action })
	if not isCursorShowing() then
		return false
	end
	local screenWidth, screenHeight = guiGetScreenSize()
	local cursorX, cursorY = getCursorPosition()
	cursorX, cursorY = cursorX * screenWidth / scale, cursorY * screenHeight / scale
	return cursorX >= x and cursorX < x + width and cursorY >= y and cursorY < y + height
end

-- style: "main", "coral" (the same for golf), "gold" (for the observatory), "chosen" or nothing
function SportUI.button(text, x, y, width, height, action, style, size)
	local isHovered = SportUI.area(x, y, width, height, action)
	local isMain = style == "main" or style == "coral" or style == "gold"
	if isMain then
		SportUI.box(x, y, width, height, style == "main" and SportUI.PINK or style == "coral" and SportUI.CORAL or SportUI.GOLD, isHovered and 255 or 215)
	else
		SportUI.box(x, y, width, height, SportUI.WHITE, isHovered and 48 or 22)
	end
	if style == "chosen" then
		SportUI.box(x, y + height - 3, width, 3, SportUI.BLUE)
	end
	SportUI.text(text, x + 6, y, width - 12, height, isMain and SportUI.DARK or style == "chosen" and SportUI.BLUE or SportUI.WHITE, size or 17, "center")
end

function SportUI.press(x, y)
	x, y = x / scale, y / scale
	for index = #areas, 1, -1 do
		local area = areas[index]
		if x >= area[1] and x < area[1] + area[3] and y >= area[2] and y < area[2] + area[4] then
			area[5]()
			return true
		end
	end
	return false
end

-- A ball with its number, as in the list of what is left
function SportUI.ball(number, x, y, radius, alpha)
	local isStripe = number > 8
	SportUI.circle(x, y, radius, isStripe and Pool.COLORS[0] or Pool.getBallColor(number), alpha)
	if isStripe then
		SportUI.box(x - radius * 0.94, y - radius * 0.42, radius * 1.88, radius * 0.84, Pool.getBallColor(number), alpha)
	end
end

addEventHandler("onClientRestore", root, function(didClear)
	if didClear then
		fonts = {}
	end
end)
