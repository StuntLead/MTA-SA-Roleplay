--[[
	The look of the police computer: a small kit for calm, dark windows, made from the one of the vehicle library. Everything
	is drawn again in each frame, and what can be clicked is collected while drawing. Text is typed into invisible boxes of
	the game, so that marking, copying and pasting work.

	All positions and sizes are in units of a screen that is 1080 high. UI.width and UI.height are the size of this screen.
]]

UI = {}

UI.COLORS = {
	background = { 17, 21, 29 }, panel = { 25, 31, 42 }, row = { 34, 41, 55 }, hover = { 45, 54, 71 }, line = { 52, 62, 80 },
	text = { 222, 227, 235 }, soft = { 143, 154, 172 }, accent = { 92, 152, 232 }, onAccent = { 10, 18, 32 },
	danger = { 226, 104, 98 }, good = { 112, 196, 138 }, warning = { 226, 180, 98 }, side = { 21, 26, 35 }, case = { 9, 10, 13 },
}
local COLORS = UI.COLORS

local FONT = ":vehicle_manager/vehicle-library/segoe.ttf"
local WHEEL_ROWS = 3
local BASE, DIALOG, POPUP = 1, 2, 3 -- the layers, only the highest one can be clicked
local POPUP_ROW, POPUP_ROWS = 34, 10

local screenWidth, screenHeight = guiGetScreenSize()
local scale = math.max(0.64, math.min(1.6, screenHeight / 1080))
UI.width, UI.height = screenWidth / scale, screenHeight / scale

local window -- what is open: { draw, key, press }
local layer, topLayer = BASE, BASE
local areas = {} -- of this frame: { x, y, width, height, action }
local fields = {} -- by ID: { edit, isSeen }
local lists = {} -- by ID: { first, last, x, y, width, height, isSeen }
local popup -- the open dropdown: { id, x, y, width, items, action }
local focused -- the edit box that is typed into
local drag -- what follows the cursor until the button is released
local fonts, guiFonts, shapes, shortened = {}, {}, {}, {}

local function px(value)
	return math.floor(value * scale + 0.5)
end

local function getFont(size)
	if not fonts[size] then
		fonts[size] = dxCreateFont(FONT, math.max(7, math.floor(size * scale + 0.5)), false, "cleartype") or "default"
	end
	return fonts[size]
end

local function getColor(color, alpha)
	return tocolor(color[1], color[2], color[3], alpha or 255)
end

---- Drawing

function UI.rectangle(x, y, width, height, color, alpha)
	dxDrawRectangle(px(x), px(y), px(width), px(height), getColor(color, alpha))
end

-- With round corners. Only for sizes that don't change all the time, because each size is kept as a picture.
function UI.box(x, y, width, height, color, alpha, radius)
	local w, h, r = px(width), px(height), px(radius or 8)
	local key = w .. ":" .. h .. ":" .. r
	if shapes[key] == nil then
		shapes[key] = svgCreate and svgCreate(w, h, ([[<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><rect width="%d" height="%d" rx="%d" fill="#ffffff"/></svg>]]):format(w, h, w, h, r)) or false
	end
	if shapes[key] then
		dxDrawImage(px(x), px(y), w, h, shapes[key], 0, 0, 0, getColor(color, alpha))
	else
		dxDrawRectangle(px(x), px(y), w, h, getColor(color, alpha))
	end
end

local function shorten(text, width, size)
	local key = size .. ":" .. width .. ":" .. text
	if not shortened[key] then
		local font, result = getFont(size), text
		if dxGetTextWidth(text, 1, font) > width then
			local length = utf8.len(text) or #text
			repeat
				length = length - 1
				result = utf8.sub(text, 1, length) .. "..."
			until length <= 1 or dxGetTextWidth(result, 1, font) <= width
		end
		shortened[key] = result
	end
	return shortened[key]
end

-- One line of text in the middle of the height. If it's too long, it ends with "...".
function UI.text(text, x, y, width, height, color, size, alignX)
	size = size or 11
	dxDrawText(shorten(tostring(text), px(width), size), px(x), px(y), px(x + width), px(y + height), getColor(color or COLORS.text), 1, getFont(size), alignX or "left", "center")
