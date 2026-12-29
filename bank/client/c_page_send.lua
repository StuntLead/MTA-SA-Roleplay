-- Sending money, once or again and again, and asking somebody for money

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local SEARCH_DELAY = 300
local MIN_LETTERS = 3
local ROW = 54
local FIRST = { { 0, "Today" }, { 1, "Tomorrow" }, { 7, "In a week" }, { 14, "In 2 weeks" } }

local contacts, found -- { saved, recent } and the result of the search, or nothing
local target -- { id, name }
local isAsking, days, first
local searched, typedAt -- the text of the last search, and when it was changed
local isBusy

local function loadContacts()
	Bank.ask("contacts", nil, function(result)
		contacts = result
	end)
end

local function isSaved(id)
	for _, contact in ipairs(contacts and contacts.saved or {}) do
		if contact.id == id then
			return true
		end
	end
	return false
end

local function toggleContact(contact)
	local willSave = not isSaved(contact.id)
	Bank.send("contact.set", { target = contact.id, isSaved = willSave }, contact.name .. (willSave and " is in your contacts now." or " isn't in your contacts any more."), loadContacts)
end

local function search(text)
	if text ~= searched then
		searched, typedAt = text, getTickCount()
	elseif typedAt and getTickCount() - typedAt > SEARCH_DELAY then
		typedAt = nil
		if utf8.len(text) < MIN_LETTERS then
			found = nil
			return
		end
		Bank.ask("search", { text = text }, function(result)
			if searched == text then
				found = result
			end
		end)
	end
end

-- The rows of the list: { title } or a contact
local function getRows()
	if found then
		return #found > 0 and found or { { title = "Nobody with this name" } }
	end
	local rows = {}
	for _, part in ipairs({ { "Your contacts", "saved" }, { "Sent before", "recent" } }) do
		local isFirst = true
		for _, contact in ipairs(contacts and contacts[part[2]] or {}) do
			if part[2] == "saved" or not isSaved(contact.id) then
				if isFirst then
					table.insert(rows, { title = part[1] })
					isFirst = false
				end
				table.insert(rows, contact)
			end
		end
	end
	return rows
end

local function drawPeople(x, y, width, height)
	Bank.drawPanel(x, y, width, height)
	search(UI.field("page:search", x + 16, y + 16, width - 32, 44, { placeholder = "Search a person or a faction", length = 40, isFocused = not target }))
	local rows = getRows()
	if #rows == 0 then
		UI.text("Type at least 3 letters of a name.", x, y + height / 2 - 20, width, 26, COLORS.soft, 11, "center")
		UI.text("With the star you keep somebody in this list.", x, y + height / 2 + 6, width, 24, COLORS.soft, 10, "center")
		return
	end
	local canSave = not Bank.isAt("atm")
	UI.list("page:people", x + 10, y + 72, width - 20, height - 84, ROW, #rows, function(index, rowX, rowY, rowWidth)
		local row = rows[index]
		if row.title then
			return UI.text(row.title, rowX + 10, rowY + 14, rowWidth - 20, 34, COLORS.soft, 10)
		end
		local isHovered = UI.area(rowX, rowY, rowWidth, ROW - 4, function() target = row end)
		local isChosen = target and target.id == row.id
		if isChosen or isHovered then
			UI.box(rowX, rowY, rowWidth, ROW - 4, isChosen and COLORS.hover or COLORS.row, 255, 10)
		end
		Bank.drawFace(row.name, row.id < 0, rowX + 10, rowY + 8, 34)
		UI.text(row.name, rowX + 56, rowY, rowWidth - 104, ROW - 4, COLORS.text, 11)
		if canSave then
			UI.iconButton(ICONS.star, rowX + rowWidth - 42, rowY + 8, 34, function() toggleContact(row) end, isSaved(row.id) and COLORS.accent or nil)
		end
	end)
end

local function getProblem(amount, reason)
	if (Bank.getInfo().hours or 0) < Bank.MIN_HOURS then
		return "You can do this after " .. Bank.MIN_HOURS .. " hours of playing."
	elseif not target then
		return "Choose somebody on the left."
	elseif not amount then
		return "Type an amount, for example 5000 or 5k."
	elseif not isAsking and (days == 0 or first == 0) and amount > Bank.getMoney() then
		return "There isn't enough money on the account."
	elseif reason:gsub("%s", "") == "" then
		return "Write what it is for."
	end
end

