local pedname = "Sergeant E. Stone"
local JFOX_MDC = 532
local MAX_NOTE = 100
local MAX_CHARGES = 240

local function isOfficer(player)
	return exports.factions:isPlayerInFaction(player, 1) or exports.factions:isPlayerInFaction(player, 2) or exports.factions:isPlayerInFaction(player, 50)
end

addCommandHandler("ticket", function(thePlayer, command, vin)
	if getElementData(thePlayer, "loggedin") == 1 then
		if isOfficer(thePlayer) then
			local found = false
			if vin then
				found = exports.pool:getElement("vehicle", vin)
			end
			triggerClientEvent(thePlayer, "showTicketGUI", thePlayer, found)
		end
	end
end)

addEvent("fetchTickets", true)
addEventHandler("fetchTickets", getRootElement(), function()
	local tickets = {}
	local query = dbQuery(exports.mysql:getConn('mta'), "SELECT * FROM `mdc_crimes` WHERE `character` = ? ORDER BY `id` DESC", getElementData(source, "dbid"))
	local result = dbPoll(query, -1)
	if result then
		for rid, row in pairs (result) do
			if string.find(row['crime'], "Ticket") and string.find(row['punishment'], "(UNPAID)") then
				table.insert(tickets, {
					row['id'],
					row['crime']:gsub("Ticket: ", ""),
					row['punishment']:gsub("Fine: ", ""),
					row['timestamp']
				})
			end
		end
		if #tickets > 0 then
			local quotes = {
				"I'm not very computer savvy, please be patient.",
				"My name is Emma, how may I help you " .. (getElementData(source, "gender") == 1 and "ma'am" or "sir") .. "?",
				"You have " .. #tickets .. " unpaid ticket" .. (#tickets > 1 and "s" or "") .. ", would you like to pay " .. (#tickets == 1 and "it" or "them") .. "?"
			}
			outputChatBox(" [English] " .. pedname .. " says: " .. quotes[math.random(1, 3)], source, 255, 255, 255)
			triggerClientEvent(source, "showPayGUI", source, tickets)
		else
			outputChatBox(" [English] " .. pedname .. " says: Sorry. You have no unpaid tickets on record.", source, 255, 255, 255)
		end
	end
end)

-- Checks the form of an officer again, with the limits of the law book. Returns the offences as a text.
local function getOffences(officer, fine, numbers, note, date)
	local laws = exports["item-system"]
	local function refuse(message)
		outputChatBox(message, officer, 255, 0, 0)
	end
	if not officer or getElementData(officer, "loggedin") ~= 1 or not isOfficer(officer) then
		return
	elseif type(note) ~= "string" or #note > MAX_NOTE or type(date) ~= "string" or #date > 40 then
		return refuse("The note can have at most " .. MAX_NOTE .. " characters.")
	end
	local limits, problem = laws:getLawLimits("ticket", numbers)
	if not limits then
		return refuse(problem)
	elseif type(fine) ~= "number" or fine % 1 ~= 0 or fine < limits.fine[1] or fine > limits.fine[2] then
		return refuse("The fine doesn't fit these articles.")
	end
	local offences = laws:getCharges(numbers, note)
	if #offences > MAX_CHARGES then
		return refuse("That is too much text. Choose fewer articles or write a shorter note.")
	end
	return offences
end

local function saveTicket(officer, character, offences, fine)
	local charid = getElementData(officer, "dbid") or 0
	-- attempt to find mdc account, otherwise use John Fox
	local account = JFOX_MDC
	if ( getElementData( officer, 'mdc_account' ) or exports.mdc:login( charid, true ) ) and exports.mdc:canAccess( officer, 'canSeeWarrants' ) then
		account = charid
	end
	dbExec(exports.mysql:getConn('mta'), "INSERT INTO `mdc_crimes` ( `crime`, `punishment`, `character`, `officer`, `timestamp` ) VALUES ( ?, ?, ?, ?, ? )",
		"Ticket: " .. offences, "Fine: $" .. fine .. " (UNPAID)", character, account, getRealTime().timestamp)
end

addEvent("givePlayerTicket", true)
addEventHandler("givePlayerTicket", root, function(player, fine, numbers, note, date)
	local officer = client
	local offences = getOffences(officer, fine, numbers, note, date)
	if not offences or not isElement(player) or getElementType(player) ~= "player" or getElementData(player, "loggedin") ~= 1 then
		return
	end
	exports['item-system']:giveItem(player, 267, date)
	saveTicket(officer, getElementData(player, "dbid"), offences, fine)

	local name = getPlayerName(player):gsub("_", " ")
	triggerEvent("sendAme", officer, "rips off a ticket from their ticket book and issues it to " .. name .. ".")
	outputChatBox("You have issued a $" .. exports.global:formatMoney(fine) .. " ticket to " .. name .. ".", officer, 0, 255, 0)
	outputChatBox("You got a ticket of $" .. exports.global:formatMoney(fine) .. " for: " .. offences, player, 255, 194, 14)
end)

addEvent("giveVehicleTicket", true)
addEventHandler("giveVehicleTicket", root, function(vehicle, fine, numbers, note, date)
	local officer = client
	local offences = getOffences(officer, fine, numbers, note, date)
	if not offences or not isElement(vehicle) or getElementType(vehicle) ~= "vehicle"
		or (getElementData(vehicle, "faction") or 0) > 0 or (getElementData(vehicle, "job") or 0) > 0 then
		return
	end
	exports['item-system']:giveItem(vehicle, 267, date)
	saveTicket(officer, tonumber(getElementData(vehicle, "owner")), offences, fine)

	local name = tostring(getElementData(vehicle, "year")) .. " " .. tostring(getElementData(vehicle, "brand")) .. " " .. tostring(getElementData(vehicle, "maximemodel"))
	triggerEvent("sendAme", officer, "rips off a ticket from their ticket book and sticks it to the windshield of the " .. name .. ".")
	outputChatBox("You have issued a $" .. exports.global:formatMoney(fine) .. " ticket to the " .. name .. " with plate "
		.. tostring(getElementData(vehicle, "plate")) .. ".", officer, 0, 255, 0)
end)

addEvent("chargePlayer", true)
addEventHandler("chargePlayer", getRootElement(), function(amount, method, crime_id, date)
	dbExec(exports.mysql:getConn('mta'), "UPDATE `mdc_crimes` SET `punishment`=? WHERE `id`=?", "Fine: $" .. amount, crime_id)
	if method == 1 then
		exports.global:takeMoney(source, amount)
	else
		exports.bank:takeBankMoney(source, amount)
		outputChatBox("$" .. exports.global:formatMoney(amount) .. " has been taken from your bank account.", source, 0, 255, 0)
	end

	-- Distribute money between the PD and Government
	local tax = exports.global:getTaxAmount()
	exports.global:giveMoney(exports.factions:getFactionFromID(1), math.ceil((1-tax)*amount))
	exports.global:giveMoney(exports.factions:getFactionFromID(3), math.ceil(tax*amount))

	-- remove the matching ticket
	for i, v in ipairs(exports['item-system']:getItems(source)) do
		if v[1] == 267 and v[2] == date then
			exports['item-system']:takeItemFromSlot(source, i)
			break
		end
	end
end)

addEventHandler("onVehicleEnter", getRootElement(), function(thePlayer)
	if exports['item-system']:hasItem(source, 267) then
		outputChatBox("★ A white citation is visible on the windshield of the vehicle.", thePlayer, 255, 51, 102)
	end
end)
