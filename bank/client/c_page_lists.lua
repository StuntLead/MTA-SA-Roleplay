-- Standing orders, requests and the history of an account

local COLORS, ICONS = UI.COLORS, Bank.ICONS

local function getRepeat(days)
	for _, item in ipairs(Bank.REPEATS) do
		if item[1] == days then
			return item[2]
		end
	end
	return "Every " .. days .. " days"
end

local function isOnline()
	return not Bank.isAt("atm")
end

---- Standing orders

local orders

local function loadOrders()
	Bank.ask("orders", nil, function(result)
		orders = result or {}
	end)
end

local function drawOrder(row, x, y, width)
	UI.box(x, y, width, 70, COLORS.panel, 255, 12)
	Bank.drawFace(row.name, row.target < 0, x + 18, y + 15, 40)
	UI.text(row.name, x + 74, y + 12, width - 460, 24, COLORS.text, 12)
	UI.text(getRepeat(row.days) .. "  -  " .. (row.reason or ""), x + 74, y + 36, width - 460, 22, COLORS.soft, 10)
	local isStopped = row.next == 0
	UI.text(isStopped and "Stopped" or "Next: " .. Bank.getDate(row.next, true), x + width - 380, y + 12, 130, 24, isStopped and COLORS.danger or COLORS.text, 11)
	UI.text(isStopped and (row.fails > 0 and "not enough money" or "by you") or row.fails > 0 and "tried again" or "", x + width - 380, y + 36, 140, 22, COLORS.soft, 10)
	UI.text(Bank.format(row.amount), x + width - 250, y, 140, 70, COLORS.text, 14, "right")
	UI.iconButton(isStopped and ICONS.play or ICONS.pause, x + width - 94, y + 16, 38, function()
		Bank.send("order.set", { id = row.id, isRunning = isStopped }, isStopped and "The order starts again tomorrow." or "The order is stopped.", loadOrders)
	end)
	UI.iconButton(ICONS.trash, x + width - 52, y + 16, 38, function()
		Bank.openDialog({
			title = "Delete this standing order?", text = ("%s doesn't get %s any more."):format(row.name, Bank.format(row.amount)), button = "Delete", style = "warn",
			run = function() Bank.send("order.remove", { id = row.id }, "The standing order is deleted.", loadOrders) end,
		})
	end)
end

Bank.addPage("orders", {
	name = "Standing orders", icon = ICONS.clock, isAllowed = isOnline,
	open = function()
		orders = nil
		loadOrders()
	end,
	reload = loadOrders,
	draw = function(area)
		Bank.drawTitle(area, "Standing orders", "The bank pays them by itself, for example your rent.")
		UI.button("New order", area.x + area.width - 210, area.y, 150, 42, function() Bank.show("send", { days = 7 }) end, "accent")
		if not orders or #orders == 0 then
			return Bank.drawEmpty(orders and "You have no standing orders." or "Loading...", area.x, area.y, area.width, area.height)
		end
		UI.list("page:orders", area.x, area.y + 74, area.width, area.height - 74, 80, #orders, function(index, x, y, width)
			drawOrder(orders[index], x, y, width)
		end)
	end,
})

---- Requests

local requests