local function run()
	local amount, reason = Bank.readAmount(UI.getFieldText("page:amount")), UI.getFieldText("page:reason") or ""
	local problem = getProblem(amount, reason)
	if isBusy then
		return
	elseif problem then
		return Bank.notify(problem, true)
	end
	isBusy = true
	local message = Bank.format(amount) .. " sent to " .. target.name .. "."
	if isAsking then
		message = target.name .. " got your request."
	elseif days > 0 then
		message = "The standing order to " .. target.name .. " is saved."
	end
	local isOrder, wasAsking = days > 0, isAsking
	Bank.send(isAsking and "ask" or "send", { target = target.id, amount = amount, reason = reason, days = days, first = first }, message, function(result)
		isBusy = false
		if result then
			UI.setFieldText("page:amount", "")
			UI.setFieldText("page:reason", "")
			if wasAsking then
				Bank.show("requests")
			elseif isOrder then
				Bank.show("orders")
			else
				loadContacts()
			end
		end
	end)
end

local function drawForm(x, y, width, height)
	Bank.drawPanel(x, y, width, height)
	local inner = width - 48
	x, y = x + 24, y + 20
	UI.text(isAsking and "From" or "To", x, y, inner, 22, COLORS.soft, 10)
	UI.box(x, y + 26, inner, 58, COLORS.row, 255, 10)
	if target then
		Bank.drawFace(target.name, target.id < 0, x + 12, y + 36, 38)
		UI.text(target.name, x + 64, y + 26, inner - 80, 58, COLORS.text, 13)
	else
		UI.text("Choose somebody on the left", x + 16, y + 26, inner - 32, 58, COLORS.soft, 11)
	end
	y = y + 102
	UI.text("Amount", x, y, inner, 22, COLORS.soft, 10)
	local amount = Bank.readAmount(UI.field("page:amount", x, y + 26, inner, 46, { placeholder = "5000 or 5k", length = 14, hint = "$" }))
	y = y + 90
	UI.text("What it is for", x, y, inner, 22, COLORS.soft, 10)
	local reason = UI.field("page:reason", x, y + 26, inner, 46, { placeholder = "Rent, car, dinner...", length = 100 })
	y = y + 90
	if not isAsking and not Bank.isAt("atm") then
		local half = (inner - 14) / 2
		UI.text("How often", x, y, half, 22, COLORS.soft, 10)
		UI.dropdown("page:days", x, y + 26, half, 44, Bank.REPEATS, days, function(value) days = value end)
		if days > 0 then
			UI.text("First time", x + half + 14, y, half, 22, COLORS.soft, 10)
			UI.dropdown("page:first", x + half + 14, y + 26, half, 44, FIRST, first, function(value) first = value end)
		end
		y = y + 90
	end
	local problem = getProblem(amount, reason)
	UI.text(problem or isAsking and "They get a message and can say yes or no." or days > 0 and "The bank pays this until you stop it." or "Sent money can't be taken back.", x, y, inner, 26, COLORS.soft, 10)
	local text = isAsking and "Ask for" or days > 0 and "Save order over" or "Send"
	UI.button(amount and text .. " " .. Bank.format(amount) or isAsking and "Ask for money" or "Send money", x, y + 34, inner, 54, run, "accent", problem ~= nil or isBusy)
end

Bank.addPage("send", {
	name = "Send money", icon = ICONS.send,
	-- data: { isAsking, days }
	open = function(data)
		data = data or {}
		contacts, found, target, searched, typedAt, isBusy = nil, nil, nil, nil, nil, false
		isAsking, days, first = data.isAsking == true, data.days or 0, 0
		loadContacts()
	end,
	reload = loadContacts,
	draw = function(area)
		Bank.drawTitle(area, isAsking and "Ask for money" or "Send money", Bank.format(Bank.getMoney()) .. " on the account of " .. Bank.getAccountName())
		if not Bank.isAt("atm") then
			local x = area.x + area.width - 268
			x = x + UI.chip("Send", x, area.y + 4, 34, not isAsking, function() isAsking = false end) + 8
			UI.chip("Ask for money", x, area.y + 4, 34, isAsking, function() isAsking, days = true, 0 end)
		end
		local top, left = area.y + 74, 400
		drawPeople(area.x, top, left, area.height - 74)
		drawForm(area.x + left + 20, top, area.width - left - 20, area.height - 74)
	end,
	key = function(key)
		if key == "enter" and (UI.isFieldFocused("page:amount") or UI.isFieldFocused("page:reason")) then
			run()
		end
	end,
})
