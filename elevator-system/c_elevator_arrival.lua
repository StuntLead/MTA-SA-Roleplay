--[[
	Whoever comes out of an elevator stands still until the floor there is loaded, and then exactly on it. So nobody falls
	through a floor that isn't there yet, and nobody stands in a floor when an elevator was placed a bit too low or too high.
]]

local STEP, MIN_WAIT, MAX_WAIT = 50, 250, 5000 -- milliseconds
local ABOVE, BELOW = 0.6, 1.6 -- meters around the place of the elevator where the floor can be
local MIDDLE = 1 -- meters from the feet to the middle of a player, which is their position
local NEAR = 1.5

local timer

local function getFloorHeight(x, y, z)
	local isHit, _, _, height = processLineOfSight(x, y, z + ABOVE, x, y, z - BELOW, true, false, false, true, false, false, false, false, localPlayer)
	return isHit and height or nil
end

local function isAt(x, y, interior, dimension)
	local playerX, playerY = getElementPosition(localPlayer)
	return getElementInterior(localPlayer) == interior and getElementDimension(localPlayer) == dimension
		and getDistanceBetweenPoints2D(x, y, playerX, playerY) < NEAR
end

local function release()
	if timer then
		killTimer(timer)
		timer = nil
		setElementFrozen(localPlayer, false)
	end
end

local function hold(x, y, z)
	setElementFrozen(localPlayer, true) -- every time, because the object-system ends it too early
	setElementPosition(localPlayer, x, y, z, false)
end

addEvent("elevator:arrive", true)
addEventHandler("elevator:arrive", resourceRoot, function(x, y, z, interior, dimension)
	release()
	if getPedOccupiedVehicle(localPlayer) or not isAt(x, y, interior, dimension) then
		return
	end
	local start = getTickCount()
	hold(x, y, z)
	timer = setTimer(function()
		if not isAt(x, y, interior, dimension) then -- somebody else moved the player
			release()
			return
		end
		local time, height = getTickCount() - start, getFloorHeight(x, y, z)
		hold(x, y, height and height + MIDDLE or z)
		if time >= MAX_WAIT or (height and time >= MIN_WAIT) then
			release()
		end
	end, STEP, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, release)
