--[[
	Ladders: carrying one, finding the place at a wall for it, and climbing. A ladder stands in front of a wall and leans
	against its edge, and a player ends up on the roof behind that edge.
]]

local LENGTH = 7
local MIN_HEIGHT, MAX_HEIGHT = 1.6, 6.6
local REACH = 2.5 -- metres in front of the player
local HEIGHT_STEP = 0.25
local LEAN = 0.25 -- metres away from the wall for each metre of height
local CLIMB_SPEED = 1.6 -- metres per second
local VIEW_DISTANCE = 120

local objects = {} -- [ladder element] = object
local carried = {} -- [player] = object
local climb -- { from = , to = , startedAt = , duration = }

local function isClear(x, y, z, toX, toY, toZ)
	return not processLineOfSight(x, y, z, toX, toY, toZ, true, false, false, true, false)
end

-- Where a ladder can stand in front of the player: { foot, landing, tilt, heading }, or nothing.
function findLadderPlace()
	local x, y, z = getElementPosition(localPlayer)
	local angle = math.rad(getPedRotation(localPlayer))
	local isHit, wallX, wallY, _, _, nx, ny, nz = processLineOfSight(x, y, z, x - math.sin(angle) * REACH, y + math.cos(angle) * REACH, z, true, false, false, true, false)
	if not isHit or math.abs(nz) > 0.5 then
		return nil
	end
	local length = math.sqrt(nx * nx + ny * ny)
	nx, ny = nx / length, ny / length
	if nx * (x - wallX) + ny * (y - wallY) < 0 then
		nx, ny = -nx, -ny
	end

	-- Up along the wall until there is nothing any more.
	local ground = z - 1
	local edge
	for height = MIN_HEIGHT, MAX_HEIGHT, HEIGHT_STEP do
		local lookZ = ground + height
		if not isClear(x, y, lookZ - HEIGHT_STEP, x, y, lookZ) then
			return nil -- something is above the player
		end
		if isClear(wallX + nx * 0.4, wallY + ny * 0.4, lookZ, wallX - nx * 0.7, wallY - ny * 0.7, lookZ) then
			edge = lookZ
			break
		end
	end
	if not edge then
		return nil
	end
	local landX, landY = wallX - nx * 0.7, wallY - ny * 0.7
	local isRoof, _, _, roofZ = processLineOfSight(landX, landY, edge + 0.1, landX, landY, edge - 1.6, true, false, false, true, false)
	if not isRoof or roofZ - ground < MIN_HEIGHT or not isClear(landX, landY, roofZ + 0.2, landX, landY, roofZ + 1.8) then
		return nil
	end

	local height = math.max(edge, roofZ) - ground
	local away = 0.25 + height * LEAN
	local footX, footY = wallX + nx * away, wallY + ny * away
	return {
		foot = { footX, footY, ground + 1 },
		landing = { landX, landY, roofZ + 1 },
		tilt = -math.deg(math.atan2(away - 0.1, height)),
		heading = -math.deg(math.atan2(-nx, -ny)),
	}
end

local function placeLadder(place)
	triggerServerEvent("fire:ladder:place", resourceRoot, place.foot, place.landing, place.tilt, place.heading)
end

Prompt.addFinder(function(x, y, z)
	if getElementData(localPlayer, "fire:ladder") then
		local place = findLadderPlace()
		if place then
			return { place.foot[1], place.foot[2], place.foot[3], interior = getElementInterior(localPlayer), dimension = getElementDimension(localPlayer),
				radius = 4, text = "Put the ladder here", action = function()
					placeLadder(place)
				end }
		end
	end
end)

-- CLIMBING

local function stopClimbing()
	if climb then
		climb = nil
		setElementCollisionsEnabled(localPlayer, true)
		setElementFrozen(localPlayer, false)
		triggerServerEvent("fire:climb", resourceRoot, false)
	end
end

local function startClimbing(from, to, heading)
	if climb or isElementFrozen(localPlayer) or isPedDead(localPlayer) or getPedOccupiedVehicle(localPlayer) then
		return
	end
	local isUp = to[3] > from[3]
	local lower, upper = isUp and from or to, isUp and to or from
	-- along the ladder first, and the last step over the edge
	climb = { from = from, to = to, isUp = isUp, edge = { lower[1] + (upper[1] - lower[1]) * 0.6, lower[2] + (upper[2] - lower[2]) * 0.6, upper[3] },
		startedAt = getTickCount(), duration = math.max(1200, (upper[3] - lower[3]) / CLIMB_SPEED * 1000) }
	setElementCollisionsEnabled(localPlayer, false)
	setElementFrozen(localPlayer, true)
	setPedRotation(localPlayer, heading)
	triggerServerEvent("fire:climb", resourceRoot, true)
