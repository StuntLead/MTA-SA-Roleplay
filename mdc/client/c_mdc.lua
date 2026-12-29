--[[
	The police computer: opening it, the laptop with its menu, dialogs, and the questions to the server.

	Each part of the menu is a page, see Mdc.addPage. A page is drawn in the area Mdc.area = { x, y, width, height }, in the
	units of UI (c_ui.lua).
]]

Mdc = {}

local WIDTH, HEIGHT, CASE = 1420, 900, 16 -- of the laptop, and how thick its case is
local BAR, MENU = 54, 200 -- the height of the bar at the top and the width of the menu
local CHAT_WIDTH = 460 -- the laptop leaves the chat free when the screen is wide enough
local TOAST_TIME = 4500
local MDC_ITEM = 143 -- a computer for vehicles that don't belong to a faction
local COLORS = UI.COLORS

local ICONS = {
	back = "M15 5l-7 7 7 7", close = "M6 6l12 12M18 6L6 18", search = "M11 4a7 7 0 1 0 0 14a7 7 0 1 0 0-14M16 16l5 5",
	home = "M4 11l8-7 8 7M6 10v10h12V10M10 20v-6h4v6", warning = "M12 4L2.500 20h19zM12 10v5M12 17.500v.2",
	phone = "M6 3h3l2 5-2.500 1.500a11 11 0 0 0 6 6L16 13l5 2v3a3 3 0 0 1-3 3A15 15 0 0 1 3 6a3 3 0 0 1 3-3",
	map = "M9 4L3 6.500v14L9 18l6 2.500 6-2.500V4l-6 2.500zM9 4v14M15 6.500v14", camera = "M3 7h12v10H3zM15 11l6-3v8l-6-3",
	car = "M4 16v-4l2-6h12l2 6v4zM4 12h16M7 16v2M17 16v2M7 14h.2M17 14h.2", users = "M9 5a3.500 3.500 0 1 0 0 7a3.500 3.500 0 1 0 0-7M3 20c0-4 3-5.500 6-5.500s6 1.500 6 5.500M16 5.500a3 3 0 0 1 0 6M17.500 15c2 .6 3.500 2 3.500 5",
	person = "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8M4 21c0-5 4-7 8-7s8 2 8 7", house = "M4 11l8-7 8 7v9H4zM10 20v-5h4v5", lock = "M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 7 0v3",
	open = "M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 6.500-1.800", photo = "M4 7h4l2-3h4l2 3h4v13H4zM12 9.500a3.500 3.500 0 1 0 0 7a3.500 3.500 0 1 0 0-7",
	pin = "M12 21c-4-5-6-8-6-11a6 6 0 0 1 12 0c0 3-2 6-6 11M12 8a2 2 0 1 0 0 4a2 2 0 1 0 0-4", plus = "M12 5v14M5 12h14", minus = "M5 12h14", trash = "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13",
	big = "M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5", next = "M9 5l7 7-7 7",
}
Mdc.ICONS = ICONS

local pages, order = {}, {}
local access -- while it is open: what the server sent about the account
local car -- the vehicle it was opened in, nothing for a computer at a desk
local current, history = nil, {} -- { page, data }
local dialog, toast
local waiting, lastNumber = {}, 0 -- [number] = the function for the answer
local screenWidth, screenHeight = guiGetScreenSize()
local snapshot -- what the game looked like before a camera was opened

---- The server

-- Asks the server. onAnswer(result, problem) is called when the answer comes, if the computer is still open then.
function Mdc.ask(name, data, onAnswer)
	lastNumber = lastNumber + 1
	waiting[lastNumber] = onAnswer
	triggerServerEvent("mdc:ask", resourceRoot, lastNumber, name, data)
end

addEvent("mdc:answer", true)
addEventHandler("mdc:answer", resourceRoot, function(number, result, problem)
	local onAnswer = waiting[number]
	waiting[number] = nil
	if onAnswer and access then
		onAnswer(result or nil, problem or nil)
	end
end)

function Mdc.notify(text, isBad)
	toast = { text = text, isBad = isBad, tick = getTickCount() }
	UI.playSound(not isBad)
end

-- Something that changes data. Shows the problem, or a short message and calls onDone.
function Mdc.send(name, data, message, onDone)
	Mdc.ask(name, data, function(result, problem)
		if problem then
			if dialog then
				dialog.problem, dialog.isBusy = problem, false
			end
			return Mdc.notify(problem, true)
		end
		dialog = nil
		UI.removeFields("form:")
		if message then
			Mdc.notify(message)
		end
		if onDone then
			onDone(result)
		end
	end)
