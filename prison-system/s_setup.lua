--[[
	/setupprison: builds the prison. It turns on the two maps, places the gates and puts the front door of the property on
	the square of the prison.
]]

local MAPS = {
	{ "Federal Prison exterior", "editor/maps/prison_exterior.json" },
	{ "Federal Prison interior", "editor/maps/prison_interior.json" },
}
local FRONT_DOOR = { 1051.4, -328.7, 74.3, 180 } -- x, y, z, rotation
local WAY_OUT = { 2541.72, -1303.89, 1025.07, 265 } -- the same, on the inside

local function readGates()
	local file = fileOpen("gates.json", true)
	if not file then
		return nil
	end
	local list = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	return list
end

local function moveFrontDoor(player)
	local function answer(isDone, message)
		if isElement(player) then
			outputChatBox(message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
		end
	end
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		local property = rows and rows[1]
		if not property or tonumber(property.interior) ~= PRISON.interior then
			answer(false, "The front door wasn't moved, because property #" .. PRISON.dimension .. " isn't the interior of the prison.")
			return
		end
		local door, out = FRONT_DOOR, WAY_OUT
		execute("UPDATE interiors SET x = ?, y = ?, z = ?, angle = ?, interiorwithin = 0, dimensionwithin = 0, interiorx = ?, interiory = ?, interiorz = ?, angleexit = ?, locked = 0 WHERE id = ?",
			door[1], door[2], door[3], door[4], out[1], out[2], out[3], out[4], PRISON.dimension)
		exports.interior_system:realReloadInterior(PRISON.dimension)
		answer(true, "The front door of property #" .. PRISON.dimension .. " (" .. tostring(property.name) .. ") is at the prison now, and unlocked.")
	end, exports.mysql:getConn("mta"), "SELECT name, interior FROM interiors WHERE id = ?", PRISON.dimension)
end

addCommandHandler("setupprison", function(player, commandName, option)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	for _, name in ipairs({ "map_manager", "map_load", "gate-manager", "interior_system" }) do
		if not isRunning(name) then
			outputChatBox("The prison can't be built, because the resource " .. name .. " isn't running.", player, 255, 0, 0)
			return
		end
	end
	if option ~= "reset" and next(exports["gate-manager"]:getGateStates("Prison: ")) then
		outputChatBox("The prison is there already. /" .. commandName .. " reset builds it again. Your own changes to its maps and gates are lost then.", player, 255, 194, 14)
		return
	end
	local gates = readGates()
	if not gates then
		outputChatBox("The file with the gates of the prison couldn't be read.", player, 255, 0, 0)
		return
	end

	outputChatBox("Building the Federal Prison...", player, 255, 194, 14)
	for _, map in ipairs(MAPS) do
		exports.map_manager:placeReadyMap(player, map[1], map[2])
	end
	exports["gate-manager"]:importGates({ "Prison: ", "LSPD: Cell " }, gates, player)
	moveFrontDoor(player)
	exports.logs:dbLog(player, 4, player, "Built the Federal Prison" .. (option == "reset" and " again" or ""))
end)
