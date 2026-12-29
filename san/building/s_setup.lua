--[[
	/setupsan [property ID]: builds San Interglobal. It turns on the maps, places the gates and the lift, and puts the property
	with the nine floors behind the glass front. /setupsan reset builds it again, and
	/setupsan lift only puts the lift back on its places.

	Without an ID it makes a government property. If the old office is still there, it tells its ID, so that nothing is changed
	by accident. The file FLAG remembers which property it is. Without it nobody sees the building.
]]

local FLAG = "building/built.txt"
local GATES = "building/gates.json"
local GATE_PREFIX = "SAN: "
local NAME = "San Interglobal"
local LIFT_NAME = "San Interglobal lift"
local GOVERNMENT_TYPE = 2
local RESOURCES = { "map_manager", "map_load", "gate-manager", "elevator-system", "interior_system", "interior_load", "interior-manager", "official-interiors" }
local OLD_OFFICE = { 718.64, -1378.58, 28.88 }
local NEAR = 8 -- meters
local FIELDS = "SELECT id, name, type, interior_id FROM interiors WHERE deleted = '0' AND "

local function answer(player, isDone, text)
	outputChatBox(text, player, isDone and 0 or 255, isDone and 255 or 0, 0)
end

---- What is remembered

local function readFile(path)
	local file = fileExists(path) and fileOpen(path, true)
	if not file then
		return nil
	end
	local content = fileRead(file, math.max(1, fileGetSize(file)))
	fileClose(file)
	return content
end

local function setBuilt(id)
	local file = fileCreate(FLAG)
	if file then
		fileWrite(file, tostring(id))
		fileClose(file)
	end
	setElementData(resourceRoot, "san:property", id)
end

addEventHandler("onResourceStart", resourceRoot, function()
	local id = tonumber(readFile(FLAG))
	if id then
		setElementData(resourceRoot, "san:property", id)
	end
end)

---- Building

local function getFloors(property)
	local floors = {}
	for number, floor in ipairs(SanHouse.FLOORS) do
		local x, y, z = SanHouse.toWorld(number, unpack(floor.lift))
		table.insert(floors, { floor = tostring(number), name = floor.name, x = x, y = y, z = z, interior = SanHouse.INTERIOR, dimension = property })
	end
	for _, stop in ipairs(SanHouse.OUTSIDE_LIFTS) do
		table.insert(floors, { floor = stop.floor, name = stop.name, x = stop.x, y = stop.y, z = stop.z, interior = 0, dimension = 0 })
	end
	return floors
end

local function readGates(property)
	local list = fromJSON(readFile(GATES) or "")
	if type(list) ~= "table" then
		return nil
	end
	for _, gate in ipairs(list) do
		if gate.interior ~= 0 then
			gate.dimension = property
		end
	end
	return list
end

local function build(player, property)
	local gates = readGates(property)
	if not gates then
		answer(player, false, "San Interglobal wasn't built, because the file with its gates couldn't be read.")
		return
	end
	outputChatBox("Building San Interglobal in property #" .. property .. "...", player, 255, 194, 14)
	setBuilt(property)
	exports.map_manager:placeReadyMap(player, NAME .. " exterior", "editor/maps/san_exterior.json")
	exports.map_manager:placeReadyMap(player, NAME .. " interior", "editor/maps/san_interior.json", property)
	exports["gate-manager"]:importGates({ GATE_PREFIX }, gates, player)
	exports["elevator-system"]:importLift(LIFT_NAME, getFloors(property), player)
	exports.logs:dbLog(player, 4, player, "Built San Interglobal in property #" .. property)
end

---- The property

local function select(callback, condition, ...)
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		callback(rows and rows[1], rows ~= nil and rows ~= false)
	end, exports.mysql:getConn("mta"), FIELDS .. condition .. " LIMIT 1", ...)
end

local function makeProperty(player, commandName)
	local street = SanHouse.STREET
	local id, problem = exports.interior_system:makeProperty(player, commandName, {
		name = NAME, type = GOVERNMENT_TYPE, cost = 0, interiorId = SanHouse.INTERIOR_ID,
		place = { x = street[1], y = street[2], z = street[3], rotation = street[4], interior = 0, dimension = 0 },
	})
	if id then
		build(player, id)
	else
		answer(player, false, problem or "The property couldn't be made.")
	end