end

---- Pages

--[[
	page: { name, icon, isAllowed(access), open(data), draw(area), changed(topic, id), key(key), close(), getBadge() }
	Only pages with a name are in the menu. "parent" is the ID of the menu entry that is marked for the others.
]]
function Mdc.addPage(id, page)
	page.id = id
	pages[id] = page
	table.insert(order, page)
end

function Mdc.show(id, data, isBack)
	local page = pages[id]
	if not access or not page then
		return
	end
	if current then
		if current.page.close then
			current.page.close()
		end
		if not isBack then
			table.insert(history, current)
		end
	end
	UI.removeFields("page:")
	current = { page = page, data = data }
	if page.name then
		history = {}
	end
	page.open(data)
end

function Mdc.goBack()
	local last = table.remove(history)
	if last then
		Mdc.show(last.page.id, last.data, true)
		return true
	end
end

function Mdc.isShown(id)
	return current ~= nil and current.page.id == id
end

function Mdc.canGoBack()
	return #history > 0
end

function Mdc.getAccess()
	return access
end

function Mdc.may(right)
	return access ~= nil and access.group[right] == true
end

function Mdc.isInCar()
	return car ~= nil
end

addEvent("mdc:changed", true)
addEventHandler("mdc:changed", resourceRoot, function(topic, id)
	if topic == "photo" then
		Mdc.forgetPhoto(id)
	end
	if current and current.page.changed then
		current.page.changed(topic, id)
	end
end)

---- Dialogs

--[[
	Asks for some values. fields: { { id, label, kind, ... }, ... }, where kind is
		"text"		with value, placeholder and length
		"memo"		the same with several lines
		"choice"	with value and items = { { value, text }, ... }. isVisible(values) can hide it
		"switch"	with value
		"note"		only the label, over several lines
	run(values) is called with the button. It should use Mdc.send, which closes the dialog.
]]
function Mdc.form(form)
	UI.removeFields("form:")
	dialog = form
	form.values = {}
	for _, field in ipairs(form.fields) do
		field.kind = field.kind or "text"
		form.values[field.id or field] = field.value
	end
end

function Mdc.confirm(title, text, button, run)
	Mdc.form({ title = title, button = button, style = "danger", fields = { { kind = "note", label = text } }, run = run })
end

function Mdc.closeDialog()
	dialog = nil
	UI.removeFields("form:")
end

local FIELD_HEIGHTS = { text = 82, memo = 176, choice = 82, switch = 46 }
local DIALOG_WIDTH = 560

local function isVisible(field)
	return not field.isVisible or field.isVisible(dialog.values)
end

local function getFieldHeight(field)
	if field.kind == "note" then
		return #UI.wrap(field.label, DIALOG_WIDTH - 56, 11) * 22 + 14
	end
	return FIELD_HEIGHTS[field.kind]
end

local function runDialog()
	if dialog.isBusy then
		return
	end
	for _, field in ipairs(dialog.fields) do
		if field.kind == "text" or field.kind == "memo" then
			dialog.values[field.id] = UI.getFieldText("form:" .. field.id) or field.value or ""
		end
	end
	dialog.isBusy = true
	dialog.run(dialog.values)
end

local function drawField(field, x, y, width, isFirst)
	if field.kind == "note" then
		UI.lines(field.label, x, y, width, 12, COLORS.text)
		return
	elseif field.kind == "switch" then
		UI.toggle(field.label, x, y + 4, width, dialog.values[field.id], function()
			dialog.values[field.id] = not dialog.values[field.id]
		end)
		return
	end
	UI.text(field.label, x, y, width, 22, COLORS.soft, 10)
	if field.kind == "choice" then
		UI.dropdown("form:" .. field.id, x, y + 24, width, 42, field.items, dialog.values[field.id], function(value)
			dialog.values[field.id] = value
		end)
	elseif field.kind == "memo" then
		UI.memo("form:" .. field.id, x, y + 24, width, 136, { text = field.value, length = field.length, placeholder = field.placeholder, isFocused = isFirst })
	else
		UI.field("form:" .. field.id, x, y + 24, width, 42, { text = field.value, length = field.length, placeholder = field.placeholder, isFocused = isFirst })
	end
end

