--[[
	Flies the helicopter while its pilot looks through the camera. It holds the place, follows the target, or goes where
	the pilot wants to with the keys. It climbs over buildings in the way.

	A good pilot is faster: with somebody else at the camera there is no autopilot.
]]

HeliPilot = {}

local UNIT = 50 -- the game counts in metres per 1/50 second
local SPEED, FAST_SPEED, CLIMB_SPEED = 18, 38, 8 -- metres per second
local AGILITY = 0.9 -- how fast it reaches a new speed
local HOLD = 1.6 -- how strongly it goes back to its place
local LEAN = 0.009 -- how much it leans, per metre per second
local STRAIGHTEN, TURN_SPEED = 2.5, 40

local NEAREST, FARTHEST = 30, 60 -- metres to the target, seen from above
local TARGET_HEIGHT = 40 -- metres above the target
local GROUND_HEIGHT = 12
local HIGHEST = 500
local LOOK_AHEAD = 2.6 -- seconds
local STOP_DISTANCE = 18
local LOWEST_HEALTH = 300

-- { speedX, speedY, speedZ, x, y, z = the place to hold, status, isFlying }
local flight = nil

local function isPressed(...)
	if isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() then
		return false
	end
	for _, key in ipairs({ ... }) do
		if getKeyState(key) then
			return true
		end
	end
	return false
end

-- 1, -1 or 0
local function getAxis(isPositive, isNegative)
	return (isPositive and 1 or 0) - (isNegative and 1 or 0)
end

local function limit(value, most)
	return math.max(-most, math.min(most, value))
end

-- How far it is to something in this direction, or nil
local function findObstacle(vehicle, x, y, z, toX, toY, toZ)
	local isHit, hitX, hitY, hitZ = processLineOfSight(x, y, z, toX, toY, toZ, true, true, false, true, true, false, false, false, vehicle)
	return isHit and getDistanceBetweenPoints3D(x, y, z, hitX, hitY, hitZ) or nil
end

-- Where the keys want to go, or nil without one
local function getKeysSpeed(heading)
	local forward = getAxis(isPressed("w"), isPressed("s"))
	local right = getAxis(isPressed("d"), isPressed("a"))
	if forward == 0 and right == 0 then
		return
	end
	local speed = isPressed("lshift", "rshift") and FAST_SPEED or SPEED
	local length = math.sqrt(forward * forward + right * right)
	heading = math.rad(heading)
	local frontX, frontY = -math.sin(heading), math.cos(heading)
	return (frontX * forward + frontY * right) / length * speed, (frontY * forward - frontX * right) / length * speed
end

-- Next to the target, and as fast as it
local function getFollowSpeed(x, y, target)
	local targetX, targetY = getElementPosition(target)
	local awayX, awayY = targetX - x, targetY - y
	local distance = math.max(0.1, math.sqrt(awayX * awayX + awayY * awayY))
	local wrong = distance > FARTHEST and distance - FARTHEST or distance < NEAREST and distance - NEAREST or 0
	local speedX, speedY = getElementVelocity(HeliCam.getVelocityElement(target))
	speedX, speedY = speedX * UNIT + awayX / distance * wrong * 0.5, speedY * UNIT + awayY / distance * wrong * 0.5
	local speed = math.sqrt(speedX * speedX + speedY * speedY)
	if speed > FAST_SPEED then
		speedX, speedY = speedX / speed * FAST_SPEED, speedY / speed * FAST_SPEED
	end
	return speedX, speedY
end

-- Slower towards something in the way, and up. Returns the speeds that are safe.
local function avoid(vehicle, x, y, z, speedX, speedY, speedZ)
	-- the way that it flies already, and the way that it wants to fly
	for _, way in ipairs({ { flight.speedX, flight.speedY }, { speedX, speedY } }) do
		local speed = math.sqrt(way[1] ^ 2 + way[2] ^ 2)
		if speed > 1 then
			local reach = STOP_DISTANCE + speed * LOOK_AHEAD
			local frontX, frontY = way[1] / speed, way[2] / speed
			for _, height in ipairs({ -3, 1.5 }) do
				local distance = findObstacle(vehicle, x, y, z + height, x + frontX * reach, y + frontY * reach, z + height)
				if distance then
					local wanted = math.sqrt(speedX * speedX + speedY * speedY)
					local most = math.max(0, distance - STOP_DISTANCE) * 0.45
					if wanted > most then
						speedX, speedY = speedX / wanted * most, speedY / wanted * most
					end
					speedZ = CLIMB_SPEED
					flight.status = "climbing over a building"
				end
			end
		end
	end
	local ground = findObstacle(vehicle, x, y, z - 2, x, y, z - 2 - GROUND_HEIGHT)
	local water = getWaterLevel(x, y, z)
	if ground or water and z - water < GROUND_HEIGHT then
		speedZ = math.max(speedZ, math.min(4, GROUND_HEIGHT - (ground or z - water)))
	elseif z > HIGHEST then
		speedZ = math.min(speedZ, 0)
	end
	return speedX, speedY, speedZ
