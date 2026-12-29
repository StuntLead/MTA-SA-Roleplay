local pedname = "Sergeant E. Stone"

local GUIEditor = {
    label = {},
    edit = {},
    button = {},
    window = {},
    radiobutton = {},
    memo = {},
	gridlist = {}
}

function getShortTime(timestamp)
	local months = { "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC" }
	local time = getRealTime(timestamp)
	local ts = nil
	ts = time.hour .. ":"..("%02d"):format(time.minute)
	ts =  months[time.month + 1] .. " ".. time.monthday .. ", " .. tostring(tonumber(time.year) + 1900) .. " " .. ts
	return ts
end

addEvent("showPayGUI", true)
addEventHandler("showPayGUI", getRootElement(), function(tickets)
	if GUIEditor.window[2] and isElement(GUIEditor.window[2]) then
		destroyElement(GUIEditor.window[2])
	else
        GUIEditor.window[2] = guiCreateWindow(501, 210, 637, 342, "Unpaid Tickets", false)
		exports.global:centerWindow( GUIEditor.window[2] )
		guiWindowSetSizable(GUIEditor.window[2], false)

        GUIEditor.gridlist[1] = guiCreateGridList(10, 28, 617, 263, false, GUIEditor.window[2])
		guiGridListSetSortingEnabled(GUIEditor.gridlist[1], false)
        guiGridListAddColumn(GUIEditor.gridlist[1], "Date Issued", 0.25)
        guiGridListAddColumn(GUIEditor.gridlist[1], "Offences", 0.5)
        guiGridListAddColumn(GUIEditor.gridlist[1], "Fine", 0.22)
        GUIEditor.button[3] = guiCreateButton(10, 301, 111, 29, "Close", false, GUIEditor.window[2])
        GUIEditor.button[4] = guiCreateButton(518, 301, 109, 29, "Pay via Cash", false, GUIEditor.window[2])
        GUIEditor.button[5] = guiCreateButton(399, 301, 109, 29, "Pay via Bank", false, GUIEditor.window[2])

		guiSetProperty(GUIEditor.button[4], "Disabled", "True")
		guiSetProperty(GUIEditor.button[5], "Disabled", "True")

		for i, v in ipairs(tickets) do
			guiGridListAddRow(GUIEditor.gridlist[1], getShortTime(tickets[i][4]), tickets[i][2], tickets[i][3]:sub(1, string.find(tickets[i][3], " ")))
		end

		addEventHandler("onClientGUIClick", GUIEditor.window[2], function()
			if source == GUIEditor.gridlist[1] then
				local row = guiGridListGetSelectedItem(GUIEditor.gridlist[1])+1
				if row > 0 then
					if getElementData(localPlayer, "money") >= tonumber(tickets[row][3]:sub(2, string.find(tickets[row][3], " "))) then
						guiSetProperty(GUIEditor.button[4], "Disabled", "False")
					else
						guiSetProperty(GUIEditor.button[4], "Disabled", "True")
					end
					if getElementData(localPlayer, "bankmoney") >= tonumber(tickets[row][3]:sub(2, string.find(tickets[row][3], " "))) then
						guiSetProperty(GUIEditor.button[5], "Disabled", "False")
					else
						guiSetProperty(GUIEditor.button[5], "Disabled", "True")
					end
				else
					guiSetProperty(GUIEditor.button[4], "Disabled", "True")
					guiSetProperty(GUIEditor.button[5], "Disabled", "True")
				end
			elseif source == GUIEditor.button[3] then
				destroyElement(GUIEditor.window[2])
			elseif source == GUIEditor.button[4] or source == GUIEditor.button[5] then
				local row = guiGridListGetSelectedItem(GUIEditor.gridlist[1])+1
				if row > 0 then
					local toPay = tonumber(tickets[row][3]:sub(2, string.find(tickets[row][3], " ")))
					if source == GUIEditor.button[4] then -- cash
						if toPay > getElementData(localPlayer, "money") then
							outputChatBox("You do not have enough money to pay by cash.", 255, 0, 0)
							return false
						end
						triggerServerEvent("chargePlayer", localPlayer, toPay, 1, tickets[row][1], getShortTime(tickets[row][4]))
						triggerServerEvent("sendAmeClient", localPlayer, "takes out $" .. exports.global:formatMoney(toPay) .. " from their pocket and hands it to " .. name .. ".")
					else
						if toPay > getElementData(localPlayer, "bankmoney") then
							outputChatBox("You do not have enough money to pay by bank.", 255, 0, 0)
							return false
						end
						triggerServerEvent("chargePlayer", localPlayer, toPay, 2, tickets[row][1], getShortTime(tickets[row][4]))
						triggerServerEvent("sendAmeClient", localPlayer, "takes their ATM card from their pocket and slips it into the machine.")
					end
					guiGridListRemoveRow(GUIEditor.gridlist[1], row-1)
					destroyElement(GUIEditor.window[2])
				end
			end
		end)
	end
end)

-- WRITING A TICKET

local MAX_NOTE = 100 -- the same as on the server
local form -- { window, vehicle and person (the radio buttons), nameLabel, name, articles, limitsText, fine, note, numbers, limits }

local function closeTicket()
	if form then
		exports["item-system"]:closeLawPicker()
		destroyElement(form.window)
		form = nil
		showCursor(false)
		guiSetInputEnabled(false)
	end
end