local function drawDialog(screen)
	UI.startDialog()
	UI.rectangle(screen.x, screen.y, screen.width, screen.height, { 6, 8, 12 }, 170)
	local height = 160 + (dialog.problem and 30 or 0)
	for _, field in ipairs(dialog.fields) do
		height = height + (isVisible(field) and getFieldHeight(field) or 0)
	end
	local width = DIALOG_WIDTH
	local x, y = screen.x + (screen.width - width) / 2, screen.y + (screen.height - height) / 2
	UI.box(x - 1, y - 1, width + 2, height + 2, COLORS.line, 255, 12)
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	UI.text(dialog.title, x + 28, y + 20, width - 90, 32, COLORS.text, 14)
	UI.iconButton(ICONS.close, x + width - 54, y + 18, 36, Mdc.closeDialog)

	local top = y + 72
	for index, field in ipairs(dialog.fields) do
		if isVisible(field) then
			drawField(field, x + 28, top, width - 56, index == 1)
			top = top + getFieldHeight(field)
		end
	end
	if dialog.problem then
		UI.text(dialog.problem, x + 28, top - 6, width - 56, 26, COLORS.danger, 11)
		top = top + 30
	end
	UI.button("Cancel", x + width - 28 - 170 - 12 - 120, top + 8, 120, 42, Mdc.closeDialog)
	UI.button(dialog.button or "Save", x + width - 28 - 170, top + 8, 170, 42, runDialog, dialog.style == "danger" and "warn" or "accent", dialog.isBusy)
end

---- Small parts that several pages use

function Mdc.drawPanel(x, y, width, height, title)
	UI.box(x, y, width, height, COLORS.panel, 255, 10)
	if title then
		UI.text(title, x + 20, y + 10, width - 40, 30, COLORS.soft, 11)
	end
end

-- A small colored label. Returns its width.
function Mdc.drawTag(text, x, y, color)
	local width = UI.getTextWidth(text, 9) + 18
	UI.box(x, y, width, 22, color, 45, 11)
	UI.text(text, x, y, width + 4, 21, color, 9, "center")
	return width
end

function Mdc.drawEmpty(text, area)
	UI.text(text, area.x, area.y + area.height / 2 - 20, area.width, 40, COLORS.soft, 12, "center")
end

-- The title of a page. Returns the height that is used.
function Mdc.drawTitle(title, area, subtitle)
	local x = area.x
	if Mdc.canGoBack() then
		UI.iconButton(ICONS.back, x - 8, area.y - 3, 40, Mdc.goBack)
		x = x + 40
	end
	UI.text(title, x, area.y, area.width - 40, 34, COLORS.text, 17)
	if subtitle then
		UI.text(subtitle, x + UI.getTextWidth(title, 17) + 16, area.y + 4, area.width / 2, 32, COLORS.soft, 11)
	end
	return 54
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- From a number of seconds or a text of the database, such as "2026-12-28 18:30:00"
function Mdc.getDate(value)
	local seconds = tonumber(value)
	if seconds then
		local time = getRealTime(seconds)
		return ("%d %s %d, %02d:%02d"):format(time.monthday, MONTHS[time.month + 1], time.year + 1900, time.hour, time.minute)
	end
	local year, month, day, hour, minute = tostring(value or ""):match("(%d+)-(%d+)-(%d+) (%d+):(%d+)")
	if year and MONTHS[tonumber(month)] then
		return ("%d %s %s, %s:%s"):format(tonumber(day), MONTHS[tonumber(month)], year, hour, minute)
	end
	return value and tostring(value) or "Unknown"
end

-- Sets the destination of the GPS, with a green blip on the radar.
function Mdc.setGPS(x, y, name)
	triggerEvent("gps:setDestination", localPlayer, x, y)
	Mdc.notify("GPS: " .. name .. ". The place is marked green on your map.")
end

---- The laptop

-- Keeps the picture of the game before the camera is moved away. onTaken is called when that is done.
local onSnapshot
function Mdc.takeSnapshot(onTaken)
	snapshot = snapshot or dxCreateScreenSource(screenWidth, screenHeight)
	onSnapshot = onTaken
end

addEventHandler("onClientHUDRender", root, function()
	if onSnapshot then
		if snapshot then
			dxUpdateScreenSource(snapshot, true)
		end
		local run = onSnapshot
		onSnapshot = nil
		run()
	end
end)

local function getScreen()
	local x = UI.width - WIDTH - 40
	if x < CHAT_WIDTH then
		x = (UI.width - WIDTH) / 2
	end
	local y = (UI.height - HEIGHT) / 2
	return { x = x + CASE, y = y + CASE, width = WIDTH - 2 * CASE, height = HEIGHT - 2 * CASE - 22 }
