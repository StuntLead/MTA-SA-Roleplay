--[[
	The telescopes, the star books and the money of the observatory.

	What somebody sees is drawn on their own computer. The server only believes a discovery if they sit at a telescope at
	night, and not faster than somebody can turn it.

	books[character] = { found = { [object] = timestamp }, isRewarded =, star = { name =, ra =, dec = } }
]]

local FILE = "observatory/books.json"
local FLUSH_INTERVAL = 10 * 60 * 1000 -- one line in the finances of the Government for everything in ten minutes
local TRANSACTION_TYPE = 6
local CHECK_INTERVAL = 2000
local FIND_INTERVAL = 2500 -- milliseconds between two discoveries

local books = {}
local seats = {} -- [player] = { number = of the telescope, tick = of the last discovery }
local pending = 0 -- money that is not yet in the bank account of the Government

local function tell(player, text, isError)
	outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
end

---- The file

local function load()
	local file = fileExists(FILE) and fileOpen(FILE, true)
	if not file then
		return
	end
	local content = fromJSON(fileRead(file, math.max(1, fileGetSize(file))))
	fileClose(file)
	if type(content) == "table" then
		books = content
	end
end

local function save()
	local text = toJSON(books, true)
	if fileExists(FILE) then
		fileDelete(FILE)
	end
	local file = fileCreate(FILE)
	if file then
		fileWrite(file, text)
		fileClose(file)
	else
		outputDebugString("[Observatory] The star books can't be saved.", 1)
	end
end

-- The stars with a name are for everybody
local function showStars()
	local stars = {}
	for _, book in pairs(books) do
		if book.star then
			table.insert(stars, { name = book.star.name, ra = book.star.ra, dec = book.star.dec, by = book.star.by })
		end
	end
	setElementData(resourceRoot, "observatory:stars", stars)
end

local function getBook(player)
	local character = tostring(getElementData(player, "dbid"))
	books[character] = books[character] or { found = {} }
	return books[character]
end

local function countFound(book)
	local count = 0
	for id in pairs(book.found) do
		local object = Sky.byID[id]
		if object and not object.isSecret then
			count = count + 1
		end
	end
	return count
end

Observatory.getBook, Observatory.save = getBook, save

local function sendBook(player, found)
	local character = tostring(getElementData(player, "dbid"))
	local book = books[character] or { found = {} }
	triggerClientEvent(player, "observatory:book", resourceRoot, book.found, book.star or false, found or false)
end

---- Money

local function flush()
	local government = pending > 0 and exports.factions:getFactionFromID(Observatory.GOVERNMENT)
	if government then
		exports.bank:giveBankMoney(government, pending)
		exports.bank:addBankTransactionLog(nil, -Observatory.GOVERNMENT, pending, TRANSACTION_TYPE, Observatory.NAME, "Income of the observatory")
		pending = 0
	end
end
setTimer(flush, FLUSH_INTERVAL, 0)

addEventHandler("onResourceStart", resourceRoot, function()
	load()
	showStars()
end)

addEventHandler("onResourceStop", resourceRoot, flush)

function Observatory.addIncome(amount)
	pending = pending + amount
end

---- At a telescope

local function canUse(player)
	return getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player) and getElementData(player, "restrain") ~= 1
end

local function isAt(player, telescope, reach)
	local x, y, z = getElementPosition(player)
	if telescope.isBig then
		return Inside.isInside(player) and getDistanceBetweenPoints3D(x, y, z, telescope[1], telescope[2], telescope[3]) <= reach
	end
	return getElementInterior(player) == 0 and getElementDimension(player) == 0
		and getDistanceBetweenPoints3D(x, y, z, telescope[1], telescope[2], telescope[3]) <= reach
end

local function leave(player)
	if seats[player] then
		seats[player] = nil
		Inside.stopAim(player)
		if isElement(player) then
			triggerClientEvent(player, "observatory:stop", resourceRoot)
		end
	end
end

