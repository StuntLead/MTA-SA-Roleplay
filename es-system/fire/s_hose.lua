-- Who holds a hose, and where it comes from: a fire truck or a hydrant.

local SLACK = 5 -- metres that a hose stretches before it slips away
local CHECK_INTERVAL = 1000

local hoses = {} -- [player] = { truck = , hydrant = , isSpraying = }

function isUsingHose(player)
	return hoses[player] ~= nil and hoses[player].isSpraying == true
end

local function getSource(hose)
	if hose.truck then
		if isElement(hose.truck) and not isVehicleBlown(hose.truck) then
			local x, y, z = getElementPosition(hose.truck)
			return x, y, z, FireGear.HOSE_LENGTH.truck
		end
	else
		local hydrant = HYDRANTS[hose.hydrant]
		return hydrant[1], hydrant[2], hydrant[3], FireGear.HOSE_LENGTH.hydrant
	end
end

local function setSpraying(player, isSpraying)
	local hose = hoses[player]
	if hose and hose.isSpraying ~= isSpraying then
		hose.isSpraying = isSpraying
		setElementData(player, "fire:spray", isSpraying)
		if isSpraying then
			setPedAnimation(player, "FLAME", "FLAME_fire", -1, true, false, false, false)
		else
			setPedAnimation(player)
		end
	end
end

function dropHose(player, message)
	if hoses[player] then
		setSpraying(player, false)
		hoses[player] = nil
		setElementData(player, "fire:hose", false)
		if message then
			outputChatBox(message, player, 255, 194, 14)
		end
	end
end

local function takeHose(player, hose, data)
	local count = 0
	for _, other in pairs(hoses) do
		if other.truck == hose.truck and other.hydrant == hose.hydrant then
			count = count + 1
		end
	end
	if count >= (hose.truck and FireGear.HOSES_PER_TRUCK or 1) then
		outputChatBox("All hoses here are in use.", player, 255, 0, 0)
		return
	end
	hoses[player] = hose
	setElementData(player, "fire:hose", data)
	triggerEvent("sendAme", player, "takes a fire hose.")
	outputChatBox("Hold the left mouse button to spray where you look. BACKSPACE drops the hose.", player, 255, 194, 14)
end

function toggleHose(player, truck)
	if hoses[player] then
		dropHose(player)
		triggerEvent("sendAme", player, "puts the fire hose back.")
	elseif truck then
		takeHose(player, { truck = truck }, { truck = truck })
	end
end

addEvent("fire:hydrant", true)
addEventHandler("fire:hydrant", resourceRoot, function()
	if getElementData(client, "loggedin") ~= 1 or isPedDead(client) or getPedOccupiedVehicle(client) or not LSES.isFirefighter(client) then
		return
	end
	local index = FireGear.findHydrant(client)
	if hoses[client] then
		toggleHose(client)
	elseif index then
		local hydrant = HYDRANTS[index]
		takeHose(client, { hydrant = index }, { x = hydrant[1], y = hydrant[2], z = hydrant[3] + 0.4 })
	end
end)

addEvent("fire:drop", true)
addEventHandler("fire:drop", resourceRoot, function()
	dropHose(client, "You dropped the hose.")
end)

addEvent("fire:spray", true)
addEventHandler("fire:spray", resourceRoot, function(isSpraying)
	if hoses[client] and not isPedDead(client) then
		setSpraying(client, isSpraying == true)
	end
end)

setTimer(function()
	for player, hose in pairs(hoses) do
		local x, y, z, length = getSource(hose)
		if not x or getPedOccupiedVehicle(player) then
			dropHose(player, "You dropped the hose.")
		elseif not LSES.isWithin(player, x, y, z, length + SLACK, 0, 0) then
			dropHose(player, "The hose is too short, it slipped out of your hands.")
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onPlayerWasted", root, function()
	dropHose(source)
end)

addEventHandler("onPlayerQuit", root, function()
	hoses[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player, hose in pairs(hoses) do
		if hose.isSpraying then
			setPedAnimation(player)
		end
	end
end)