end

local function drawMenu(screen)
	UI.rectangle(screen.x, screen.y + BAR, MENU, screen.height - BAR, COLORS.side)
	local y = screen.y + BAR + 18
	local marked = current.page.parent or current.page.id
	for _, page in ipairs(order) do
		if page.name and (not page.isAllowed or page.isAllowed(access)) then
			local isMarked = marked == page.id
			local isHovered = UI.area(screen.x + 10, y, MENU - 20, 46, function()
				Mdc.show(page.id)
			end)
			if isMarked or isHovered then
				UI.box(screen.x + 10, y, MENU - 20, 46, isMarked and COLORS.row or COLORS.panel, 255, 9)
			end
			if isMarked then
				UI.box(screen.x + 10, y + 11, 4, 24, COLORS.accent, 255, 2)
			end
			UI.icon(page.icon, screen.x + 27, y + 12, 22, isMarked and COLORS.accent or COLORS.soft)
			UI.text(page.name, screen.x + 62, y, MENU - 80, 46, isMarked and COLORS.text or COLORS.soft, 12)
			y = y + 52
		end
	end
	UI.text(access.isAdmin and "Administrator" or "Signed in", screen.x + 24, screen.y + screen.height - 62, MENU - 40, 20, COLORS.soft, 9)
	UI.text(access.name, screen.x + 24, screen.y + screen.height - 44, MENU - 40, 24, COLORS.text, 11)
end

local function drawBar(screen)
	UI.rectangle(screen.x, screen.y, screen.width, BAR, COLORS.side)
	UI.rectangle(screen.x, screen.y + BAR - 1, screen.width, 1, COLORS.row)
	UI.box(screen.x + 20, screen.y + 13, 28, 28, COLORS.accent, 255, 7)
	UI.icon(ICONS.lock, screen.x + 25, screen.y + 18, 18, COLORS.onAccent)
	UI.text(access.group.name or "MDC", screen.x + 60, screen.y, 300, BAR, COLORS.text, 13)
	UI.text("Mobile Data Computer", screen.x + 72 + UI.getTextWidth(access.group.name or "MDC", 13), screen.y + 2, 300, BAR, COLORS.soft, 10)

	local time = getRealTime()
	local right = screen.x + screen.width
	UI.text(("%02d:%02d"):format(time.hour, time.minute), right - 200, screen.y, 120, BAR, COLORS.text, 13, "right")
	UI.text(("%d %s"):format(time.monthday, MONTHS[time.month + 1]), right - 320, screen.y + 1, 170, BAR, COLORS.soft, 10, "right")
	if UI.iconButton(ICONS.close, right - 52, screen.y + 8, 38, Mdc.close) then
		UI.text("Close", right - 130, screen.y, 74, BAR, COLORS.soft, 10, "right")
	end

	-- The search works from every page.
	local width = 360
	local x = screen.x + 560
	UI.field("search", x, screen.y + 9, width, 36, { placeholder = "Name, plate, VIN, phone or ZIP code", length = 60 })
	UI.iconButton(ICONS.search, x + width - 38, screen.y + 9, 36, Mdc.search)
end

function Mdc.search()
	local text = UI.getFieldText("search") or ""
	if text:gsub("%s", "") == "" then
		return
	end
	Mdc.show("results", text)
end

local function draw()
	if car and getPedOccupiedVehicle(localPlayer) ~= car then
		return Mdc.close()
	end
	local screen = getScreen()
	if Mdc.isWatching() and snapshot then
		dxDrawImage(0, 0, screenWidth, screenHeight, snapshot)
	end
	UI.rectangle(0, 0, UI.width, UI.height, { 5, 6, 9 }, 110)
	UI.box(screen.x - CASE - 2, screen.y - CASE - 2, WIDTH + 4, HEIGHT + 4, COLORS.line, 255, 24)
	UI.box(screen.x - CASE, screen.y - CASE, WIDTH, HEIGHT, COLORS.case, 255, 22)
	UI.circle(screen.x + screen.width / 2, screen.y - 8, 2.5, { 40, 46, 58 })
	UI.text("SAN ANDREAS  PUBLIC SAFETY", screen.x, screen.y + screen.height + 6, screen.width, 24, { 78, 88, 106 }, 9, "center")
	UI.circle(screen.x + 14, screen.y + screen.height + 18, 3, COLORS.good)
	UI.rectangle(screen.x, screen.y, screen.width, screen.height, COLORS.background)

	drawBar(screen)
	drawMenu(screen)
	Mdc.screen = screen
	Mdc.area = { x = screen.x + MENU + 30, y = screen.y + BAR + 22, width = screen.width - MENU - 60, height = screen.height - BAR - 44 }
	current.page.draw(Mdc.area)
	if not access then
		return -- the page closed the computer
	end
	if dialog then
		drawDialog(screen)
	end
	local age = toast and getTickCount() - toast.tick
	if age and age < TOAST_TIME then
		local width = math.min(700, UI.getTextWidth(toast.text, 11) + 60)
		local x, y = screen.x + MENU + (screen.width - MENU - width) / 2, screen.y + screen.height - 66
		UI.box(x, y, width, 44, COLORS.row, 255, 10)
		UI.box(x, y, 5, 44, toast.isBad and COLORS.danger or COLORS.good, 255, 2)
		UI.text(toast.text, x + 24, y, width - 36, 44, COLORS.text, 11)
	end
