--[[
	The windows and texts of the command truck: dark, with blue. Everything is drawn again in each frame. Sizes are for a
	screen that is 1080 high. A button is an area with an action, and a click calls the one under the cursor.

	TruckUI.open({ draw, key, close }) shows a window with the cursor. draw(width of the screen), key(name) returns true if
	it used the key or "pass" if the window has to ignore it, close() is called when it is gone.
]]

TruckUI = {
	BLUE = { 70, 140, 255 }, WHITE = { 236, 240, 248 }, GRAY = { 146, 158, 178 }, DARK = { 13, 19, 30 }, PANEL = { 24, 34, 51 },
	GOOD = { 110, 225, 140 }, BAD = { 255, 100, 90 }, GOLD = { 255, 200, 85 },
}

local FONT = ":npc/seguisb.ttf"
local fonts, areas = {}, {}
local scale = 1
local window = nil
local field -- { text, length } where numbers are typed

local function getFont(size)
	local pixels = math.max(7, math.floor(size * scale * 0.75 + 0.5))
	if fonts[pixels] == nil then
		fonts[pixels] = fileExists(FONT) and dxCreateFont(FONT, pixels, false, "cleartype_natural") or false
	end
	return fonts[pixels] or "default-bold"
end

-- Forgets the old areas. Returns the width of the screen in units, the height is always 1080.
function TruckUI.start()
	local width, height = guiGetScreenSize()
	scale = height / 1080
	areas = {}
	return width / scale
end

-- For drawing on a picture: how many pixels a unit has there. Returns the value from before
function TruckUI.setScale(new)
	local last = scale
	scale = new
	return last
end

function TruckUI.getScale()
	local _, height = guiGetScreenSize()
	return height / 1080
end

function TruckUI.color(rgb, alpha)
	return tocolor(rgb[1], rgb[2], rgb[3], alpha or 255)
end

function TruckUI.box(x, y, width, height, rgb, alpha)
	dxDrawRectangle(math.floor(x * scale), math.floor(y * scale), math.ceil(width * scale), math.ceil(height * scale), TruckUI.color(rgb, alpha))
end

function TruckUI.panel(x, y, width, height, alpha)
	TruckUI.box(x, y, width, height, TruckUI.DARK, alpha or 242)
	TruckUI.box(x, y, width, 4, TruckUI.BLUE)
end

function TruckUI.text(text, x, y, width, height, rgb, size, alignX, isWrapped)
	dxDrawText(tostring(text), x * scale, y * scale, (x + width) * scale, (y + height) * scale, TruckUI.color(rgb or TruckUI.WHITE), 1,
		getFont(size or 17), alignX or "left", isWrapped and "top" or "center", true, isWrapped or false)
end

function TruckUI.getTextWidth(text, size)
	return dxGetTextWidth(text, 1, getFont(size or 17)) / scale
end

function TruckUI.circle(x, y, radius, rgb, alpha)
	dxDrawCircle(x * scale, y * scale, radius * scale, 0, 360, TruckUI.color(rgb, alpha), TruckUI.color(rgb, alpha), 32)
end

function TruckUI.line(x, y, toX, toY, rgb, width, alpha)
	dxDrawLine(x * scale, y * scale, toX * scale, toY * scale, TruckUI.color(rgb, alpha), (width or 1) * scale)
end

function TruckUI.section(picture, x, y, width, height, left, top, partWidth, partHeight, color)
	dxDrawImageSection(x * scale, y * scale, width * scale, height * scale, left, top, partWidth, partHeight, picture, 0, 0, 0, color or tocolor(255, 255, 255))
end

function TruckUI.getCursor()
	if not isCursorShowing() then
		return -1, -1
	end
	local screenWidth, screenHeight = guiGetScreenSize()
	local x, y = getCursorPosition()
	return x * screenWidth / scale, y * screenHeight / scale
end

