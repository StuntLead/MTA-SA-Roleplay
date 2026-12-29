--[[
	The window of the bank: opening it, its menu, dialogs, and the questions to the server.

	Each part of the menu is a page, see Bank.addPage. A page is drawn in an area { x, y, width, height }, in the units of UI
	(c_ui.lua). At an ATM the window starts with the card and its PIN, see c_atm.lua.
]]

local WIDTH, HEIGHT, MENU, MARGIN = 1180, 760, 232, 28
local PHONE_WIDTH = 300 -- in pixels, the window leaves the phone free
local TOAST_TIME = 5000
local COUNTER_RANGE = 8
local DIALOG_WIDTH = 480
local COLORS = UI.COLORS

local ICONS = {
	bank = "M3 9l9-5 9 5zM5 12v6M9.500 12v6M14.500 12v6M19 12v6M3 21h18", close = "M6 6l12 12M18 6L6 18", home = "M4 11l8-7 8 7M6 10v10h12V10M10 20v-6h4v6",
	cash = "M3 7h18v11H3zM12 9.500a3 3 0 1 0 0 6a3 3 0 1 0 0-6M6 10v.2M18 15v.2", send = "M4 12l16-8-6 17-3-7zM11 14l9-10", clock = "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 8v4.500l3 2",
	ask = "M5 5h14v11h-7l-4 4v-4H5zM12 8v5M10 11l2 2 2-2", list = "M8 6h12M8 12h12M8 18h12M4 6h.2M4 12h.2M4 18h.2", card = "M3 6h18v13H3zM3 10h18M6 15h4",
	star = "M12 4l2.400 5 5.600.700-4.100 3.800 1.100 5.500-5-2.800-5 2.800 1.100-5.500L4 9.700 9.600 9z", lock = "M6 11h12v9H6zM8.500 11V8a3.500 3.500 0 0 1 7 0v3", trash = "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13",
	pause = "M9 6v12M15 6v12", play = "M8 5l11 7-11 7z", group = "M9 5a3.500 3.500 0 1 0 0 7a3.500 3.500 0 1 0 0-7M3 20c0-4 3-5.500 6-5.500s6 1.500 6 5.500M16 5.500a3 3 0 0 1 0 6M17.500 15c2 .6 3.500 2 3.500 5",
	plus = "M12 5v14M5 12h14", check = "M5 13l4 4 10-10", percent = "M6 18L18 6M8 5.500a2.500 2.500 0 1 0 0 5a2.500 2.500 0 1 0 0-5M16 13.500a2.500 2.500 0 1 0 0 5a2.500 2.500 0 1 0 0-5",
	car = "M4 16v-4l2-5h12l2 5v4zM4 12h16M7 16v2.500M17 16v2.500M7 14v.1M17 14v.1", shop = "M4 9l1.500-5h13L20 9zM5 9v11h14V9M9 20v-6h6v6",
	vault = "M4 4h16v16H4zM12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 8v2M12 14v2M8 12h2M14 12h2M7 20v1.500M17 20v1.500",
}
Bank.ICONS = ICONS

local pages, order = {}, {}
local info -- while it is open: what the server sent
local view -- what is drawn: { draw, key }
local account, current -- the ID of the shown account, and { page, data }
local dialog, toast
local balances, requests = {}, {} -- by account
local waiting, lastNumber = {}, 0 -- [number] = the function for the answer
local startX, startY, startZ
local isReloadPlanned = false

---- The server

-- Asks the server about the shown account. onAnswer(result, problem) is called if the window is still open then.
function Bank.ask(name, data, onAnswer)
	lastNumber = lastNumber + 1
	waiting[lastNumber] = onAnswer
	data = data or {}
	data.account = account
	triggerServerEvent("bank:ask", resourceRoot, lastNumber, name, data)
end

