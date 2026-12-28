--[[
	/setupstation: builds the outside of the LSPD station. It turns on the map, places the two gates that belong to it,
	moves the impound with its two people to the new yard, and gives the guard a new place.

	The file FLAG remembers that the station is there. Without it nobody sees it.
]]

local FLAG = "station/built.txt"
local MAP = { "LSPD Station exterior", "editor/maps/lspd_exterior.json" }
local RESOURCES = { "map_manager", "map_load", "gate-manager", "tow-system", "factions" }
local GATE_PREFIX = "LSPD Station: "

local function answer(player, isDone, message)
	if isElement(player) then
		outputChatBox(message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
	end
end

local function setBuilt()
	if not fileExists(FLAG) then
		local file = fileCreate(FLAG)
		if file then
			fileWrite(file, "The outside of the LSPD station was built with /setupstation.")
			fileClose(file)
		end
	end
	setElementData(resourceRoot, "station:built", true)
	placeGuard()
end

addEventHandler("onResourceStart", resourceRoot, function()
	setElementData(resourceRoot, "station:speaker", false)
	if fileExists(FLAG) then
		setBuilt()
	end
end)

local function readGates()
	local file = fileOpen("station/gates.json", true)
	if not file then
		return nil
	end
	local list = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	return list
end

addCommandHandler("setupstation", function(player, commandName, option)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	for _, name in ipairs(RESOURCES) do
		local resource = getResourceFromName(name)
		if not resource or getResourceState(resource) ~= "running" then
			answer(player, false, "The station can't be built, because the resource " .. name .. " isn't running.")
			return
		end
	end
	if option ~= "reset" and Station.isBuilt() then
		outputChatBox("The station is there already. /" .. commandName
			.. " reset builds it again. Your own changes to its map and its two gates are lost then.", player, 255, 194, 14)
		return
	end
	local gates = readGates()
	if not gates then
		answer(player, false, "The file with the gates couldn't be read.")
		return
	end

	outputChatBox("Building the outside of the LSPD station...", player, 255, 194, 14)
	setBuilt()
	exports.map_manager:placeReadyMap(player, MAP[1], MAP[2])
	exports["gate-manager"]:importGates({ GATE_PREFIX }, gates, player)
	exports["tow-system"]:setStationLot(player)
	exports.logs:dbLog(player, 4, player, "Built the outside of the LSPD station" .. (option == "reset" and " again" or ""))
end, false, false)