local function loadRequests()
	Bank.ask("requests", nil, function(result)
		requests = result or { toPay = {}, asked = {} }
		Bank.setRequests(Bank.getAccount(), #requests.toPay)
	end)
end

local function drawRequest(row, x, y, width, isToPay)
	UI.box(x, y, width, 70, COLORS.panel, 255, 12)
	local name, id = isToPay and row.from or row.to, isToPay and row.account or row.payer
	Bank.drawFace(name, id < 0, x + 18, y + 15, 40)
	UI.text(name, x + 74, y + 12, width - 480, 24, COLORS.text, 12)
	UI.text(Bank.getDate(row.time, true) .. "  -  " .. (row.reason or ""), x + 74, y + 36, width - 480, 22, COLORS.soft, 10)
	UI.text(Bank.format(row.amount), x + width - 400, y, 160, 70, COLORS.text, 14, "right")
	if isToPay then
		UI.button("No", x + width - 214, y + 14, 80, 42, function()
			Bank.send("request.answer", { id = row.id, isPaid = false }, "You said no to " .. name .. ".", loadRequests)
		end)
		UI.button("Pay", x + width - 124, y + 14, 106, 42, function()
			Bank.openDialog({
				title = "Pay " .. Bank.format(row.amount) .. "?", text = name .. " gets the money at once. Sent money can't be taken back.", button = "Pay",
				run = function() Bank.send("request.answer", { id = row.id, isPaid = true }, "You paid " .. Bank.format(row.amount) .. " to " .. name .. ".", loadRequests) end,
			})
		end, "accent")
	else
		UI.text("Waiting", x + width - 200, y, 110, 70, COLORS.soft, 11, "right")
		UI.iconButton(ICONS.trash, x + width - 56, y + 16, 38, function()
			Bank.send("request.remove", { id = row.id }, "You don't ask for this any more.", loadRequests)
		end)
	end
end

Bank.addPage("requests", {
	name = "Requests", icon = ICONS.ask, isAllowed = isOnline,
	open = function()
		requests = nil
		loadRequests()
	end,
	reload = loadRequests,
	draw = function(area)
		Bank.drawTitle(area, "Requests", "A request is open for " .. Bank.REQUEST_DAYS .. " days.")
		UI.button("Ask for money", area.x + area.width - 220, area.y, 160, 42, function() Bank.show("send", { isAsking = true }) end, "accent")
		if not requests or #requests.toPay + #requests.asked == 0 then
			return Bank.drawEmpty(requests and "Nobody asks you for money, and you don't ask anybody." or "Loading...", area.x, area.y, area.width, area.height)
		end
		local rows = {}
		for _, part in ipairs({ { "They ask you", requests.toPay, true }, { "You asked", requests.asked, false } }) do
			if #part[2] > 0 then
				table.insert(rows, { title = part[1] })
				for _, row in ipairs(part[2]) do
					table.insert(rows, { request = row, isToPay = part[3] })
				end
			end
		end
		UI.list("page:requests", area.x, area.y + 62, area.width, area.height - 62, 80, #rows, function(index, x, y, width)
			local row = rows[index]
			if row.title then
				UI.text(row.title, x + 4, y + 42, width, 30, COLORS.soft, 11)
			else
				drawRequest(row.request, x, y, width, row.isToPay)
			end
		end)
	end,
})

---- History

local FILTERS = { { "all", "All" }, { "in", "In" }, { "out", "Out" } }

local bookings, filter, shown
local shownFor -- what the list was made for

local function loadHistory()
	Bank.ask("history", nil, function(result)
		bookings, shownFor = result or {}, nil
	end)
end

local function filterBookings(text)
	local key = filter .. text
	if shownFor == key then
		return
	end
	shownFor, shown = key, {}
	text = text:lower()
	for _, row in ipairs(bookings) do
		if filter == "all" or row.isOut == (filter == "out") then
			local content = table.concat({ row.name or "", row.category, Bank.getReason(row) or "", row.details or "", ("%.0f"):format(row.amount) }, " "):lower()
			if text == "" or content:find(text, 1, true) then
				table.insert(shown, row)
			end
		end
	end
end

Bank.addPage("history", {
	name = "History", icon = ICONS.list,
	open = function()
		bookings, filter, shownFor = nil, "all", nil
		loadHistory()
	end,
	reload = loadHistory,
	draw = function(area)
		Bank.drawTitle(area, "History", "The last " .. Bank.DAYS .. " days of " .. Bank.getAccountName())
		local x = area.x
		for _, item in ipairs(FILTERS) do
			x = x + UI.chip(item[2], x, area.y + 76, 32, filter == item[1], function() filter = item[1] end) + 8
		end
		local text = UI.field("page:filter", area.x + area.width - 320, area.y + 70, 320, 42, { placeholder = "Search a name, a reason or an amount", length = 40 })
		local top, height = area.y + 128, area.height - 128
		Bank.drawPanel(area.x, top, area.width, height)
		if not bookings then
			return Bank.drawEmpty("Loading...", area.x, top, area.width, height)
		end
		filterBookings(text)
		if #shown == 0 then
			return Bank.drawEmpty(#bookings == 0 and "No bookings yet" or "Nothing fits to this search", area.x, top, area.width, height)
		end
		UI.list("page:history", area.x + 20, top + 10, area.width - 30, height - 20, 56, #shown, function(index, rowX, rowY, rowWidth)
			if index % 2 == 0 then
				UI.rectangle(rowX - 10, rowY, rowWidth + 10, 56, COLORS.row, 90)
			end
			Bank.drawBooking(shown[index], rowX, rowY, rowWidth - 10, 56)
		end)
	end,
})
