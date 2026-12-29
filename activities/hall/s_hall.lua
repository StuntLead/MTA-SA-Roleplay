--[[
	The hall: /setuphall, the people who work there, the bar, and the money for the Government.

	The file FLAG remembers where the door is. Without it nobody sees the hall.
]]

local FLAG = "hall/built.json"
local MAP = { "Strike & Cue", "editor/maps/sports_hall.json" }
local RESOURCES = { "map_manager", "map_load", "elevator-system" }
local FLUSH_INTERVAL = 10 * 60 * 1000 -- one line in the finances of the Government for everything in ten minutes
local TRANSACTION_TYPE = 6
local SIGN_REACH = 12 -- metres between the door and its sign
local SAME_PLACE = 2.5

local pending = 0 -- not yet in the bank account of the Government
local waiting = {} -- [player] = true while the player's game looks for a wall for the sign
local place -- { door = { x, y, z, rotation, interior, dimension }, sign = { x, y, z, rotation } }

local function answer(player, isDone, message)
	if isElement(player) then
		outputChatBox(message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
	end
end

local function tell(player, text, isError)
	outputChatBox(text, player, isError and 255 or 120, isError and 90 or 230, isError and 90 or 130)
end

---- Money

function Hall.earn(amount)
	pending = pending + math.floor(amount)
end

local function flush()
	local government = pending > 0 and exports.factions:getFactionFromID(Hall.GOVERNMENT)
	if government then
		exports.bank:giveBankMoney(government, pending)
		exports.bank:addBankTransactionLog(nil, -Hall.GOVERNMENT, pending, TRANSACTION_TYPE, Hall.NAME, "Income of the hall")
		pending = 0
	end
end
setTimer(flush, FLUSH_INTERVAL, 0)
addEventHandler("onResourceStop", resourceRoot, flush)

---- The people

local function createPeople()
	for _, person in pairs(Hall.PEOPLE) do
		if not isElement(person.ped) then
			person.ped = createPed(person.skin, person.x, person.y, person.z, person.rotation)
			setElementInterior(person.ped, Hall.INTERIOR)
			setElementDimension(person.ped, Hall.DIMENSION)
			setElementFrozen(person.ped, true)
			setElementData(person.ped, "name", person.name)
			setElementData(person.ped, "talk", 0)
			setElementData(person.ped, "hall:person", true)
		end
	end
end

---- The bar

addEvent("hall:order", true)
addEventHandler("hall:order", resourceRoot, function(index)
	local entry = Hall.MENU[tonumber(index)]
	local bar = Hall.PEOPLE.bar
	local x, y, z = getElementPosition(client)
	if not entry or getElementData(client, "loggedin") ~= 1 or isPedDead(client) or not Hall.isInside(client)
		or getDistanceBetweenPoints3D(x, y, z, bar.x, bar.y, bar.z) > bar.reach + 2 then
		return
	end
	if entry.isAlcohol and (tonumber(getElementData(client, "age")) or 0) < Hall.DRINKING_AGE then
		tell(client, bar.name .. " shakes their head: no alcohol under " .. Hall.DRINKING_AGE .. ".", true)
	elseif not exports.global:hasSpaceForItem(client, entry.item, 1) then
		tell(client, "You can't carry any more.", true)
	elseif not exports.global:takeMoney(client, entry.price) then
		tell(client, "You don't have $" .. entry.price .. " with you.", true)
	elseif not exports.global:giveItem(client, entry.item, 1) then
		exports.global:giveMoney(client, entry.price)
		tell(client, "You can't take that. You have your money back.", true)
	else
		Hall.earn(entry.price)
		exports.global:sendLocalMeAction(client, "buys a " .. entry.name:lower() .. " at the bar.")
	end
end)

---- /setuphall

local function show()
	setElementData(resourceRoot, "hall:place", place)
	createPeople()
end

local function load()
	local file = fileExists(FLAG) and fileOpen(FLAG, true)
	if file then
		local content = fromJSON(fileRead(file, fileGetSize(file)))
		fileClose(file)
		if type(content) == "table" and type(content.door) == "table" and type(content.sign) == "table" then
			place = content
			show()
		end
	end
end
addEventHandler("onResourceStart", resourceRoot, load)

local function save()
	if fileExists(FLAG) then
		fileDelete(FLAG)
	end
	local file = fileCreate(FLAG)
	if not file then
		return false
	end
	fileWrite(file, toJSON(place, true))
	fileClose(file)
	return true
end

-- The door is an elevator. Another door that a scripter made with /adde stays.
local function placeDoor(player)
	local connection = exports.mysql:getConn("mta")
	local door, inside = place.door, Hall.DOOR
	local function add()
		exports["elevator-system"]:importElevators({ {
			name = "The door of " .. Hall.NAME,
			from = { x = door[1], y = door[2], z = door[3], rotation = door[4], interior = door[5], dimension = door[6] },
			to = { x = inside[1], y = inside[2], z = inside[3], rotation = inside[4], interior = Hall.INTERIOR, dimension = Hall.DIMENSION },
		} }, player)
	end
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			answer(player, false, "The door couldn't be placed, because the database didn't answer.")
			return
		end
		for _, row in ipairs(rows) do
			if getDistanceBetweenPoints3D(row.tpx, row.tpy, row.tpz, inside[1], inside[2], inside[3]) <= SAME_PLACE then
				dbQuery(function(deleted) -- the old door disappears when its row is gone
					dbPoll(deleted, 0)
					exports["elevator-system"]:reloadOneElevator(tonumber(row.id))
				end, connection, "DELETE FROM elevators WHERE id = ?", row.id)
			end
		end
		setTimer(add, 1500, 1)
	end, connection, "SELECT id, tpx, tpy, tpz FROM elevators WHERE dimension = ?", Hall.DIMENSION)
