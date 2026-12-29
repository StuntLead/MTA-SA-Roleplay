--[[
	Players who watch a CCTV, a body cam, a dash cam or a recording.

	Players only receive what happens in their own interior and dimension, so someone who watches is moved to those of
	the camera, invisible and frozen, and put back afterwards. Only one part of this resource can use a player at a time.

	Somebody who watches on the screen of a police computer (the mdc resource) can also sit in a car. Nobody can leave the
	interior or dimension of their car, so there they only see cameras in the same ones, and their car is what is frozen.
]]

Watching = {}

-- Time for the area around the player to load again before they can move.
local UNFREEZE_DELAY = 2000

local sessions = {} -- [player] = what to restore when they stop watching
local unfreezeTimers = {} -- [player] = timer
local frozenCars = {} -- [vehicle] = the timer that unfreezes it, or true while somebody watches in it

local MAX_SPEED = 0.05 -- of the car of a driver who starts to watch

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

-- The same for the screen of a police computer
function Watching.getScreenProblem(player, interior, dimension)
	local car = getPedOccupiedVehicle(player)
	if not car then
		return Watching.getProblem(player, "a camera")
	elseif isPedDead(player) or sessions[player] or getElementData(player, "viewingInterior") then
		return "You can't watch a camera at the moment."
	elseif interior ~= getElementInterior(player) or dimension ~= getElementDimension(player) then
		return "This camera is inside a building. Watch it on a computer at a desk, not in a car."
	end
	local x, y, z = getElementVelocity(car)
	if getVehicleController(car) == player and x * x + y * y + z * z > MAX_SPEED * MAX_SPEED then
		return "Stop the vehicle first."
	end
end

function Watching.isScreen(player)
	return sessions[player] ~= nil and sessions[player].isScreen
end

-- Whether they were moved away to see something that is somewhere else
function Watching.isAway(player)
	return sessions[player] ~= nil and sessions[player].moved == true
end

-- Somebody in a car can't be moved to another interior or dimension
function Watching.canShow(player, interior, dimension)
	local session = sessions[player]
	return not session.car or interior == session.interior and dimension == session.dimension
end

-- The ground below a car can be gone while the camera of its driver is far away, so the car must not move.
local function freezeCar(car, player)
	local driver = getVehicleController(car)
	if driver and driver ~= player then
		return false
	elseif frozenCars[car] and isTimer(frozenCars[car]) then
		killTimer(frozenCars[car])
	elseif isElementFrozen(car) then
		return false
	end
	frozenCars[car] = true
	setElementFrozen(car, true)
	return true
end

local function unfreezeCar(car, isNow)
	if isNow then
		frozenCars[car] = nil
		if isElement(car) then
			setElementFrozen(car, false)
		end
	else
		frozenCars[car] = setTimer(unfreezeCar, UNFREEZE_DELAY, 1, car, true)
	end
end

-- Moves someone who watches to another interior and dimension
function Watching.show(player, interior, dimension)
	local session = sessions[player]
	if session.car then
		return
	end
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
function Watching.start(player, interior, dimension, onStop, isScreen)
	local car = isScreen and getPedOccupiedVehicle(player)
	if car then
		sessions[player] = {
			interior = getElementInterior(player), dimension = getElementDimension(player),
			shownInterior = getElementInterior(player), shownDimension = getElementDimension(player),
			car = car, isCarFrozen = freezeCar(car, player), onStop = onStop, isScreen = true,
		}
		return
	end

	local x, y, z = getElementPosition(player)
	sessions[player] = {
		interior = getElementInterior(player),
		dimension = getElementDimension(player),
		-- A player still waiting to be unfrozen from the last camera was not frozen by anything else.
		frozen = not cancelUnfreeze(player) and isElementFrozen(player),
		moved = false,
		onStop = onStop,
		isScreen = isScreen == true,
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
		and (not session.car or getPedOccupiedVehicle(player) == session.car)
end

function Watching.stop(player, message, unfreezeNow)
	local session = sessions[player]
	if not session then
		return false
	end
	local isInPlace = Watching.isInPlace(player)
	sessions[player] = nil

	if session.car then
		if session.isCarFrozen then
			unfreezeCar(session.car, unfreezeNow)
		end
		setCameraTarget(player, player)
		session.onStop(player)
		if message then
			outputChatBox(message, player, 255, 194, 14)
		end
		return true
	end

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
	if sessions[source] and sessions[source].isCarFrozen then
		unfreezeCar(sessions[source].car, true)
	end
	sessions[source] = nil
end)

addEventHandler("onPlayerVehicleExit", root, function()
	if sessions[source] and sessions[source].car then
		Watching.stop(source)
	end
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
	for car in pairs(frozenCars) do
		if isElement(car) then
			setElementFrozen(car, false)
		end
	end
end)
