--[[
	Players who watch a CCTV, a body cam, a dash cam or a recording.

	Players only receive what happens in their own interior and dimension, so someone who watches is moved to those of
	the camera, invisible and frozen, and put back afterwards. Only one part of this resource can use a player at a time.
]]

Watching = {}

-- Time for the area around the player to load again before they can move.
local UNFREEZE_DELAY = 2000

local sessions = {} -- [player] = what to restore when they stop watching
local unfreezeTimers = {} -- [player] = timer

local function cancelUnfreeze(player)
	if not unfreezeTimers[player] then
		return false
	end
	if isTimer(unfreezeTimers[player]) then
		killTimer(unfreezeTimers[player])
	end
	unfreezeTimers[player] = nil
	return true
end

-- Why a player can't watch something right now, or nil. The name is what they want to watch.
function Watching.getProblem(player, name)
	if isPedDead(player) or getPedOccupiedVehicle(player) then
		return "You must be on foot to watch " .. name .. "."
	end
	-- Already in recon, freecam, TV, an interior preview or something similar.
	if sessions[player] or getCameraTarget(player) ~= player or getElementData(player, "viewingInterior") or isElementAttached(player) then
		return "You can't watch " .. name .. " at the moment."
	end
end

-- Moves someone who watches to another interior and dimension
function Watching.show(player, interior, dimension)
	local session = sessions[player]
	local moved = interior ~= session.interior or dimension ~= session.dimension
	if moved and not session.moved then
		session.alpha = getElementAlpha(player)
		setElementAlpha(player, 0)
		setElementCollisionsEnabled(player, false)
	end
	setElementInterior(player, interior)
	setElementDimension(player, dimension)
	setCameraInterior(player, interior)
	if session.moved and not moved then
		setElementCollisionsEnabled(player, true)
		setElementAlpha(player, session.alpha)
	end
	session.moved = moved
	session.shownInterior, session.shownDimension = interior, dimension
end

-- onStop is called with the player when they stop, whatever the reason was. Not when they leave the server.
function Watching.start(player, interior, dimension, onStop)
	local x, y, z = getElementPosition(player)
	sessions[player] = {
		interior = getElementInterior(player),
		dimension = getElementDimension(player),
		-- A player still waiting to be unfrozen from the last camera was not frozen by anything else.
		frozen = not cancelUnfreeze(player) and isElementFrozen(player),
		moved = false,
		onStop = onStop,
	}

	-- saveplayer-system saves this position instead of the current one, and item-system blocks dropping items.
	setElementData(player, "viewingInterior", { getElementDimension(player), getElementInterior(player), x, y, z })
	setElementFrozen(player, true)
	Watching.show(player, interior, dimension)
end

-- False if something else, such as an admin, has moved them since
function Watching.isInPlace(player)
	local session = sessions[player]
	return session ~= nil and getElementInterior(player) == session.shownInterior and getElementDimension(player) == session.shownDimension
end

function Watching.stop(player, message, unfreezeNow)
	local session = sessions[player]
	if not session then
		return false
	end
	local isInPlace = Watching.isInPlace(player)
	sessions[player] = nil

	removeElementData(player, "viewingInterior")

	if session.moved then
		if isInPlace then
			setElementInterior(player, session.interior)
			setElementDimension(player, session.dimension)
		end
		setElementCollisionsEnabled(player, true)
		setElementAlpha(player, session.alpha)
	end
	setCameraInterior(player, getElementInterior(player))
	setCameraTarget(player, player)

	if not session.frozen then
		if unfreezeNow then
			setElementFrozen(player, false)
		else
			unfreezeTimers[player] = setTimer(function()
				unfreezeTimers[player] = nil
				if isElement(player) then
					setElementFrozen(player, false)
				end
			end, UNFREEZE_DELAY, 1)
		end
	end

	session.onStop(player)
	if message then
		outputChatBox(message, player, 255, 194, 14)
	end
	return true
end

addEventHandler("onPlayerWasted", root, function()
	Watching.stop(source, nil, true)
end)

addEventHandler("onPlayerQuit", root, function()
	cancelUnfreeze(source)
	sessions[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	local players = {}
	for player in pairs(sessions) do
		players[#players + 1] = player
	end
	for _, player in ipairs(players) do
		Watching.stop(player, nil, true)
	end
	for player in pairs(unfreezeTimers) do
		if isElement(player) then
			setElementFrozen(player, false)
		end
	end
end)