end

-- Text over several lines
function UI.paragraph(text, x, y, width, height, color, size, alignX)
	dxDrawText(text, px(x), px(y), px(x + width), px(y + height), getColor(color or COLORS.soft), 1, getFont(size or 10), alignX or "left", "top", true, true)
end

function UI.getTextWidth(text, size)
	return dxGetTextWidth(text, 1, getFont(size or 11)) / scale
end

function UI.circle(x, y, radius, color, alpha)
	dxDrawCircle(px(x), px(y), radius * scale, 0, 360, getColor(color, alpha), getColor(color, alpha), 24)
end

-- rotation is in degrees. The color is for white pictures.
function UI.image(picture, x, y, width, height, rotation, color, alpha)
	dxDrawImage(px(x), px(y), px(width), px(height), picture, rotation or 0, 0, 0, getColor(color or { 255, 255, 255 }, alpha))
end

-- The part of a picture that starts at (left, top), in pixels of the picture
function UI.section(picture, x, y, width, height, left, top, sectionWidth, sectionHeight, color, alpha)
	dxDrawImageSection(px(x), px(y), px(x + width) - px(x), px(y + height) - px(y), left, top, sectionWidth, sectionHeight, picture, 0, 0, 0, getColor(color or { 255, 255, 255 }, alpha))
end

function UI.line(x, y, x2, y2, color, width, alpha)
	dxDrawLine(px(x), px(y), px(x2), px(y2), getColor(color, alpha), math.max(1, px(width or 1)))
end

-- A drawing made of lines, 24 units wide and high: the text of an SVG path
function UI.icon(path, x, y, size, color, alpha)
	local pixels = px(size)
	local key = pixels .. path
	if shapes[key] == nil then
		shapes[key] = svgCreate and svgCreate(pixels, pixels, ([[<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>]]):format(pixels, pixels, path)) or false
	end
	if shapes[key] then
		dxDrawImage(px(x), px(y), pixels, pixels, shapes[key], 0, 0, 0, getColor(color or COLORS.soft, alpha))
	end
end

