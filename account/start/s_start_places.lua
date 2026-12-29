--[[
	Where a character starts: at the last location, at one of the default places or in an own house.

	The last location is only there for LAST_PLACE_MINUTES after leaving the game. c_start_places.lua shows the window,
	spawnCharacter in s_characters.lua uses the choice.
]]

StartPlaces = {}

local LAST_PLACE_MINUTES = 30
local LATE_SECONDS = 60 -- for a click in the last moment
local FULL_HEALTH = 100
local HOUSES = { [0] = "House", [3] = "Apartment", [4] = "House" } -- by the type of the property
local REAL_ROOMS = 4 -- everybody with a key can start there too
local HOUSE_KEY = 4
local MAX_PARENTS = 5 -- an apartment in a house in a house

-- Several players can start next to each other: "spots" places, 2 meters apart.
local DEFAULT_PLACES = {
	{ key = "unity", name = "Unity Station", detail = "Arrive by train", x = 1745.5, y = -1861, z = 13.58, rot = 0, spots = 5,
		view = { x = 1749.5, y = -1861, z = 13.6 } },
	{ key = "airport", name = "Los Santos Airport", detail = "Arrive by plane", x = 1683.6, y = -2333, z = 13.55, rot = 0, spots = 6,
		view = { x = 1690, y = -2328, z = 13.6 } },
}

-- What a query on `characters` has to select for this file, next to the columns of the table
StartPlaces.COLUMNS = "TIMESTAMPDIFF(SECOND, `characters`.`lastlogin`, NOW()) AS `away_seconds`, "
	.. "(SELECT GROUP_CONCAT(`items`.`itemValue`) FROM `items` WHERE `items`.`type` = 1 AND `items`.`owner` = `characters`.`id` "
	.. "AND `items`.`itemID` = " .. HOUSE_KEY .. ") AS `house_keys`"

local function getProperty(id)
	return exports.pool:getElement("interior", tonumber(id) or 0) or nil
end

-- The point in the city where somebody comes out of a property. Nothing for places like the back of a truck.
local function getStreetPoint(entrance)
	for _ = 1, MAX_PARENTS do
		if not entrance then
			return nil
		elseif entrance.dim == 0 then
			return entrance.int == 0 and { x = entrance.x, y = entrance.y, z = entrance.z } or nil
		end
		local parent = getProperty(entrance.dim)
		entrance = parent and getElementData(parent, "entrance")
	end
end

-- In jail, in handcuffs, dead or in treatment: these characters stay where they are.
local function hasToStay(player, character)
	local health = tonumber(character.health) or FULL_HEALTH
	return getElementData(player, "adminjailed") or tonumber(character.pdjail) == 1 or tonumber(character.cuffed) == 1
		or tonumber(character.blindfold) == 1 or tonumber(character.recovery) == 1 or health <= 0
		or health < FULL_HEALTH and exports["es-system"]:isPatientPlace(tonumber(character.x), tonumber(character.y), tonumber(character.z),
			tonumber(character.interior_id), tonumber(character.dimension_id))
end

local function getLastPlace(character, secondsLeft)
	local interior, dimension = tonumber(character.interior_id), tonumber(character.dimension_id)
	local place = { key = "last", kind = "last", name = "Last location", secondsLeft = secondsLeft }
	if dimension == 0 then
		place.view = getStreetPoint({ x = tonumber(character.x), y = tonumber(character.y), z = tonumber(character.z), int = interior, dim = 0 })
	else
		local property = getProperty(dimension)
		place.detail = property and "Inside " .. tostring(getElementData(property, "name")) or "Inside"
		place.view = property and getStreetPoint(getElementData(property, "entrance"))
	end
	return place
end

local function getHouses(character)
	local list, keys = {}, {}
	if type(character.house_keys) == "string" then
		for id in character.house_keys:gmatch("%d+") do
			keys[tonumber(id)] = true
		end
	end
	for _, property in ipairs(exports.pool:getPoolElementsByType("interior") or {}) do
		local status, id = getElementData(property, "status"), getElementData(property, "dbid")
		if status and HOUSES[status.type] and not status.disabled
			and (status.owner == tonumber(character.id) or status.type == REAL_ROOMS and keys[id]) then
			local exit = getElementData(property, "exit")
			table.insert(list, {
				key = "house:" .. id, kind = "house", name = tostring(getElementData(property, "name")), detail = HOUSES[status.type],
				view = getStreetPoint(getElementData(property, "entrance")), house = id,
				start = { x = exit.x, y = exit.y, z = exit.z, rot = tonumber(exit.rot) or 0, int = exit.int, dim = exit.dim }
			})
		end
	end
	table.sort(list, function(a, b)
		return a.name:lower() < b.name:lower()
	end)
	return list
end

-- All places that a character can choose. Nothing if there is no choice, then the character starts where it was saved.
local function getPlaces(player, character, lateSeconds)
	local away = tonumber(character.away_seconds)
	if not away or hasToStay(player, character) then -- a new character was never away
		return nil
	end
	local places = {}
	local secondsLeft = LAST_PLACE_MINUTES * 60 - math.max(0, away)
	if secondsLeft + lateSeconds > 0 then
		table.insert(places, getLastPlace(character, secondsLeft))
	end
	for _, place in ipairs(DEFAULT_PLACES) do
		table.insert(places, { key = place.key, kind = place.key, name = place.name, detail = place.detail, view = place.view,
			start = { x = place.x + 2 * math.random(0, place.spots - 1), y = place.y, z = place.z, rot = place.rot, int = 0, dim = 0 } })
	end
	for _, place in ipairs(getHouses(character)) do
		table.insert(places, place)
	end
	return places
end

-- The place for a choice of the window. The first one if the choice isn't allowed. "start" is missing if the saved position counts.
function StartPlaces.find(player, character, key)
	local places = getPlaces(player, character, LATE_SECONDS)
	if not places then
		return {}
	end
	for _, place in ipairs(places) do
		if place.key == key then
			return place
		end
	end
	return places[1]
end

addEvent("account:start:ask", true)
addEventHandler("account:start:ask", resourceRoot, function(characterID)
	characterID = tonumber(characterID)
	local account = tonumber(getElementData(client, "account:id"))
	if not characterID or not account or getElementData(client, "loggedin") == 1 then
		return
	end
	dbQuery(function(query, player)
		local rows = dbPoll(query, 0)
		if not isElement(player) then
			return
		end
		local character = rows and rows[1]
		local places = character and getPlaces(player, character, 0)
		for _, place in ipairs(places or {}) do
			place.start = nil -- only the server needs it
		end
		triggerClientEvent(player, "account:start:places", resourceRoot, characterID, places or nil,
			character and tostring(character.charactername):gsub("_", " ") or nil, character and tonumber(character.away_seconds), LAST_PLACE_MINUTES)
	end, { client }, exports.mysql:getConn("mta"), "SELECT `id`, `charactername`, `x`, `y`, `z`, `interior_id`, `dimension_id`, `health`, `pdjail`, `cuffed`, "
		.. "`blindfold`, `recovery`, " .. StartPlaces.COLUMNS .. " FROM `characters` WHERE `id` = ? AND `account` = ? AND `cked` = 0", characterID, account)
end)
