--[[
	The server side of the interior library: /intlib (or /addint without details) opens the window with the photos, and
	/dupeint [property ID] makes a copy of a property after asking for its new name.
]]

local MAX_NAME_LENGTH = 60
local MAX_PRICE = 2000000000

local function query(text, ...)
	local handle = dbQuery(exports.mysql:getConn("mta"), text, ...)
	local rows = handle and dbPoll(handle, 10000)
	if handle and rows == nil then
		dbFree(handle)
	end
	return rows
end

local function getName(text)
	if type(text) ~= "string" then
		return
	end
	text = text:gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return text ~= "" and utf8.len(text) and utf8.len(text) <= MAX_NAME_LENGTH and text or nil
end

local function isWhole(value, from, to)
	return type(value) == "number" and value >= from and value <= to and value % 1 == 0
end

local function answer(player, isDone, message)
	if isElement(player) then
		triggerClientEvent(player, "interiorLibrary:answer", resourceRoot, isDone, message)
	end
end

---- The library

function openInteriorLibrary(player, interiorId)
	if not canMakeProperties(player) then
		return
	end
	local names = {} -- a list of pairs, because a table with holes changes on the way to the client
	for id, interior in pairs(exports["official-interiors"]:getInteriorsList()) do
		table.insert(names, { id, interior[6] or "" })
	end
	triggerClientEvent(player, "interiorLibrary:open", resourceRoot, names, interiorId)
end

local function openByCommand(player, _, interiorId)
	openInteriorLibrary(player, tonumber(interiorId))
end
addCommandHandler("intlib", openByCommand, false, false)
addCommandHandler("interiorlibrary", openByCommand, false, false)

addEvent("interiorLibrary:make", true)
addEventHandler("interiorLibrary:make", resourceRoot, function(interiorId, inttype, price, name)
	local player = client
	if not canMakeProperties(player) then
		return
	end
	name = getName(name)
	if not name or not isWhole(inttype, 0, REAL_ROOMS) or not isWhole(price, 0, MAX_PRICE) or inttype ~= REAL_ROOMS and not isWhole(interiorId, 1, 20000) then
		answer(player, false, "Something in the form isn't right.")
		return
	end
	local id, problem = makeProperty(player, "intlib", { interiorId = interiorId, type = inttype, cost = price, name = name })
	answer(player, id and true or false, problem)
end)

---- The copy of a property

local function getOriginal(id)
	local rows = query("SELECT `id`, `interior_id`, `name`, `type`, `cost`, `interior`, `interiorx`, `interiory`, `interiorz`, `angleexit` FROM `interiors` WHERE `id` = ? AND `deleted` = '0'", id)
	if not rows then
		return nil, "The database doesn't answer. Try it again."
	end
	return rows[1], "There is no property with the ID " .. id .. "."
end

function duplicateInterior(player, command, text)
	if not canMakeProperties(player) then
		return
	end
	local id = tonumber(text)
	if not id or id < 1 or id % 1 ~= 0 then
		outputChatBox("SYNTAX: /" .. command .. " [property ID]", player, 255, 194, 14)
		outputChatBox("Makes a copy of a property where you stand. You are asked for the new name. /nearbyints shows the IDs.", player, 255, 194, 14)
		return
	end
	local original, problem = getOriginal(id)
	if not original then
		outputChatBox(problem, player, 255, 100, 100)
		return
	end
	local counts = query("SELECT (SELECT COUNT(*) FROM `objects` WHERE `dimension` = ?) + (SELECT COUNT(*) FROM `maps_objects` o JOIN `maps` m ON m.`id` = o.`map_id` "
		.. "WHERE m.`enabled` = 1 AND m.`approved` = 1 AND o.`dimension` = ?) AS `objects`, (SELECT COUNT(*) FROM `interior_textures` WHERE `interior` = ?) AS `textures`", id, id, id)
	counts = counts and counts[1] or {}
	triggerClientEvent(player, "interiorLibrary:copy", resourceRoot, {
		id = id, name = original.name, type = tonumber(original.type), price = tonumber(original.cost), interiorId = tonumber(original.interior_id),
		objects = tonumber(counts.objects) or 0, textures = tonumber(counts.textures) or 0,
	})
end
addCommandHandler("dupeint", duplicateInterior, false, false)
addCommandHandler("dupint", duplicateInterior, false, false)

addEvent("interiorLibrary:makeCopy", true)
addEventHandler("interiorLibrary:makeCopy", resourceRoot, function(from, name)
	local player = client
	if not canMakeProperties(player) then
		return
	end
	name = getName(name)
	if not name or not isWhole(from, 1, 20000) then
		answer(player, false, "Something in the form isn't right.")
		return
	end
	local original, problem = getOriginal(from)
	if not original then
		answer(player, false, problem)
		return
	end

	local inttype = tonumber(original.type) or 0
	local id
	id, problem = makeProperty(player, "dupeint", {
		interiorId = original.interior_id, type = inttype, cost = tonumber(original.cost) or 0, name = name, original = from,
		inside = { original.interior, original.interiorx, original.interiory, original.interiorz, original.angleexit },
	})
	if id and inttype ~= REAL_ROOMS then -- the inside of real rooms isn't in a world of its own
		exports["object-system"]:copyInteriorObjects(from, id)
		exports["texture-system"]:copyInteriorTextures(from, id)
		exports.map_manager:copyInteriorMap(player, from, id, name)
	end
	answer(player, id and true or false, problem)
end)