end

-- Turns it upright, leaning to where it flies, with the nose in front
local function turnUpright(vehicle)
	local matrix = getElementMatrix(vehicle, false)
	local up, front = matrix[3], matrix[2]
	local wantX, wantY = flight.speedX * LEAN, flight.speedY * LEAN
	local length = math.sqrt(wantX * wantX + wantY * wantY + 1)
	wantX, wantY = wantX / length, wantY / length
	local wantZ = 1 / length
	-- the axis to turn around: up x wanted up
	local turnX = (up[2] * wantZ - up[3] * wantY) * STRAIGHTEN
	local turnY = (up[3] * wantX - up[1] * wantZ) * STRAIGHTEN
	local turnZ = 0
	if math.sqrt(flight.speedX ^ 2 + flight.speedY ^ 2) > 4 then
		local heading = math.deg(math.atan2(-front[1], front[2]))
		local wanted = math.deg(math.atan2(-flight.speedX, flight.speedY))
		turnZ = math.rad(limit((wanted - heading + 180) % 360 - 180, TURN_SPEED))
	end
	setElementAngularVelocity(vehicle, turnX / UNIT, turnY / UNIT, turnZ / UNIT)
end

--[[
	One frame. heading is where the camera looks, and target what it follows, if isSeen. Returns why it can't fly the
	helicopter anymore, or nil.
]]
function HeliPilot.update(seconds, vehicle, heading, target, isSeen)
	if not flight or seconds <= 0 then
		return
	elseif flight.isFlying and (not getVehicleEngineState(vehicle) or getElementHealth(vehicle) < LOWEST_HEALTH) then
		return "The autopilot turned off, the helicopter has a problem!"
	elseif not flight.isFlying or isElementFrozen(vehicle) then
		return -- it stands on the ground
	end

	local x, y, z = getElementPosition(vehicle)
	flight.status = "holds the place"
	local speedX, speedY = getKeysSpeed(heading)
	local speedZ = getAxis(isPressed("space"), isPressed("lctrl", "rctrl")) * CLIMB_SPEED
	if speedX then
		flight.status = "flies where you look"
	elseif isElement(target) and isSeen then
		flight.status = "follows the target"
		speedX, speedY = getFollowSpeed(x, y, target)
		local _, _, targetZ = getElementPosition(target)
		speedZ = math.max(speedZ, limit(targetZ + TARGET_HEIGHT - z, CLIMB_SPEED))
		if speedZ < 0 and not isPressed("lctrl", "rctrl") then
			speedZ = 0 -- higher than needed is fine
		end
	else
		speedX, speedY = 0, 0
	end
	speedX, speedY, speedZ = avoid(vehicle, x, y, z, speedX, speedY, speedZ)

	local part = 1 - math.exp(-AGILITY * seconds)
	flight.speedX, flight.speedY = flight.speedX + (speedX - flight.speedX) * part, flight.speedY + (speedY - flight.speedY) * part
	flight.speedZ = flight.speedZ + (speedZ - flight.speedZ) * (1 - math.exp(-2 * AGILITY * seconds))
	flight.x, flight.y, flight.z = flight.x + flight.speedX * seconds, flight.y + flight.speedY * seconds, flight.z + flight.speedZ * seconds

	-- The game pulls it down a little, and something can push it. It goes back, but not if it is stuck far away.
	local wrongX, wrongY, wrongZ = limit(flight.x - x, 3), limit(flight.y - y, 3), limit(flight.z - z, 3)
	flight.x, flight.y, flight.z = x + wrongX, y + wrongY, z + wrongZ
	setElementVelocity(vehicle, (flight.speedX + wrongX * HOLD) / UNIT, (flight.speedY + wrongY * HOLD) / UNIT, (flight.speedZ + wrongZ * HOLD) / UNIT)
	turnUpright(vehicle)
end

function HeliPilot.start(vehicle)
	local x, y, z = getElementPosition(vehicle)
	local speedX, speedY, speedZ = getElementVelocity(vehicle)
	flight = {
		x = x, y = y, z = z, speedX = speedX * UNIT, speedY = speedY * UNIT, speedZ = speedZ * UNIT,
		isFlying = getVehicleEngineState(vehicle) and not isVehicleOnGround(vehicle),
	}
	flight.status = flight.isFlying and "holds the place" or "off, the helicopter is on the ground"
end

function HeliPilot.stop()
	flight = nil
end

function HeliPilot.getStatus()
	return flight and flight.status or "off"
end