local function showArticles(numbers)
	local laws = exports["item-system"]
	local limits, problem = laws:getLawLimits("ticket", numbers)
	form.numbers, form.limits = numbers, limits
	guiSetText(form.articles, #numbers > 0 and (laws:getCharges(numbers, ""):gsub(", ", "\n")) or "")
	guiSetText(form.limitsText, limits and laws:getLawLimitsText(limits) or problem)
	local fine = tonumber(guiGetText(form.fine))
	if limits and not (fine and fine >= limits.fine[1] and fine <= limits.fine[2]) then
		guiSetText(form.fine, tostring(limits.fine[1]))
	end
end

addEvent("ticket:articles", false)
addEventHandler("ticket:articles", resourceRoot, function(numbers)
	if form then
		showArticles(numbers)
	end
end)

local function findPlayer(name)
	for _, player in ipairs(getElementsByType("player")) do
		if getPlayerName(player):gsub("_", " ") == name:gsub("_", " ") then
			return player
		end
	end
end

local function findVehicle(plate)
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		local other = getElementData(vehicle, "plate")
		if other and tostring(other):upper() == plate:upper() then
			return vehicle
		end
	end
end

local function sendTicket()
	local function refuse(message)
		outputChatBox(message, 255, 0, 0)
	end
	local name, note = guiGetText(form.name), guiGetText(form.note):gsub("^%s+", ""):gsub("%s+$", "")
	local fine = tonumber(guiGetText(form.fine))
	if not form.limits then
		return refuse("Choose the articles of the law book first.")
	elseif not fine or fine % 1 ~= 0 or fine < form.limits.fine[1] or fine > form.limits.fine[2] then
		return refuse(("The fine has to be from $%s to $%s for these articles."):format(
			exports.global:formatMoney(form.limits.fine[1]), exports.global:formatMoney(form.limits.fine[2])))
	end

	local isPerson = guiRadioButtonGetSelected(form.person)
	local target
	if isPerson then
		target = findPlayer(name)
		if not target then
			return refuse("Could not find player with name " .. name .. ".")
		end
	else
		target = findVehicle(name)
		if not target then
			return refuse("Could not find vehicle with plate " .. name .. ".")
		elseif (getElementData(target, "faction") or 0) > 0 or (getElementData(target, "job") or 0) > 0 then
			return refuse("You cannot ticket a faction or civilian job vehicle.")
		end
	end
	triggerServerEvent(isPerson and "givePlayerTicket" or "giveVehicleTicket", localPlayer, target, fine, form.numbers, note,
		getShortTime(getRealTime().timestamp))
	closeTicket()
end

local function openTicket(vehicle)
	showCursor(true)
	guiSetInputEnabled(true)
	local window = guiCreateWindow(0, 0, 400, 408, "Ticket Book", false)
	exports.global:centerWindow(window)
	guiWindowSetSizable(window, false)
	form = { window = window, numbers = {} }

	guiCreateLabel(14, 30, 104, 16, "Ticket issued to:", false, window)
	form.vehicle = guiCreateRadioButton(130, 30, 80, 16, "Vehicle", false, window)
	form.person = guiCreateRadioButton(220, 30, 80, 16, "Person", false, window)
	guiRadioButtonSetSelected(form.vehicle, true)
	form.nameLabel = guiCreateLabel(14, 58, 180, 16, "Plate:", false, window)
	form.name = guiCreateEdit(14, 76, 180, 24, vehicle and tostring(getElementData(vehicle, "plate") or "") or "", false, window)
	guiCreateLabel(206, 58, 180, 16, "Date & Time:", false, window)
	guiSetEnabled(guiCreateEdit(206, 76, 180, 24, getShortTime(getRealTime().timestamp), false, window), false)

	guiCreateLabel(14, 116, 180, 16, "Offences:", false, window)
	local choose = guiCreateButton(246, 110, 140, 26, "Choose articles", false, window)
	form.articles = guiCreateMemo(14, 142, 372, 84, "", false, window)
	guiMemoSetReadOnly(form.articles, true)
	form.limitsText = guiCreateLabel(14, 232, 372, 34, "", false, window)
	guiLabelSetColor(form.limitsText, 255, 194, 14)

	guiCreateLabel(14, 272, 100, 16, "Fine:", false, window)
	form.fine = guiCreateEdit(14, 290, 100, 24, "", false, window)
	guiEditSetMaxLength(form.fine, 7)
	guiCreateLabel(126, 272, 260, 16, "Note (not needed):", false, window)
	form.note = guiCreateEdit(126, 290, 260, 24, "", false, window)
	guiEditSetMaxLength(form.note, MAX_NOTE)

	local cancel = guiCreateButton(14, 360, 180, 32, "Cancel", false, window)
	local issue = guiCreateButton(206, 360, 180, 32, "Issue", false, window)
	guiCreateLabel(14, 328, 372, 16, "This ticket goes into the police computer.", false, window)

	addEventHandler("onClientGUIClick", form.vehicle, function() guiSetText(form.nameLabel, "Plate:") end, false)
	addEventHandler("onClientGUIClick", form.person, function() guiSetText(form.nameLabel, "Name:") end, false)
	addEventHandler("onClientGUIClick", choose, function()
		exports["item-system"]:openLawPicker("ticket", form.numbers, "ticket:articles")
	end, false)
	addEventHandler("onClientGUIClick", cancel, closeTicket, false)
	addEventHandler("onClientGUIClick", issue, sendTicket, false)
	showArticles({})
end

addEvent("showTicketGUI", true)
addEventHandler("showTicketGUI", root, function(vehicle)
	if form then
		closeTicket()
	else
		openTicket(vehicle)
	end
end)
