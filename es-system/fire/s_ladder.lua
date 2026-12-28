--[[
	The ladders of the fire trucks. A firefighter carries one to a wall and puts it there, then everybody can climb it.
	The game of the firefighter finds the place, see c_ladder.lua. Each ladder is an element of its own type, so players who
	join later see it too.
]]

local MAX_LADDERS = 6
local LIFETIME = 30 * 60 -- seconds
local PLACE_DISTANCE = 8
local MAX_HEIGHT = 7.5

local carries = {} -- [player] = true
local ladders = {} -- [element] = when it was placed

function toggleLadder(player)
	carries[player] = not carries[player] or nil
	setElementData(player, "fire:ladder", carries[player] == true)
	triggerEvent("sendAme", player, carries[player] and "takes a ladder." or "puts the ladder back.")
	if carries[player] then
		outputChatBox("Walk to a wall and press E to put the ladder there.", player, 255, 194, 14)
	end
end

local function isPoint(point)
	if type(point) ~= "table" then
		return false
	end
	for axis = 1, 3 do
		local value = point[axis]
		if type(value) ~= "number" or value ~= value or math.abs(value) > 10000 then
			return false
		end
	end
	return true
end

-- foot and landing are where a player stands before and after climbing. tilt and heading turn the ladder.
addEvent("fire:ladder:place", true)
addEventHandler("fire:ladder:place", resourceRoot, function(foot, landing, tilt, heading)
	if not carries[client] or isPedDead(client) or getPedOccupiedVehicle(client) or not isPoint(foot) or not isPoint(landing)
		or type(tilt) ~= "number" or type(heading) ~= "number" then
		return
	end
	local interior, dimension = getElementInterior(client), getElementDimension(client)
	if not LSES.isWithin(client, foot[1], foot[2], foot[3], PLACE_DISTANCE, interior, dimension)
		or getDistanceBetweenPoints2D(foot[1], foot[2], landing[1], landing[2]) > PLACE_DISTANCE or math.abs(landing[3] - foot[3]) > MAX_HEIGHT then
		return
	end
	local count = 0
	for _ in pairs(ladders) do
		count = count + 1
	end
	if count >= MAX_LADDERS then
		outputChatBox("There are too many ladders in the city. Take one down first.", client, 255, 0, 0)
		return
	end

	local ladder = createElement("fire-ladder")
	setElementData(ladder, "ladder", { foot = foot, landing = landing, tilt = tilt, heading = heading, interior = interior, dimension = dimension })
	ladders[ladder] = getTickCount()
	carries[client] = nil
	setElementData(client, "fire:ladder", false)
	triggerEvent("sendAme", client, "puts a ladder against the wall.")
end)

addEvent("fire:ladder:take", true)
addEventHandler("fire:ladder:take", resourceRoot, function(ladder)
	if not isElement(ladder) or not ladders[ladder] or carries[client] or not LSES.isFirefighter(client) or isPedDead(client) then
		return
	end
	local data = getElementData(ladder, "ladder")
	if LSES.isWithin(client, data.foot[1], data.foot[2], data.foot[3], 5, data.interior, data.dimension) then
		ladders[ladder] = nil
		destroyElement(ladder)
		toggleLadder(client)
	end
end)

-- Everybody sees how somebody climbs. The player's own game moves them.
addEvent("fire:climb", true)
addEventHandler("fire:climb", resourceRoot, function(isClimbing)
	if isPedDead(client) or getPedOccupiedVehicle(client) then
		return
	end
	if isClimbing == true then
		setPedAnimation(client, "ped", "CLIMB_idle", -1, true, false, false, true)
	else
		setPedAnimation(client)
	end
end)

setTimer(function()
	for ladder, placedAt in pairs(ladders) do
		if getTickCount() - placedAt > LIFETIME * 1000 then
			ladders[ladder] = nil
			destroyElement(ladder)
		end
	end
end, 60000, 0)

addEventHandler("onPlayerWasted", root, function()
	if carries[source] then
		carries[source] = nil
		setElementData(source, "fire:ladder", false)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	carries[source] = nil
end)