-- The lines of a text that is not wider than this. Each one is { text, start }, with how many letters are before it.
local wrapped = {}
function UI.wrap(text, width, size)
	size = size or 11
	local key = size .. ":" .. width .. ":" .. text
	if wrapped[key] then
		return wrapped[key]
	end
	local font, limit, lines, position = getFont(size), px(width), {}, 0
	for paragraph in (text .. "\n"):gmatch("(.-)\r?\n") do
		local line, start = "", position
		for word, space in paragraph:gmatch("(%S*)(%s*)") do
			while line == "" and dxGetTextWidth(word, 1, font) > limit and utf8.len(word) > 1 do -- too long for one line
				local count = utf8.len(word)
				repeat
					count = count - 1
				until count == 1 or dxGetTextWidth(utf8.sub(word, 1, count), 1, font) <= limit
				lines[#lines + 1] = { utf8.sub(word, 1, count), start }
				word, start = utf8.sub(word, count + 1), start + count
			end
			if line ~= "" and dxGetTextWidth(line .. word, 1, font) > limit then
				lines[#lines + 1] = { line, start }
				start, line = start + utf8.len(line), ""
			end
			line = line .. word .. space
		end
		lines[#lines + 1] = { line, start }
		position = position + utf8.len(paragraph) + 1
	end
	wrapped[key] = lines
	return lines
end

-- Text over several lines, that ends with "..." after this many of them. Returns its height.
function UI.lines(text, x, y, width, maximum, color, size, alignX)
	local lines, height = UI.wrap(tostring(text), width, size), (size or 11) * 1.95
	for index = 1, math.min(#lines, maximum) do
		local line = lines[index][1]
		UI.text(index == maximum and #lines > maximum and line .. "..." or line, x, y + (index - 1) * height, width + 12, height, color, size, alignX)
	end
	return math.min(#lines, maximum) * height
end

---- What can be clicked

function UI.getCursor()
	if not isCursorShowing() then
		return -1, -1
	end
	local x, y = getCursorPosition()
	return x * UI.width, y * UI.height
end

local function isInside(area, x, y)
	return x >= area.x and x < area.x + area.width and y >= area.y and y < area.y + area.height
end

-- Calls action(x, y) when this place is clicked. Returns whether the cursor is there.
function UI.area(x, y, width, height, action)
	if layer < topLayer then
		return false
	end
	local area = { x = x, y = y, width = width, height = height, action = action }
	table.insert(areas, area)
	return not drag and isInside(area, UI.getCursor())
end

-- While the button is held, action(x, y) gets the cursor in every frame.
function UI.drag(action)
	drag = action
end

-- A dialog is drawn on top of everything before it, and only the dialog can be used.
function UI.startDialog()
	layer = DIALOG
end

---- Buttons

-- style: "accent", "danger" (red text), "warn" (a red button) or nothing
function UI.button(text, x, y, width, height, action, style, isDisabled)
	local isHovered = not isDisabled and UI.area(x, y, width, height, action)
	local background, ink = COLORS.row, COLORS.text
	if style == "accent" then
		background, ink = COLORS.accent, COLORS.onAccent
	elseif style == "warn" then
		background, ink = COLORS.danger, COLORS.onAccent
	elseif style == "danger" then
		ink = COLORS.danger
	end
	if isDisabled then
		UI.box(x, y, width, height, COLORS.row, 130)
		UI.text(text, x + 10, y, width - 20, height, COLORS.line, 11, "center")
		return
	end
	UI.box(x, y, width, height, isHovered and not style and COLORS.hover or isHovered and style == "danger" and COLORS.hover or background, isHovered and 255 or 235)
	UI.text(text, x + 10, y, width - 20, height, ink, 11, "center")
end

-- A round button with an icon. Returns whether the cursor is on it.
function UI.iconButton(path, x, y, size, action, color)
	local isHovered = UI.area(x, y, size, size, action)
	if isHovered then
		UI.box(x, y, size, size, COLORS.hover, 255, size / 2)
	end
	UI.icon(path, x + size * 0.24, y + size * 0.24, size * 0.52, color or isHovered and COLORS.text or COLORS.soft)
	return isHovered
end

-- A small button that is on or off. Returns its width.
function UI.chip(text, x, y, height, isOn, action)
	local width = UI.getTextWidth(text, 10) + 26
	local isHovered = UI.area(x, y, width, height, action)
	UI.box(x, y, width, height, isOn and COLORS.accent or isHovered and COLORS.hover or COLORS.row, 255, height / 2)
	UI.text(text, x + 4, y, width - 8, height, isOn and COLORS.onAccent or COLORS.soft, 10, "center")
	return width
end

-- A switch with its name to the right
function UI.toggle(text, x, y, width, isOn, action)
	local isHovered = UI.area(x, y, width, 28, action)
	UI.box(x, y + 3, 42, 22, isOn and COLORS.accent or isHovered and COLORS.hover or COLORS.line, 255, 11)
	UI.box(x + (isOn and 23 or 3), y + 6, 16, 16, isOn and COLORS.onAccent or COLORS.soft, 255, 8)
	UI.text(text, x + 54, y, width - 54, 28, isOn and COLORS.text or COLORS.soft, 11)
end

---- Typing

local function createField(id, text, length, isMemo)
	local field = { edit = (isMemo and guiCreateMemo or guiCreateEdit)(0, 0, 10, 10, text or "", false), first = 0 }
	guiSetAlpha(field.edit, 0)
	if length and not isMemo then
		guiEditSetMaxLength(field.edit, length)
	end
	local size = math.max(7, math.floor(11 * scale + 0.5))
	guiFonts[size] = guiFonts[size] or guiCreateFont(FONT, size)
	if guiFonts[size] then
		guiSetFont(field.edit, guiFonts[size]) -- the same as what is drawn, so a click finds the right letter
	end
	fields[id] = field
	return field
end

local function focusField(field)
	field.wasFocused = true
	guiBringToFront(field.edit)
	if guiFocus then
		guiFocus(field.edit)
	end
end

-- options: text at the start, placeholder, length, hint at the right end, error = whether it's wrong
function UI.field(id, x, y, width, height, options)
	options = options or {}
	local field = fields[id] or createField(id, options.text, options.length)
	local edit = field.edit
	field.isSeen, field.x, field.y, field.width, field.height = true, x, y, width, height
	guiSetPosition(edit, px(x), px(y), false)
	guiSetSize(edit, px(width), px(height), false)
	guiSetVisible(edit, true)
	guiSetEnabled(edit, layer >= topLayer)
	if options.isFocused and not field.wasFocused then
		focusField(field)
	end

	local isTyping = focused == edit and layer >= topLayer
	local text = guiGetText(edit)
	UI.box(x, y, width, height, options.error and COLORS.danger or isTyping and COLORS.accent or COLORS.line)
	UI.box(x + 1.5, y + 1.5, width - 3, height - 3, COLORS.background, 255, 7)
	local left, inner = x + 12, width - 24
	if options.hint then
		UI.text(options.hint, left, y, inner, height, COLORS.soft, 10, "right")
		inner = inner - UI.getTextWidth(options.hint, 10) - 10
	end
	if text == "" and not isTyping then
		UI.text(options.placeholder or "", left, y, inner, height, COLORS.soft, 11)
		return text
	end
	local font = getFont(11)
	local caret = isTyping and guiEditGetCaretIndex(edit) or 0
	local before = dxGetTextWidth(utf8.sub(text, 1, caret), 1, font)
	local shift = math.max(0, before - px(inner) + 2)
	dxDrawText(text, px(left) - shift, px(y), px(left + inner), px(y + height), getColor(COLORS.text), 1, font, "left", "center", true)
	if isTyping and getTickCount() % 1000 < 550 then
		dxDrawRectangle(px(left) + before - shift, px(y + height / 2 - 10), math.max(1, px(1.5)), px(20), getColor(COLORS.accent))
	end
	return text
end

-- The same with several lines of text. The options are text, placeholder, length and isFocused.
function UI.memo(id, x, y, width, height, options)
	options = options or {}
	local field = fields[id] or createField(id, options.text, nil, true)
	local edit = field.edit
	field.isSeen, field.x, field.y, field.width, field.height = true, x, y, width, height
	guiSetPosition(edit, px(x), px(y), false)
	guiSetSize(edit, px(width), px(height), false)
	guiSetVisible(edit, true)
	guiSetEnabled(edit, layer >= topLayer)
	if options.isFocused and not field.wasFocused then
		focusField(field)
	end

	local isTyping = focused == edit and layer >= topLayer
	local text = guiGetText(edit):gsub("\n$", "") -- the game adds a line at the end
	if options.length and utf8.len(text) > options.length then
		text = utf8.sub(text, 1, options.length)
		guiSetText(edit, text)
	end
	UI.box(x, y, width, height, options.error and COLORS.danger or isTyping and COLORS.accent or COLORS.line)
	UI.box(x + 1.5, y + 1.5, width - 3, height - 3, COLORS.background, 255, 7)
	if text == "" and not isTyping then
		UI.text(options.placeholder or "", x + 12, y + 8, width - 24, 22, COLORS.soft, 11)
		return text
	end

	local lines, lineHeight = UI.wrap(text, width - 30, 11), 22
	local visible = math.floor((height - 14) / lineHeight)
	local caret, caretLine = isTyping and guiMemoGetCaretIndex(edit) or 0, 1
	for index, line in ipairs(lines) do
		if line[2] <= caret then
			caretLine = index
		end
	end
	if isTyping then -- the line that is typed in stays visible
		field.first = math.max(caretLine - visible, math.min(caretLine - 1, field.first))
	end
	field.first = math.max(0, math.min(#lines - visible, field.first))
	for row = 1, math.min(visible, #lines) do
		local line = lines[field.first + row]
		if line then
			local top = y + 7 + (row - 1) * lineHeight
			dxDrawText(line[1], px(x + 12), px(top), px(x + width - 6), px(top + lineHeight), getColor(COLORS.text), 1, getFont(11), "left", "center", true)
			if isTyping and field.first + row == caretLine and getTickCount() % 1000 < 550 then
				local before = dxGetTextWidth(utf8.sub(line[1], 1, caret - line[2]), 1, getFont(11))
				dxDrawRectangle(px(x + 12) + before, px(top + 2), math.max(1, px(1.5)), px(19), getColor(COLORS.accent))
			end
		end
	end
	return text
end

function UI.setFieldText(id, text)
	local field = fields[id]
	if field then
		guiSetText(field.edit, text)
		guiEditSetCaretIndex(field.edit, utf8.len(text) or #text)
	end
end

-- Forgets the fields whose ID starts with this.
function UI.removeFields(start)
	for id, field in pairs(fields) do
		if id:sub(1, #start) == start then
			if focused == field.edit then
				focused = nil
			end
			destroyElement(field.edit)
			fields[id] = nil
		end
	end
end

---- Lists

-- Draws the rows that fit with drawRow(index, x, y, width). The wheel and the bar on the right scroll.
function UI.list(id, x, y, width, height, rowHeight, count, drawRow)
	local list = lists[id] or { first = 0 }
	lists[id] = list
	local visible = math.max(1, math.floor(height / rowHeight))
	list.x, list.y, list.width, list.height, list.isSeen = x, y, width, height, layer >= topLayer
	list.last = math.max(0, count - visible)
	list.first = math.max(0, math.min(list.last, list.first))
	local isScrollable = list.last > 0
	for row = 1, math.min(visible, count) do
		drawRow(list.first + row, x, y + (row - 1) * rowHeight, width - (isScrollable and 14 or 0))
	end
	if isScrollable then
		local size = math.max(30, height * visible / count)
		local left, room = x + width - 6, height - size
		local top = y + room * list.first / list.last
		local isHovered = UI.area(left - 6, y, 18, height, function(_, cursorY)
			local grip = cursorY >= top and cursorY < top + size and cursorY - top or size / 2
			UI.drag(function(_, newY)
				list.first = math.max(0, math.min(list.last, math.floor((newY - grip - y) / room * list.last + 0.5)))
			end)
		end)
		UI.rectangle(left, y, 6, height, COLORS.panel)
		UI.rectangle(left, top, 6, size, isHovered and COLORS.soft or COLORS.line)
	end
end

function UI.scrollTo(id, first)
	lists[id] = lists[id] or {}
	lists[id].first = first
end

---- Dropdowns

-- items: { { value, text }, ... }. action(value) is called when one is chosen.
function UI.dropdown(id, x, y, width, height, items, value, action, hasError)
	local text = ""
	for _, item in ipairs(items) do
		if item[1] == value then
			text = item[2]
		end
	end
	local isOpen = popup and popup.id == id
	local isHovered = UI.area(x, y, width, height, function()
		popup = { id = id, x = x, y = y + height + 4, width = width, items = items, value = value, action = action }
		lists.popup = nil
	end)
	UI.box(x, y, width, height, hasError and COLORS.danger or isOpen and COLORS.accent or COLORS.line)
	UI.box(x + 1.5, y + 1.5, width - 3, height - 3, isHovered and COLORS.row or COLORS.background, 255, 7)
	UI.text(text, x + 12, y, width - 42, height, COLORS.text, 11)
	UI.text("v", x + width - 28, y - 1, 16, height, COLORS.soft, 10, "center")
end

local function drawPopup()
	layer = POPUP
	local rows = math.min(POPUP_ROWS, #popup.items)
	local height = rows * POPUP_ROW + 8
	local y = popup.y + height > UI.height - 10 and math.max(10, popup.y - height - 48) or popup.y
	UI.area(0, 0, UI.width, UI.height, function() popup = nil end)
	UI.box(popup.x - 1, y - 1, popup.width + 2, height + 2, COLORS.line)
	UI.box(popup.x, y, popup.width, height, COLORS.panel)
	local open = popup
	UI.list("popup", popup.x + 4, y + 4, popup.width - 8, rows * POPUP_ROW, POPUP_ROW, #popup.items, function(index, x, top, width)
		local item = open.items[index]
		local isHovered = UI.area(x, top, width, POPUP_ROW, function()
			popup = nil
			open.action(item[1])
		end)
		if isHovered then
			UI.rectangle(x, top, width, POPUP_ROW, COLORS.hover)
		end
		UI.text(item[2], x + 10, top, width - 20, POPUP_ROW, item[1] == open.value and COLORS.accent or COLORS.text, 11)
	end)
end

---- The window

local function render()
	areas = {}
	for _, field in pairs(fields) do
		field.isSeen = false
	end
	for _, list in pairs(lists) do
		list.isSeen = false
	end
	if drag then
		drag(UI.getCursor())
	end
	layer, topLayer = BASE, popup and POPUP or window.hasDialog() and DIALOG or BASE
	window.draw()
	if popup then
		drawPopup()
	end
	for _, field in pairs(fields) do
		if not field.isSeen then
			guiSetVisible(field.edit, false)
		end
	end
end

local function click(button, state)
	if button ~= "left" then
		return
	elseif state == "up" then
		drag = nil
		return
	end
	local x, y = UI.getCursor()
	for _, field in pairs(fields) do
		if field.edit == focused and not isInside(field, x, y) then
			focused = nil
			guiBlur(field.edit)
		end
	end
	for index = #areas, 1, -1 do -- what was drawn last is on top
		if isInside(areas[index], x, y) then
			return areas[index].action(x, y)
		end
	end
	if topLayer == BASE and window.press then
		window.press(x, y)
	end
end

local function pressKey(key, isPressed)
	if not isPressed or isChatBoxInputActive() or isConsoleActive() then
		return
	elseif key == "escape" then
		cancelEvent() -- otherwise the main menu opens
		if popup then
			popup = nil
		else
			window.key(key)
		end
	elseif key == "mouse_wheel_up" or key == "mouse_wheel_down" then
		local x, y = UI.getCursor()
		local direction = key == "mouse_wheel_up" and -1 or 1
		for _, list in pairs(lists) do
			if list.isSeen and isInside(list, x, y) then
				list.first = math.max(0, math.min(list.last, list.first + direction * WHEEL_ROWS))
				return
			end
		end
		window.key(key)
	elseif not popup then
		window.key(key)
	end
end

local function focus()
	focused = source
end

local function blur()
	if focused == source then
		focused = nil
	end
end

function UI.isTyping()
	return focused ~= nil
end

-- What is typed into a field, or nothing if it isn't there
function UI.getFieldText(id)
	return fields[id] and guiGetText(fields[id].edit)
end

function UI.isFieldFocused(id)
	return fields[id] ~= nil and fields[id].edit == focused
end

function UI.playSound(isGood)
	playSoundFrontEnd(isGood and 13 or 4)
end

-- draw(): draws everything. hasDialog(): whether a dialog is open. key(key): a pressed key. press(x, y): a click next to
-- everything.
function UI.open(newWindow)
	if window then
		return
	end
	window = newWindow
	showCursor(true)
	guiSetInputMode("no_binds_when_editing") -- so one can still write in the chat
	addEventHandler("onClientRender", root, render, true, "low-10")
	addEventHandler("onClientClick", root, click)
	addEventHandler("onClientKey", root, pressKey)
	addEventHandler("onClientGUIFocus", guiRoot, focus)
	addEventHandler("onClientGUIBlur", guiRoot, blur)
end

function UI.close()
	if not window then
		return
	end
	window, popup, drag = nil, nil, nil
	removeEventHandler("onClientRender", root, render)
	removeEventHandler("onClientClick", root, click)
	removeEventHandler("onClientKey", root, pressKey)
	removeEventHandler("onClientGUIFocus", guiRoot, focus)
	removeEventHandler("onClientGUIBlur", guiRoot, blur)
	UI.removeFields("")
	for key, shape in pairs(shapes) do
		if shape then
			destroyElement(shape)
		end
		shapes[key] = nil
	end
	lists, shortened, areas, wrapped = {}, {}, {}, {}
	guiSetInputMode("allow_binds")
	showCursor(false)
end