addEvent("bank:answer", true)
addEventHandler("bank:answer", resourceRoot, function(number, result, problem, isOver)
	local onAnswer = waiting[number]
	waiting[number] = nil
	if isOver then -- the ATM kept the card
		Bank.close()
		exports.hud:sendBottomNotification(localPlayer, Bank.NAME, problem or "The ATM has ended this.")
	elseif onAnswer and view then
		onAnswer(result or nil, problem or nil)
	end
end)

function Bank.notify(text, isBad)
	toast = { text = text, isBad = isBad, tick = getTickCount() }
	UI.playSound(not isBad)
end

-- Something that changes data. Shows the problem, or a short message and calls onDone(result).
function Bank.send(name, data, message, onDone)
	local asked = account
	Bank.ask(name, data, function(result, problem)
		if problem then
			if dialog then
				dialog.problem, dialog.isBusy = problem, false
				UI.playSound(false)
			else
				Bank.notify(problem, true)
			end
			return onDone and onDone(nil, problem)
		end
		dialog = nil
		if type(result) == "table" then
			balances[asked] = result.balance or balances[asked]
			if info and result.card ~= nil then
				info.card = result.card or nil
			end
			if info and info.card and result.left then
				info.card.left = result.left
			end
		end
		if message then
			Bank.notify(message)
		end
		if onDone then
			onDone(result)
		end
	end)
end

---- What is known

function Bank.getAccount()
	return account
end

function Bank.isFaction()
	return account ~= nil and account < 0
end

function Bank.getInfo()
	return info
end

function Bank.isAt(place)
	return info ~= nil and info.place == place
end

function Bank.getAccountName()
	for _, item in ipairs(info.accounts) do
		if item.id == account then
			return item.name
		end
	end
	return ""
end

-- The own money and the one of factions is known at once, the rest is what the server said last.
function Bank.getMoney()
	if account == tonumber(getElementData(localPlayer, "dbid")) then
		return tonumber(getElementData(localPlayer, "bankmoney")) or 0
	end
	return balances[account] or 0
end

function Bank.getCash()
	return tonumber(getElementData(localPlayer, "money")) or 0
end

-- Understands "5000", "$5,000", "5k" and "1.5m". Returns a whole number, or nothing.
function Bank.readAmount(text)
	local number, unit = tostring(text or ""):lower():gsub("[%s$,]", ""):match("^(%d+%.?%d*)([km]?)$")
	number = tonumber(number)
	return number and Bank.checkAmount(math.floor(number * (unit == "k" and 1000 or unit == "m" and 1000000 or 1) * 100 + 0.5) / 100)
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

function Bank.getDate(seconds, isShort)
	local time = getRealTime(seconds)
	local day = ("%d %s"):format(time.monthday, MONTHS[time.month + 1])
	return isShort and day or ("%s, %02d:%02d"):format(day, time.hour, time.minute)
end

---- Pages

--[[
	page: { name, icon, isAllowed(), open(data), draw(area), key(key), reload(), getBadge() }
	reload is called after something changed on the account, and when another account was chosen.
]]
function Bank.addPage(id, page)
	page.id = id
	pages[id] = page
	table.insert(order, page)
end

function Bank.show(id, data)
	local page = pages[id]
	if not info or not page or page.isAllowed and not page.isAllowed() then
		return
	end
	UI.removeFields("page:")
	current = { page = page, data = data }
	page.open(data)
end

function Bank.isShown(id)
	return current ~= nil and current.page.id == id
end

function Bank.reload()
	if info and current and current.page.reload then
		current.page.reload()
	end
end

function Bank.setRequests(id, count)
	requests[id] = count
end

local function chooseAccount(id)
	if id ~= account then
		account = id
		Bank.show(pages[current.page.id].isAllowed and not pages[current.page.id].isAllowed() and "home" or current.page.id)
	end
end

addEvent("bank:changed", true)
addEventHandler("bank:changed", resourceRoot, function(changed)
	if info and changed == account then
		Bank.reload()
	end
end)

