--[[
	Tickets, seats, the star show, the picture of the big telescope and the cafe.

	The gates open on the computer of the player who has a ticket. The server asks for the ticket again for everything that
	one can do behind them.
]]

local SEAT_REACH, DESK_REACH, CONSOLE_REACH = 3, 3.5, 3.5
local SIT = { "INT_OFFICE", "OFF_Sit_Idle_Loop" }
local MAX_DRIFT = 1.5 -- somebody has moved them, for example an admin
local CHECK_INTERVAL = 1000
local AIM_INTERVAL = 400
local BUY_INTERVAL = 700

local sitting = {} -- [player] = { seat =, x =, y =, z = } with the place where they stood before
local shows = {} -- [dimension] = when the show began
local aims = {} -- [dimension] = { player =, tick =, data = } who is at the big telescope
local lastBuy = {}

local function tell(player, text, isError)
	outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
end

local function isFree(player)
	return getElementData(player, "loggedin") == 1 and not isPedDead(player) and getElementData(player, "restrain") ~= 1 and Inside.isInside(player)
end

local function getVisitors(dimension)
	local list = {}
	for _, player in ipairs(getElementsByType("player")) do
		if getElementDimension(player) == dimension and Inside.isInside(player) then
			table.insert(list, player)
		end
	end
	return list
end

---- Tickets

function Inside.hasTicket(player)
	return (Observatory.getBook(player).ticket or 0) > getRealTime().timestamp
end

local function getTicketEnd()
	local time = getRealTime()
	local seconds = (Inside.TICKET_ENDS - time.hour) * 3600 - time.minute * 60 - time.second
	return time.timestamp + (seconds > 0 and seconds or seconds + 24 * 3600)
end

-- Tells it if there is none
function Inside.checkTicket(player)
	if Inside.hasTicket(player) then
		return true
	end
	tell(player, "You need a ticket for this. " .. Inside.SELLER.name .. " sells them at the entrance for $" .. Inside.TICKET_PRICE .. ".", true)
	triggerClientEvent(player, "observatory:ticket", resourceRoot, false)
	return false
end

addEvent("observatory:buyTicket", true)
addEventHandler("observatory:buyTicket", resourceRoot, function()
	if not isFree(client) or not Inside.isNear(client, Inside.DESK, DESK_REACH) then
		return
	elseif Inside.hasTicket(client) then
		tell(client, Inside.SELLER.name .. " says: Your ticket is still valid. Have fun!")
		triggerClientEvent(client, "observatory:ticket", resourceRoot, true)
		return
	elseif not exports.global:takeMoney(client, Inside.TICKET_PRICE) then
		tell(client, "A ticket costs $" .. Inside.TICKET_PRICE .. " in cash.", true)
		return
	end
	Observatory.addIncome(Inside.TICKET_PRICE)
	Observatory.getBook(client).ticket = getTicketEnd()
	Observatory.save()
	exports.global:sendLocalMeAction(client, "buys a ticket for the observatory.")
	tell(client, Inside.SELLER.name .. " says: Here is your ticket. It's for everything inside, until " .. Inside.TICKET_ENDS .. ":00 in the morning.")
	triggerClientEvent(client, "observatory:ticket", resourceRoot, true)
end)

-- Somebody comes in: their ticket, and what goes on at the moment
addEvent("observatory:enter", true)
addEventHandler("observatory:enter", resourceRoot, function()
	if getElementData(client, "loggedin") ~= 1 or not Inside.isInside(client) then
		return
	end
	local dimension = getElementDimension(client)
	local start, aim = shows[dimension], aims[dimension]
	triggerClientEvent(client, "observatory:ticket", resourceRoot, Inside.hasTicket(client))
	triggerClientEvent(client, "observatory:show", resourceRoot, start and (getTickCount() - start) / 1000 or false)
	triggerClientEvent(client, "observatory:aim", resourceRoot, aim and aim.data or false)
end)

---- The star show

local function endShow(dimension)
	shows[dimension] = nil
	triggerClientEvent(getVisitors(dimension), "observatory:show", resourceRoot, false)
end

addEvent("observatory:startShow", true)
addEventHandler("observatory:startShow", resourceRoot, function()
	if not isFree(client) or not (sitting[client] or Inside.isNear(client, Inside.CONSOLE, CONSOLE_REACH)) or not Inside.checkTicket(client) then
		return
	end
	local dimension = getElementDimension(client)
	if shows[dimension] then
		tell(client, "The show is on already. Take a seat!", true)
		return
	end
	shows[dimension] = getTickCount()
	setTimer(endShow, (Inside.SHOW_TIME + Inside.SHOW_PAUSE) * 1000, 1, dimension)
	exports.global:sendLocalMeAction(client, "starts the star show.")
	triggerClientEvent(getVisitors(dimension), "observatory:show", resourceRoot, 0)
end)

---- Seats. Element data "observatory:seat" is the number in Inside.SEATS

local function standUp(player, isMoved)
	local place = sitting[player]
	if not place then
		return
	end
	sitting[player] = nil
	if not isElement(player) then
		return
	end
	removeElementData(player, "observatory:seat")
	setElementFrozen(player, false)
	if not isPedDead(player) then
		setPedAnimation(player)
		if not isMoved then
			setElementPosition(player, place.x, place.y, place.z)
		end
	end