end

-- The property gets the new inside, and its front door moves to the glass lobby.
local function changeProperty(player, commandName, id)
	local street = SanHouse.STREET
	local x, y, z = SanHouse.toWorld(1, unpack(SanHouse.ENTRY, 1, 3))
	dbExec(exports.mysql:getConn("mta"), "UPDATE interiors SET x = ?, y = ?, z = ?, angle = ?, interiorwithin = 0, dimensionwithin = 0, interior_id = ?, interior = ?, "
		.. "interiorx = ?, interiory = ?, interiorz = ?, angleexit = ?, locked = 0 WHERE id = ?",
		street[1], street[2], street[3], street[4], SanHouse.INTERIOR_ID, SanHouse.INTERIOR, x, y, z, SanHouse.ENTRY[4], id)
	exports.interior_system:realReloadInterior(id)
	exports["interior-manager"]:addInteriorLogs(id, commandName, player)
	build(player, id)
end

local function isRunning(name)
	local resource = getResourceFromName(name)
	return resource and getResourceState(resource) == "running"
end

addCommandHandler("setupsan", function(player, commandName, option)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	for _, name in ipairs(RESOURCES) do
		if not isRunning(name) then
			answer(player, false, "San Interglobal can't be built, because the resource " .. name .. " isn't running.")
			return
		end
	end

	local built = SanHouse.getProperty()
	local id = tonumber(option)
	if option == "reset" and built then
		build(player, built)
		return
	elseif option == "lift" and built then
		exports["elevator-system"]:importLift(LIFT_NAME, getFloors(built), player)
		return
	elseif option and not id then
		outputChatBox("SYNTAX: /" .. commandName .. " [property ID, or reset / lift if it is built already]", player, 255, 194, 14)
		return
	elseif built and (not id or id == built) then
		outputChatBox("San Interglobal is there already, in property #" .. built .. ". /" .. commandName
			.. " reset builds it again. Your own changes to its maps and gates are lost then.", player, 255, 194, 14)
		return
	end

	local function found(property, hasAnswer)
		if not isElement(player) then
			return
		elseif not hasAnswer then
			answer(player, false, "The database didn't answer. Try it again.")
		elseif id and property then
			changeProperty(player, commandName, id)
		elseif id then
			answer(player, false, "There is no property #" .. id .. ".")
		elseif property then
			outputChatBox("There is a property at this place already: #" .. property.id .. " (" .. tostring(property.name) .. ").", player, 255, 194, 14)
			outputChatBox("Use it with /" .. commandName .. " " .. property.id .. ". Its door moves to the new entrance, and it gets the nine floors.", player, 255, 194, 14)
		else
			makeProperty(player, commandName)
		end
	end
	if id then
		select(found, "id = ?", id)
	else
		local office, street = OLD_OFFICE, SanHouse.STREET
		select(found, "dimensionwithin = 0 AND interiorwithin = 0 AND (POW(x - ?, 2) + POW(y - ?, 2) + POW(z - ?, 2) < ? OR POW(x - ?, 2) + POW(y - ?, 2) + POW(z - ?, 2) < ?) ORDER BY id",
			office[1], office[2], office[3], NEAR * NEAR, street[1], street[2], street[3], NEAR * NEAR)
	end
end)

---- Falling

-- A client tells it. Only somebody who really is below a floor comes back to its lift.
addEvent("san:fell", true)
addEventHandler("san:fell", resourceRoot, function()
	local floor = SanHouse.getFloor(client)
	if not floor then
		return
	end
	local _, _, z = getElementPosition(client)
	local x, y, liftZ = SanHouse.toWorld(floor, unpack(SanHouse.FLOORS[floor].lift))
	if z < liftZ - 2 then
		setElementVelocity(client, 0, 0, 0)
		setElementPosition(client, x, y, liftZ)
	end
end)