addEventHandler("onClientElementDataChange", localPlayer, function(key)
	if key == "bankmoney" and info and not isReloadPlanned then
		isReloadPlanned = true
		setTimer(function()
			isReloadPlanned = false
			Bank.reload()
		end, 600, 1)
	end
end)

---- Dialogs

-- { title, text, button, style, label, placeholder, length, run(value) }. With a label there is a box to type into.
-- run should use Bank.send, which closes the dialog.
function Bank.openDialog(newDialog)
	UI.removeFields("dialog:")
	dialog = newDialog
end

local function closeDialog()
	dialog = nil
	UI.removeFields("dialog:")
end

local function runDialog()
	if not dialog.isBusy then
		dialog.isBusy, dialog.problem = true, nil
		dialog.run(UI.getFieldText("dialog:value"))
	end
end

local function drawDialog(window)
	UI.startDialog()
	UI.box(window.x, window.y, WIDTH, HEIGHT, { 6, 8, 11 }, 170, 18)
	local lines = UI.wrap(dialog.text, DIALOG_WIDTH - 56, 11)
	local height = 150 + #lines * 22 + (dialog.label and 84 or 0) + (dialog.problem and 34 or 0)
	local x, y = window.x + (WIDTH - DIALOG_WIDTH) / 2, window.y + (HEIGHT - height) / 2
	UI.box(x - 1, y - 1, DIALOG_WIDTH + 2, height + 2, COLORS.line, 255, 14)
	UI.box(x, y, DIALOG_WIDTH, height, COLORS.panel, 255, 14)
	UI.text(dialog.title, x + 28, y + 20, DIALOG_WIDTH - 56, 34, COLORS.text, 15)
	UI.lines(dialog.text, x + 28, y + 62, DIALOG_WIDTH - 56, 8, COLORS.soft)
	local top = y + 74 + #lines * 22
	if dialog.label then
		UI.text(dialog.label, x + 28, top, 300, 22, COLORS.soft, 10)
		UI.field("dialog:value", x + 28, top + 24, DIALOG_WIDTH - 56, 42, { placeholder = dialog.placeholder, length = dialog.length, isFocused = true, error = dialog.problem ~= nil })
		top = top + 84
	end
	if dialog.problem then
		UI.text(dialog.problem, x + 28, top, DIALOG_WIDTH - 56, 26, COLORS.danger, 10)
		top = top + 34
	end
	UI.button("Cancel", x + DIALOG_WIDTH - 340, top + 6, 120, 42, closeDialog)
	UI.button(dialog.button, x + DIALOG_WIDTH - 208, top + 6, 180, 42, runDialog, dialog.style or "accent", dialog.isBusy)
end

---- Small parts that several pages use

function Bank.drawPanel(x, y, width, height, title)
	UI.box(x, y, width, height, COLORS.panel, 255, 12)
	if title then
		UI.text(title, x + 20, y + 12, width - 40, 28, COLORS.soft, 11)
	end
end

function Bank.drawTitle(area, title, subtitle)
	UI.text(title, area.x, area.y - 4, area.width, 36, COLORS.text, 17)
	if subtitle then
		UI.text(subtitle, area.x, area.y + 30, area.width, 24, COLORS.soft, 10)
	end
end

function Bank.drawEmpty(text, x, y, width, height)
	UI.text(text, x, y + height / 2 - 16, width, 32, COLORS.soft, 11, "center")
end

-- A round sign with the first letters of a person, or the sign of a faction
function Bank.drawFace(name, isFaction, x, y, size)
	UI.box(x, y, size, size, isFaction and COLORS.hover or COLORS.line, 255, size / 2)
	if isFaction then
		UI.icon(ICONS.group, x + size * 0.25, y + size * 0.25, size * 0.5, COLORS.accent)
	else
		local first, last = tostring(name):match("%a"), tostring(name):match(" (%a)[^ ]*$")
		UI.text(((first or "?") .. (last or "")):upper(), x, y - 1, size, size, COLORS.text, size * 0.27, "center")
	end