end

addCommandHandler("setuphall", function(player, commandName, option)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	for _, name in ipairs(RESOURCES) do
		local resource = getResourceFromName(name)
		if not resource or getResourceState(resource) ~= "running" then
			answer(player, false, "The hall can't be built, because the resource " .. name .. " isn't running.")
			return
		end
	end
	if place and option == "furniture" then
		exports.map_manager:placeReadyMap(player, MAP[1], MAP[2])
	elseif place and option ~= "move" then
		outputChatBox(Hall.NAME .. " is there already. /" .. commandName .. " move puts its door where you stand.", player, 255, 194, 14)
		outputChatBox("/" .. commandName .. " furniture puts all furniture back. Your own changes to the map are lost then.", player, 255, 194, 14)
	elseif Hall.isInside(player) or getPedOccupiedVehicle(player) then
		answer(player, false, "Stand on foot on the street, where the door will be, and look away from the building.")
	else
		waiting[player] = true
		triggerClientEvent(player, "hall:measure", resourceRoot)
	end
end, false, false)

addEvent("hall:measured", true)
addEventHandler("hall:measured", resourceRoot, function(sign)
	if not waiting[client] or not exports.integration:isPlayerScripter(client) then
		return
	end
	waiting[client] = nil
	local x, y, z = getElementPosition(client)
	for index = 1, 4 do
		if type(sign) ~= "table" or type(sign[index]) ~= "number" then
			return
		end
	end
	if getDistanceBetweenPoints3D(x, y, z, sign[1], sign[2], sign[3]) > SIGN_REACH then
		return
	end
	local isNew = not place
	local _, _, rotation = getElementRotation(client)
	place = {
		door = { x, y, z, rotation, getElementInterior(client), getElementDimension(client) },
		sign = { sign[1], sign[2], sign[3], sign[4] },
	}
	if not save() then
		answer(client, false, "The file " .. FLAG .. " couldn't be written, so the hall is gone after a restart.")
	end
	show()
	if isNew then
		exports.map_manager:placeReadyMap(client, MAP[1], MAP[2])
	end
	placeDoor(client)
	answer(client, true, Hall.NAME .. (isNew and " is open." or " has moved.") .. " Its door is here in a few seconds.")
	exports.logs:dbLog(client, 4, client, (isNew and "Built " or "Moved the door of ") .. Hall.NAME)
end)

addEventHandler("onPlayerQuit", root, function()
	waiting[source] = nil
end)