addEvent("observatory:use", true)
addEventHandler("observatory:use", resourceRoot, function(number)
	number = tonumber(number)
	local telescope = number and Observatory.TELESCOPES[number]
	if not telescope or seats[client] or not canUse(client) or not isAt(client, telescope, Observatory.REACH + 1) then
		return
	end
	for player, seat in pairs(seats) do
		if seat.number == number and isElement(player) then
			tell(client, "Somebody else looks through this telescope.", true)
			return
		end
	end
	if telescope.isBig then -- it's part of the ticket
		if not Inside.checkTicket(client) then
			return
		end
		exports.global:sendLocalMeAction(client, "sits down at the controls of the big telescope.")
	elseif exports.global:takeMoney(client, Observatory.TELESCOPE_PRICE) then
		Observatory.addIncome(Observatory.TELESCOPE_PRICE)
		exports.global:sendLocalMeAction(client, "drops a coin into the telescope and looks through it.")
	else
		tell(client, "You need $" .. Observatory.TELESCOPE_PRICE .. " in cash.", true)
		return
	end
	seats[client] = { number = number, tick = getTickCount() }
	triggerClientEvent(client, "observatory:start", resourceRoot, number)
	sendBook(client)
end)

addEvent("observatory:leave", true)
addEventHandler("observatory:leave", resourceRoot, function()
	seats[client] = nil
	Inside.stopAim(client)
end)

function Observatory.isAtBigTelescope(player)
	return seats[player] ~= nil and seats[player].number == Observatory.BIG_TELESCOPE
end

setTimer(function()
	for player, seat in pairs(seats) do
		if not isElement(player) then
			seats[player] = nil
		elseif not canUse(player) or not isAt(player, Observatory.TELESCOPES[seat.number], Observatory.REACH + 2) then
			leave(player)
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerQuit", root, function()
	seats[source] = nil
end)

---- The star book

addEvent("observatory:found", true)
addEventHandler("observatory:found", resourceRoot, function(id)
	local seat = seats[client]
	local object = type(id) == "string" and Sky.byID[id]
	if not seat or not object or getTickCount() - seat.tick < FIND_INTERVAL or not Observatory.isDark((getTime()))
		or object.isFaint and Observatory.hasDome() and not Observatory.TELESCOPES[seat.number].isBig then
		return
	end
	local book = getBook(client)
	if book.found[id] then
		return
	end
	seat.tick = getTickCount()
	book.found[id] = getRealTime().timestamp
	local isFull = countFound(book) >= Sky.COUNT and not book.isRewarded
	if isFull then
		book.isRewarded = true
	end
	save()
	sendBook(client, id)
	if isFull then
		exports.global:giveMoney(client, Observatory.REWARD)
		tell(client, "Your star book is full! You get $" .. exports.global:formatMoney(Observatory.REWARD) .. ", and you may give a star your own name.")
		tell(client, "Point the telescope at a free place in the sky and press N.")
	end
end)

addEvent("observatory:name", true)
addEventHandler("observatory:name", resourceRoot, function(name, ra, dec)
	local seat = seats[client]
	ra, dec = tonumber(ra), tonumber(dec)
	if not seat or not ra or not dec or not (ra >= 0 and ra <= 24) or not (dec >= -60 and dec <= 90) then
		return
	end
	local book = getBook(client)
	name = Observatory.checkStarName(name)
	if not book.isRewarded then
		tell(client, "You can name a star when your star book is full.", true)
	elseif book.star then
		tell(client, "You have named a star already: " .. book.star.name .. ".", true)
	elseif not name then
		tell(client, "The name needs " .. Observatory.NAME_MIN .. " to " .. Observatory.NAME_MAX .. " letters or numbers.", true)
	else
		for _, other in pairs(books) do
			if other.star and other.star.name:lower() == name:lower() then
				tell(client, "There is already a star with this name.", true)
				return
			end
		end
		book.star = { name = name, ra = ra, dec = dec, by = (getPlayerName(client):gsub("_", " ")) }
		save()
		showStars()
		sendBook(client)
		tell(client, "The star is now called " .. name .. ". Everybody can see it in the telescopes.")
	end
end)

addEvent("observatory:askBook", true)
addEventHandler("observatory:askBook", resourceRoot, function()
	if getElementData(client, "loggedin") == 1 then
		sendBook(client)
	end
end)

-- For names that nobody should read. The player may choose a new one
addCommandHandler("delstar", function(player, command, ...)
	if not exports.integration:isPlayerTrialAdmin(player) and not exports.integration:isPlayerScripter(player) then
		return
	end
	local name = table.concat({ ... }, " ")
	if name == "" then
		outputChatBox("SYNTAX: /" .. command .. " [name of the star]", player, 255, 194, 14)
		return
	end
	for _, book in pairs(books) do
		if book.star and book.star.name:lower() == name:lower() then
			tell(player, "The star " .. book.star.name .. " of " .. tostring(book.star.by) .. " has no name any more.")
			book.star = nil
			save()
			showStars()
			return
		end
	end
	tell(player, "There is no star with this name.", true)
end)