end

-- One booking in a list
function Bank.drawBooking(row, x, y, width, height)
	local color = row.isOut and COLORS.moneyOut or COLORS.moneyIn
	UI.box(x, y + height / 2 - 16, 32, 32, color, 45, 16)
	UI.icon(row.isOut and "M12 5v13M7 13l5 5 5-5" or "M12 19V6M7 11l5-5 5 5", x + 8, y + height / 2 - 8, 16, color)
	local title = row.name or Bank.getReason(row) or row.category
	local reason = row.name and Bank.getReason(row)
	local text = row.category
	if reason and reason ~= "" then
		text = reason
	elseif row.details and row.details ~= "" then
		text = row.details
	elseif row.kind == 0 or row.kind == 1 then
		text = row.isOut and "Taken out" or "Paid in"
	end
	UI.text(title, x + 46, y + height / 2 - 21, width - 230, 22, COLORS.text, 11)
	UI.text(Bank.getDate(row.time) .. (text ~= title and "  -  " .. text or ""), x + 46, y + height / 2 - 1, width - 200, 20, COLORS.soft, 9)
	UI.text((row.isOut and "-" or "+") .. Bank.format(row.amount), x + width - 170, y, 170, height, COLORS.text, 12, "right")
end

local REASONS = {
	BANKINTEREST = "Interest", STATEBENEFITS = "State benefits", WAGE = "Wage", INCOMETAX = "Income tax", VEHICLETAX = "Vehicle tax", PROPERTYTAX = "Property tax", HOUSERENT = "Rent",
}

-- What a booking was for. Old parts of the server write codes instead of texts.
function Bank.getReason(row)
	local reason = row.reason
	if row.kind == 9 and tonumber(reason) then
		return ("Fuel, %d liters"):format(math.ceil(tonumber(reason)))
	end
	return reason and reason ~= "" and (REASONS[reason] or reason) or nil
end

local CARD_INK = { { 35, 48, 63 }, { 59, 39, 7 }, { 217, 185, 120 } }

function Bank.drawCard(x, y, width, kind, name, number, isLocked)
	local height, ink = width * 350 / 560, CARD_INK[kind] or CARD_INK[1]
	UI.image("images/card_" .. kind .. ".png", x, y, width, height)
	UI.text(Bank.CARDS[kind].name:upper(), x + width * 0.5, y + height * 0.09, width * 0.42, height * 0.14, ink, width * 0.031, "right")
	if number then
		UI.text(number, x + width * 0.08, y + height * 0.56, width * 0.88, height * 0.18, ink, width * 0.047)
	end
	UI.text(name or "", x + width * 0.08, y + height * 0.77, width * 0.84, height * 0.14, ink, width * 0.036)
	if isLocked then
		UI.box(x, y, width, height, { 10, 12, 15 }, 170, width * 0.05)
		UI.icon(ICONS.lock, x + width / 2 - 18, y + height / 2 - 32, 36, COLORS.text)
		UI.text("Locked", x, y + height / 2 + 8, width, 26, COLORS.text, 12, "center")
	end
end

---- The window

function Bank.drawClose(x, y)
	UI.iconButton(ICONS.close, x, y, 40, Bank.close)
end

local function getWindow()
	local x = (UI.width - WIDTH) / 2
	if info.place == "online" or info.isOnline then
		local screenWidth = guiGetScreenSize()
		x = math.max(10, math.min(x, UI.width - WIDTH - PHONE_WIDTH * UI.width / screenWidth))
	end
	return { x = x, y = (UI.height - HEIGHT) / 2, width = WIDTH, height = HEIGHT }
end
Bank.getWindow = getWindow