-- Returns whether the cursor is on it
function TruckUI.area(x, y, width, height, action)
	table.insert(areas, { x, y, width, height, action })
	local cursorX, cursorY = TruckUI.getCursor()
	return cursorX >= x and cursorX < x + width and cursorY >= y and cursorY < y + height
end

-- style: "main", "bad", "off" or nothing
function TruckUI.button(text, x, y, width, height, action, style, size)
	local isHovered = style ~= "off" and TruckUI.area(x, y, width, height, action)
	local color = style == "main" and TruckUI.BLUE or style == "bad" and TruckUI.BAD or TruckUI.WHITE
	if style == "main" or style == "bad" then
		TruckUI.box(x, y, width, height, color, isHovered and 255 or 205)
	else
		TruckUI.box(x, y, width, height, color, isHovered and 50 or style == "off" and 10 or 24)
	end
	TruckUI.text(text, x + 6, y, width - 12, height, style == "main" and { 255, 255, 255 } or style == "bad" and TruckUI.DARK or style == "off" and TruckUI.GRAY or TruckUI.WHITE,
		size or 17, "center")
end

-- A field for a number. All of them show the same number, because a window only has one.
function TruckUI.numberField(x, y, width, height, hint)
	field = field or { text = "" }
	TruckUI.box(x, y, width, height, TruckUI.WHITE, 18)
	TruckUI.box(x, y + height - 2, width, 2, TruckUI.BLUE)
	local isEmpty = field.text == ""
	TruckUI.text(isEmpty and hint or field.text .. (getTickCount() % 1000 < 500 and "|" or ""), x + 14, y, width - 28, height, isEmpty and TruckUI.GRAY or TruckUI.WHITE, isEmpty and 16 or 22)
end

function TruckUI.getNumber()
	return field and tonumber(field.text) or nil
end

local function press(x, y, button)
	local _, height = guiGetScreenSize()
	x, y = x / (height / 1080), y / (height / 1080)
	for index = #areas, 1, -1 do
		local area = areas[index]
		if x >= area[1] and x < area[1] + area[3] and y >= area[2] and y < area[2] + area[4] then
			area[5](button, x, y)
			return
		end
	end
end

function TruckUI.isOpen()
	return window ~= nil
end

function TruckUI.close()
	if window then
		local last = window
		window, field = nil, nil
		showCursor(false)
		if last.close then
			last.close()
		end
	end
end

function TruckUI.open(new)
	TruckUI.close()
	window = new
	showCursor(true)
end

addEventHandler("onClientRender", root, function()
	if window then
		window.draw(TruckUI.start())
	end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if window and state == "down" and (button == "left" or button == "right") then
		press(x, y, button)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if not window or not isDown or isChatBoxInputActive() or isConsoleActive() then
		return
	end
	local digit = field and key:match("^num_(%d)$") or field and key:match("^(%d)$")
	if digit then
		cancelEvent()
		if #field.text < 12 then
			field.text = field.text .. digit
		end
	elseif key == "backspace" and field and field.text ~= "" then
		cancelEvent()
		field.text = field.text:sub(1, -2)
		return
	end
	local answer = window.key and window.key(key)
	if answer == "pass" then
		return
	elseif answer then
		cancelEvent()
	elseif key == "escape" or key == "backspace" then
		cancelEvent()
		TruckUI.close()
	end
end)

-- The line at the bottom of the screen that tells what a key does
function TruckUI.drawPrompt(key, text, line)
	local width, height = guiGetScreenSize()
	scale = height / 1080
	width = width / scale
	local textWidth = TruckUI.getTextWidth(text, 18)
	local x, y = width / 2 - (textWidth + 70) / 2, 900 - (line or 0) * 52
	TruckUI.box(x, y, textWidth + 70, 44, TruckUI.DARK, 215)
	TruckUI.box(x + 7, y + 7, 30, 30, TruckUI.BLUE)
	TruckUI.text(key, x + 7, y + 7, 30, 30, { 255, 255, 255 }, 17, "center")
	TruckUI.text(text, x + 50, y, textWidth + 10, 44, TruckUI.WHITE, 18)
end
