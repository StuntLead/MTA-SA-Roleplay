--[[
	/setupobservatory [property ID]: opens the door of the observatory.

	Without an ID it makes a government property at the door. If there is one already, it tells its ID, so that nothing is
	changed by accident.
]]

local GOVERNMENT_TYPE = 2
local NEAR = 8 -- metres from the door
local RETRY = 3000
local RESOURCES = { "interior_system", "interior_load", "interior-manager", "official-interiors" }
local FIELDS = "SELECT id, name, type, interior_id FROM interiors WHERE deleted = '0' AND "

local function isRunning(name)
	local resource = getResourceFromName(name)
	return resource and getResourceState(resource) == "running"
end

local function select(callback, condition, ...)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		callback(rows and rows[1], type(rows) == "table")
	end, exports.mysql:getConn("mta"), FIELDS .. condition .. " LIMIT 1", ...)
end

-- The property is remembered in the database only: it's the one with this interior
local function findProperty()
	if not isRunning("mysql") then
		setTimer(findProperty, RETRY, 1)
		return
	end
	local street = Inside.STREET
	select(function(property, hasAnswer)
		if hasAnswer and property then
			Inside.open(tonumber(property.id))
		end
	end, "interior_id = ? ORDER BY POW(x - ?, 2) + POW(y - ?, 2), id", Inside.INTERIOR_ID, street[1], street[2])
end
addEventHandler("onResourceStart", resourceRoot, findProperty)

local function finish(player, id)
	Inside.open(id)
	outputChatBox("The observatory is open: property #" .. id .. ". Go in through its front door.", player, 0, 255, 0)
	exports.logs:dbLog(player, 4, player, "Set up the observatory in property #" .. id)
end

local function make(player, commandName)
	local street = Inside.STREET
	local id, problem = exports.interior_system:makeProperty(player, commandName, {
		name = Observatory.NAME, type = GOVERNMENT_TYPE, cost = 0, interiorId = Inside.INTERIOR_ID,
		place = { x = street[1], y = street[2], z = street[3], rotation = street[4], interior = 0, dimension = 0 },
	})
	if id then
		finish(player, id)
	else
		outputChatBox(problem or "The property couldn't be made.", player, 255, 0, 0)
	end
end

local function change(player, commandName, property)
	local id = tonumber(property.id)
	if tonumber(property.type) ~= GOVERNMENT_TYPE then
		outputChatBox("Property #" .. id .. " (" .. property.name .. ") isn't a government property. If it's the right one, go inside, type /setinttype 2 and try it again.", player, 255, 0, 0)
		return
	end
	local x, y, z = Inside.toWorld(unpack(Inside.ENTRY, 1, 3))
	dbExec(exports.mysql:getConn("mta"), "UPDATE interiors SET interior_id = ?, interior = ?, interiorx = ?, interiory = ?, interiorz = ?, angleexit = ? WHERE id = ?",
		Inside.INTERIOR_ID, Inside.INTERIOR, x, y, z, Inside.ENTRY[4], id)
	exports.interior_system:realReloadInterior(id)
	exports["interior-manager"]:addInteriorLogs(id, commandName, player)
	finish(player, id)
end

addCommandHandler("setupobservatory", function(player, commandName, id)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	for _, name in ipairs(RESOURCES) do
		if not isRunning(name) then
			outputChatBox("The observatory can't be set up, because the resource " .. name .. " isn't running.", player, 255, 0, 0)
			return
		end
	end
	if not exports["official-interiors"]:getInteriorsList()[Inside.INTERIOR_ID] then
		outputChatBox("The interior " .. Inside.INTERIOR_ID .. " isn't there yet. Restart the resource official-interiors.", player, 255, 0, 0)
		return
	elseif id and not tonumber(id) then
		outputChatBox("SYNTAX: /" .. commandName .. " [property ID, only if there is a property at the door already]", player, 255, 194, 14)
		return
	end

	local function answer(property, hasAnswer)
		if not isElement(player) then
			return
		elseif not hasAnswer then
			outputChatBox("The database didn't answer. Try it again.", player, 255, 0, 0)
		elseif id and property then
			change(player, commandName, property)
		elseif id then
			outputChatBox("There is no property #" .. id .. ".", player, 255, 0, 0)
		elseif not property then
			make(player, commandName)
		elseif tonumber(property.interior_id) == Inside.INTERIOR_ID then
			outputChatBox("The observatory is open already: property #" .. property.id .. ".", player, 255, 194, 14)
		else
			outputChatBox("There is a property at the door already: #" .. property.id .. " (" .. property.name .. ").", player, 255, 194, 14)
			outputChatBox("Give it the inside of the observatory with /" .. commandName .. " " .. property.id, player, 255, 194, 14)
		end
	end
	if id then
		select(answer, "id = ?", tonumber(id))
	else
		local street = Inside.STREET
		select(answer, "dimensionwithin = 0 AND interiorwithin = 0 AND POW(x - ?, 2) + POW(y - ?, 2) < ? AND ABS(z - ?) < 6 ORDER BY interior_id = ? DESC, id",
			street[1], street[2], NEAR * NEAR, street[3], Inside.INTERIOR_ID)
	end
end)