local function drawMenu(window)
	local x, y = window.x, window.y
	UI.box(x, y, MENU, HEIGHT, COLORS.side, 255, 18)
	UI.rectangle(x + MENU - 20, y, 20, HEIGHT, COLORS.side)
	UI.icon(ICONS.bank, x + 24, y + 24, 38, COLORS.accent)
	UI.text("Bank of", x + 74, y + 20, 150, 22, COLORS.soft, 10)
	UI.text("Los Santos", x + 74, y + 38, 150, 26, COLORS.text, 14)

	y = y + 92
	if #info.accounts > 1 then
		local items = {}
		for index, item in ipairs(info.accounts) do
			items[index] = { item.id, item.name }
		end
		UI.dropdown("account", x + 14, y, MENU - 28, 42, items, account, chooseAccount)
	else
		UI.text(Bank.getAccountName(), x + 26, y, MENU - 40, 42, COLORS.text, 12)
	end
	y = y + 62
	local shown = {}
	for _, page in ipairs(order) do
		if not page.isAllowed or page.isAllowed() then
			table.insert(shown, page)
		end
	end
	local step = math.min(54, math.floor((window.y + HEIGHT - 72 - y) / #shown))
	local height = step - 6
	for _, page in ipairs(shown) do
		local isMarked = current.page == page
		local isHovered = UI.area(x + 12, y, MENU - 24, height, function()
			Bank.show(page.id)
		end)
		if isMarked or isHovered then
			UI.box(x + 12, y, MENU - 24, height, isMarked and COLORS.row or COLORS.panel, 255, 10)
		end
		UI.icon(page.icon, x + 28, y + height / 2 - 11, 22, isMarked and COLORS.accent or COLORS.soft)
		UI.text(page.name, x + 64, y, MENU - 110, height, isMarked and COLORS.text or COLORS.soft, 12)
		local count = page.id == "requests" and requests[account] or 0
		if count > 0 then
			UI.box(x + MENU - 54, y + height / 2 - 11, 26, 22, COLORS.accent, 255, 11)
			UI.text(count, x + MENU - 54, y + height / 2 - 11, 26, 21, COLORS.onAccent, 10, "center")
		end
		y = y + step
	end
	local place = info.name and "Served by" or info.place == "atm" and "At the ATM" or "Online"
	UI.text(place, x + 26, window.y + HEIGHT - 62, MENU - 40, 20, COLORS.soft, 9)
	UI.text(info.name or info.zone or "Mobile banking", x + 26, window.y + HEIGHT - 44, MENU - 40, 24, COLORS.text, 11)
end

-- What is on top of a window: the dialog and the last message. For other windows of this size.
local drawToast
function Bank.drawOverlays(window)
	if dialog then
		drawDialog(window)
	end
	drawToast(window)
end

function drawToast(window)
	local age = toast and getTickCount() - toast.tick
	if age and age < TOAST_TIME then
		local width = math.min(WIDTH - MENU - 60, UI.getTextWidth(toast.text, 11) + 60)
		local x, y = window.x + MENU + (WIDTH - MENU - width) / 2, window.y + HEIGHT - 64
		UI.box(x - 1, y - 1, width + 2, 46, COLORS.line, 255, 11)
		UI.box(x, y, width, 44, COLORS.hover, 255, 10)
		UI.box(x, y + 6, 5, 32, toast.isBad and COLORS.danger or COLORS.good, 255, 2)
		UI.text(toast.text, x + 24, y, width - 36, 44, COLORS.text, 11)
	end
end

local mainView = {}

function mainView.draw()
	local window = getWindow()
	UI.rectangle(0, 0, UI.width, UI.height, { 5, 6, 9 }, 90)
	UI.box(window.x - 1, window.y - 1, WIDTH + 2, HEIGHT + 2, COLORS.line, 255, 19)
	UI.box(window.x, window.y, WIDTH, HEIGHT, COLORS.background, 255, 18)
	drawMenu(window)
	current.page.draw({ x = window.x + MENU + MARGIN, y = window.y + 26, width = WIDTH - MENU - 2 * MARGIN, height = HEIGHT - 52 })
	Bank.drawClose(window.x + WIDTH - 54, window.y + 14)
	Bank.drawOverlays(window)
end

-- Whether the key was for the dialog, or closed the window
function Bank.useKey(key)
	if key == "escape" then
		if dialog then
			closeDialog()
		else
			Bank.close()
		end
		return true
	elseif dialog and (key == "enter" or key == "num_enter") then
		runDialog()
	end
	return dialog ~= nil
end

function mainView.key(key)
	if not Bank.useKey(key) and current.page.key then
		current.page.key(key == "num_enter" and "enter" or key)
	end
end

---- Opening and closing

-- newView: { draw(), key(key) }. Returns whether the window could be opened.
function Bank.openView(newView)
	if not view then
		if getElementData(localPlayer, "exclusiveGUI") or isPedDead(localPlayer) then
			triggerServerEvent("bank:closed", resourceRoot)
			return false
		end
		setElementData(localPlayer, "exclusiveGUI", true, false)
		UI.open({
			draw = function()
				local x, y, z = getElementPosition(localPlayer)
				if not (info and (info.place == "online" or info.isOnline)) and getDistanceBetweenPoints3D(x, y, z, startX, startY, startZ) > COUNTER_RANGE then
					return Bank.close()
				end
				view.draw()
			end,
			key = function(key) view.key(key) end,
			hasDialog = function() return dialog ~= nil end,
		})
	end
	UI.removeFields("")
	view, info, dialog = newView, nil, nil
	startX, startY, startZ = getElementPosition(localPlayer)
	return true
end

-- newInfo: { place, page, name, zone, hours, accounts, card, requests }
function Bank.openMain(newInfo)
	if not Bank.openView(mainView) then
		return
	end
	info, account = newInfo, newInfo.accounts[1].id
	requests = newInfo.requests or {}
	for _, item in ipairs(info.accounts) do
		balances[item.id] = item.balance
	end
	Bank.show(newInfo.page or "home")
	if not current then
		Bank.show("cash")
	end
end

-- Another window with the same dialogs, messages and questions, like the one of the stock exchange. newInfo: { place, isOnline,
-- accounts }. Returns whether it could be opened.
function Bank.openOther(newView, newInfo)
	if not Bank.openView(newView) then
		return false
	end
	info, account = newInfo, newInfo.accounts[1].id
	return true
end

addEvent("bank:open", true)
addEventHandler("bank:open", resourceRoot, Bank.openMain)

local closers = {}

-- For the other views: run() is called when the window is closed.
function Bank.onClose(run)
	table.insert(closers, run)
end

function Bank.close()
	if not view then
		return
	end
	for _, run in ipairs(closers) do
		run()
	end
	view, info, account, current, dialog, toast, waiting = nil, nil, nil, nil, nil, nil, {}
	UI.close()
	setElementData(localPlayer, "exclusiveGUI", false, false)
	triggerServerEvent("bank:closed", resourceRoot)
	if exports.phone:isPhoneGUICreated() then -- back to the apps
		setElementData(localPlayer, "exclusiveGUI", true, false)
		exports.phone:drawPhoneHome()
	end
end

addEvent("hideBankUI", true) -- the phone
addEventHandler("hideBankUI", root, Bank.close)
addEventHandler("account:changingchar", root, Bank.close)
addEventHandler("onClientChangeChar", root, Bank.close)
addEventHandler("onClientPlayerWasted", localPlayer, Bank.close)
addEventHandler("onClientResourceStop", resourceRoot, Bank.close)

---- For other resources

function hasBankMoney(player, amount)
	return (tonumber(getElementData(player, "bankmoney")) or 0) >= math.floor(math.abs(tonumber(amount) or 0))
end