end

local function mix(a, b, share)
	return a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share, a[3] + (b[3] - a[3]) * share
end

addEventHandler("onClientPreRender", root, function()
	if not climb then
		return
	end
	if isPedDead(localPlayer) then
		stopClimbing()
		return
	end
	local share = math.min(1, (getTickCount() - climb.startedAt) / climb.duration)
	local x, y, z
	if climb.isUp then
		if share < 0.85 then
			x, y, z = mix(climb.from, climb.edge, share / 0.85)
		else
			x, y, z = mix(climb.edge, climb.to, (share - 0.85) / 0.15)
		end
	elseif share < 0.15 then
		x, y, z = mix(climb.from, climb.edge, share / 0.15)
	else
		x, y, z = mix(climb.edge, climb.to, (share - 0.15) / 0.85)
	end
	setElementPosition(localPlayer, x, y, z, false)
	if share >= 1 then
		stopClimbing()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if climb then
		setElementCollisionsEnabled(localPlayer, true)
		setElementFrozen(localPlayer, false)
	end
end)

Prompt.addFinder(function(x, y, z)
	if climb then
		return nil
	end
	local best, bestDistance
	for _, ladder in ipairs(getElementsByType("fire-ladder", resourceRoot)) do
		local data = getElementData(ladder, "ladder")
		if data then
			local heading = data.heading
			local function try(point, text, action)
				local distance = getDistanceBetweenPoints3D(x, y, z, point[1], point[2], point[3])
				if distance <= 1.8 and (not bestDistance or distance < bestDistance) then
					best, bestDistance = { point[1], point[2], point[3], interior = data.interior, dimension = data.dimension, radius = 1.8, text = text, action = action }, distance
				end
			end
			try(data.foot, "Climb the ladder", function()
				startClimbing(data.foot, data.landing, heading)
			end)
			try(data.landing, "Climb down", function()
				startClimbing(data.landing, data.foot, heading)
			end)
			if LSES.isFirefighter(localPlayer) and not getElementData(localPlayer, "fire:ladder") then
				-- one step further away from the wall
				local angle = math.rad(heading)
				try({ data.foot[1] + math.sin(angle) * 1.5, data.foot[2] - math.cos(angle) * 1.5, data.foot[3] }, "Take the ladder down", function()
					triggerServerEvent("fire:ladder:take", resourceRoot, ladder)
				end)
			end
		end
	end
	return best
end)

-- SHOWING THEM

local function removeObject(list, key)
	if isElement(list[key]) then
		destroyElement(list[key])
	end
	list[key] = nil
end

setTimer(function()
	local model = getGearModel("ladder")
	if not model then
		return
	end
	for _, ladder in ipairs(getElementsByType("fire-ladder", resourceRoot)) do
		local data = getElementData(ladder, "ladder")
		if data and not objects[ladder] then
			local object = createObject(model, data.foot[1], data.foot[2], data.foot[3] - 1, data.tilt, 0, data.heading)
			if object then
				setElementInterior(object, data.interior)
				setElementDimension(object, data.dimension)
				setElementCollisionsEnabled(object, false)
				objects[ladder] = object
			end
		end
	end
	for ladder in pairs(objects) do
		if not isElement(ladder) then
			removeObject(objects, ladder)
		end
	end

	local x, y, z = getCameraMatrix()
	for _, player in ipairs(getElementsByType("player", root, true)) do
		local isShown = getElementData(player, "fire:ladder") and not getPedOccupiedVehicle(player) and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) <= VIEW_DISTANCE
		if isShown and not carried[player] then
			local object = createObject(model, 0, 0, -50)
			if object then
				setElementCollisionsEnabled(object, false)
				attachElements(object, player, 0.32, -LENGTH / 2, 0.45, -90, 0, 0) -- flat on the shoulder
				carried[player] = object
			end
		elseif not isShown and carried[player] then
			removeObject(carried, player)
		end
		if carried[player] then
			setElementInterior(carried[player], getElementInterior(player))
			setElementDimension(carried[player], getElementDimension(player))
		end
	end
end, 500, 0)

addEventHandler("onClientPlayerQuit", root, function()
	removeObject(carried, source)
end)

addEventHandler("onClientPlayerStreamOut", root, function()
	removeObject(carried, source)
end)