end

local function isTaken(seat, dimension)
	for player, place in pairs(sitting) do
		if place.seat == seat and isElement(player) and getElementDimension(player) == dimension then
			return true
		end
	end
	return false
end

addEvent("observatory:sit", true)
addEventHandler("observatory:sit", resourceRoot, function(number)
	if sitting[client] then
		standUp(client)
		return
	end
	local seat = type(number) == "number" and Inside.SEATS[number]
	if not seat or not isFree(client) or isElementFrozen(client) or not Inside.isNear(client, { seat[1], seat[2], 1 }, SEAT_REACH)
		or isTaken(number, getElementDimension(client)) or not Inside.checkTicket(client) then
		return
	end
	local x, y, z = getElementPosition(client)
	sitting[client] = { seat = number, x = x, y = y, z = z }
	setElementData(client, "observatory:seat", number)
	setElementFrozen(client, true)
	local seatX, seatY, seatZ = Inside.toWorld(seat[1], seat[2], Inside.SEAT_HEIGHT)
	setElementPosition(client, seatX, seatY, seatZ, false)
	setElementRotation(client, 0, 0, Inside.SEAT_ROTATION, "default", true)
	setPedAnimation(client, SIT[1], SIT[2], -1, true, false, false, true)
end)

setTimer(function()
	for player, place in pairs(sitting) do
		local seat = Inside.SEATS[place.seat]
		if not isElement(player) then
			sitting[player] = nil
		elseif getElementData(player, "loggedin") ~= 1 or isPedDead(player) or not Inside.isNear(player, { seat[1], seat[2], Inside.SEAT_HEIGHT }, MAX_DRIFT) then
			standUp(player, true)
		end
	end
end, CHECK_INTERVAL, 0)

---- The big telescope: the screen in the dome shows everybody what one player sees

function Inside.stopAim(player)
	for dimension, aim in pairs(aims) do
		if aim.player == player then
			aims[dimension] = nil
			triggerClientEvent(getVisitors(dimension), "observatory:aim", resourceRoot, false)
		end
	end
end

addEvent("observatory:aim", true)
addEventHandler("observatory:aim", resourceRoot, function(x, y, z, fov)
	local dimension = getElementDimension(client)
	local aim = aims[dimension]
	if not Observatory.isAtBigTelescope(client) or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" or type(fov) ~= "number"
		or not (math.abs(x * x + y * y + z * z - 1) < 0.01) or not (fov > 0.1 and fov < 100) or aim and getTickCount() - aim.tick < AIM_INTERVAL then
		return
	end
	aims[dimension] = { player = client, tick = getTickCount(), data = { x = x, y = y, z = z, fov = fov, name = (getPlayerName(client):gsub("_", " ")) } }
	triggerClientEvent(getVisitors(dimension), "observatory:aim", resourceRoot, aims[dimension].data)
end)

---- The cafe. There is nobody at the counter, a machine takes the money

addEvent("observatory:buy", true)
addEventHandler("observatory:buy", resourceRoot, function(number)
	local offer = type(number) == "number" and Inside.MENU[number]
	local now = getTickCount()
	if not offer or not isFree(client) or not Inside.isNear(client, Inside.COUNTER, Inside.COUNTER_REACH) or lastBuy[client] and now - lastBuy[client] < BUY_INTERVAL
		or not Inside.checkTicket(client) then
		return
	end
	lastBuy[client] = now
	if not exports.global:hasSpaceForItem(client, offer.item, 1) then
		tell(client, "You can't carry any more.", true)
	elseif not exports.global:takeMoney(client, offer.price) then
		tell(client, "You need $" .. offer.price .. " in cash.", true)
	elseif not exports.global:giveItem(client, offer.item, 1) then
		exports.global:giveMoney(client, offer.price)
		tell(client, "The machine is stuck. You have your money back.", true)
	else
		Observatory.addIncome(offer.price)
		exports.global:sendLocalMeAction(client, "puts some coins into the machine and takes a " .. offer.name:lower() .. ".")
	end
end)

---- Who fell through the floor

addEvent("observatory:fell", true)
addEventHandler("observatory:fell", resourceRoot, function()
	if not Inside.isInside(client) then
		return
	end
	local _, _, z = Inside.toLocal(getElementPosition(client))
	if z < -3 then
		setElementVelocity(client, 0, 0, 0)
		setElementPosition(client, Inside.toWorld(unpack(Inside.ENTRY, 1, 3)))
	end
end)

---- Who leaves

addEventHandler("onPlayerQuit", root, function()
	Inside.stopAim(source)
	sitting[source], lastBuy[source] = nil, nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(sitting) do
		standUp(player)
	end
end)

---- The property with the inside is known (s_setup.lua)

local seller

function Inside.open(id)
	setElementData(resourceRoot, "observatory:property", id)
	if not isElement(seller) then
		local person = Inside.SELLER
		local x, y, z = Inside.toWorld(person.x, person.y, 1)
		seller = createPed(person.skin, x, y, z, person.rotation)
		setElementFrozen(seller, true)
		setElementInterior(seller, Inside.INTERIOR)
		setElementData(seller, "talk", 0)
		setElementData(seller, "nametag", true)
		setElementData(seller, "name", person.name)
	end
	setElementDimension(seller, id)
end