end

local function pressKey(key)
	if key == "enter" or key == "num_enter" then
		if dialog then
			local hasMemo = false
			for _, field in ipairs(dialog.fields) do
				hasMemo = hasMemo or field.kind == "memo" and UI.isFieldFocused("form:" .. field.id)
			end
			if not hasMemo then
				runDialog()
			end
		elseif UI.isFieldFocused("search") then
			Mdc.search()
		elseif current.page.key then
			current.page.key(key)
		end
	elseif key == "escape" then
		if dialog then
			Mdc.closeDialog()
		elseif not (current.page.key and current.page.key(key)) then
			Mdc.close()
		end
	elseif not dialog and current.page.key then
		current.page.key(key)
	end
end

---- Opening and closing

function Mdc.isOpen()
	return access ~= nil
end

function Mdc.close()
	if not access then
		return
	end
	if current and current.page.close then
		current.page.close()
	end
	access, current, history, dialog, toast, car, waiting = nil, nil, {}, nil, nil, nil, {}
	UI.close()
	Mdc.forgetPhotos()
	if snapshot and not Mdc.isWatching() then
		destroyElement(snapshot)
		snapshot = nil
	end
	setElementData(localPlayer, "exclusiveGUI", false, false)
	triggerServerEvent("mdc:closed", resourceRoot)
end

addEvent("mdc:open", true)
addEventHandler("mdc:open", resourceRoot, function(newAccess)
	if access then
		if newAccess.person then
			Mdc.show("person", newAccess.person)
		end
		return
	elseif getElementData(localPlayer, "exclusiveGUI") then
		outputChatBox("Close the other window first.", 255, 155, 155)
		return triggerServerEvent("mdc:closed", resourceRoot)
	end
	access, car = newAccess, getPedOccupiedVehicle(localPlayer) or nil
	setElementData(localPlayer, "exclusiveGUI", true, false)
	UI.open({ draw = draw, key = pressKey, hasDialog = function() return dialog ~= nil end })
	Mdc.show("home")
	local person = newAccess.person or Mdc.reopenAt -- after taking a photo
	Mdc.reopenAt = nil
	if person then
		Mdc.show("person", person)
	end
end)

local checked = { tick = 0 } -- the HUD asks in each frame

-- Whether the vehicle that the player sits in has a police computer
function hasMDCPermissions()
	local vehicle = getPedOccupiedVehicle(localPlayer)
	if not vehicle then
		return false
	elseif checked.vehicle ~= vehicle or getTickCount() - checked.tick > 1000 then
		local faction = tonumber(getElementData(vehicle, "faction")) or -1
		local isAllowed = faction > 0 and exports.factions:isPlayerInFaction(localPlayer, faction) or exports.global:hasItem(vehicle, MDC_ITEM)
		checked = { vehicle = vehicle, tick = getTickCount(), isAllowed = isAllowed and true or false }
	end
	return checked.isAllowed
end

local function start(fromComputer)
	if access then
		Mdc.close()
	elseif fromComputer == true or hasMDCPermissions() then
		triggerServerEvent("mdc:start", resourceRoot)
	else
		outputChatBox("You are not near a mobile data computer.", 255, 155, 155)
	end
end

addCommandHandler("mdc", function()
	start()
end, false, false)

addEvent("mdc:loginW") -- the HUD, and the computers at desks with "true"
addEventHandler("mdc:loginW", localPlayer, start)

addEventHandler("onClientPlayerWasted", localPlayer, Mdc.close)
addEventHandler("onClientResourceStop", resourceRoot, Mdc.close)
