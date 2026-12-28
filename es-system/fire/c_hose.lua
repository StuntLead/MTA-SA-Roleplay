--[[
	The fire hose on foot. Shows the hoses, nozzles and the water of everybody. The player's own game also aims: the water
	goes where the small circle on the screen is.
]]

local WATER_SPEED, GRAVITY = 22, 10 -- metres per second
local WATER_TIME, WATER_STEP = 3, 0.1
local VIEW_DISTANCE = 130
local AIM_X, AIM_Y = 0.5, 0.4 -- the place on the screen that the player aims at
local AIM_DISTANCE = 45
local PITCH_INTERVAL = 250
local DROPS = 16
local BLOCKED_CONTROLS = { "fire", "aim_weapon", "next_weapon", "previous_weapon", "action", "jump" }
local HOSE_COLOR = tocolor(178, 142, 82)

local screenWidth, screenHeight = guiGetScreenSize()
local mist
local nozzles = {} -- [player] = object
local sounds = {}
local blocked -- the controls that this script switched off
local isSpraying = false
local ownPitch, sentPitch, sentAt = 0, nil, 0

local function hasHose(player)
	return type(getElementData(player, "fire:hose")) == "table"
end

-- HOLDING IT

local function setHolding(isHolding)
	if isHolding and not blocked then
		blocked = {}
		for _, control in ipairs(BLOCKED_CONTROLS) do
			if isControlEnabled(control) then
				toggleControl(control, false)
				table.insert(blocked, control)
			end
		end
		setPedWeaponSlot(localPlayer, 0)
	elseif not isHolding and blocked then
		for _, control in ipairs(blocked) do
			toggleControl(control, true)
		end
		blocked = nil
		isSpraying = false
	end
end

addEventHandler("onClientElementDataChange", localPlayer, function(key)
	if key == "fire:hose" then
		setHolding(hasHose(localPlayer))
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	setHolding(false)
end)

bindKey("backspace", "down", function()
	if hasHose(localPlayer) and not isChatBoxInputActive() and not isCursorShowing() and not guiGetInputEnabled() then
		triggerServerEvent("fire:drop", resourceRoot)
	end
end)

-- THE WATER

local function getNozzlePosition(player)
	local x, y, z = getPedBonePosition(player, 25)
	if not x then
		x, y, z = getElementPosition(player)
	end
	return x, y, z
end

local function getPitch(player)
	if player == localPlayer then
		return ownPitch
	end
	return tonumber(getElementData(player, "fire:pitch")) or 0.15
end

-- The points on the way of the water until it hits something, and whether it does.
function getHoseWater(player)
	local yaw, pitch = math.rad(getPedRotation(player)), getPitch(player)
	local dx, dy, dz = -math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)
	local x, y, z = getNozzlePosition(player)
	x, y, z = x + dx * 0.35, y + dy * 0.35, z + dz * 0.35
	local points = { { x, y, z } }
	for time = WATER_STEP, WATER_TIME, WATER_STEP do
		local nextX, nextY = x + dx * WATER_SPEED * time, y + dy * WATER_SPEED * time
		local nextZ = z + dz * WATER_SPEED * time - GRAVITY / 2 * time * time
		local last = points[#points]
		local isHit, hitX, hitY, hitZ = processLineOfSight(last[1], last[2], last[3], nextX, nextY, nextZ, true, true, false, true, false, false, false, false, player)
		if isHit then
			table.insert(points, { hitX, hitY, hitZ })
			return points, true
		end
		table.insert(points, { nextX, nextY, nextZ })
	end
	return points, false
end

-- How steep the water has to leave the nozzle to fall on a point.
local function findPitch(distance, height)
	local speed = WATER_SPEED * WATER_SPEED
	local root = speed * speed - GRAVITY * (GRAVITY * distance * distance + 2 * height * speed)
	if root < 0 or distance < 0.5 then
		return height > 0 and math.rad(50) or math.rad(height < -0.5 and -50 or 40)
	end
	return math.atan((speed - math.sqrt(root)) / (GRAVITY * distance))
end

local function aim()
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local toX, toY, toZ = getWorldFromScreenPosition(screenWidth * AIM_X, screenHeight * AIM_Y, AIM_DISTANCE)
	local isHit, hitX, hitY, hitZ = processLineOfSight(cameraX, cameraY, cameraZ, toX, toY, toZ, true, true, false, true, false, false, false, false, localPlayer)
	if isHit then
		toX, toY, toZ = hitX, hitY, hitZ
	end
	local x, y, z = getNozzlePosition(localPlayer)
	local yaw = math.deg(math.atan2(-(toX - x), toY - y))
	setPedRotation(localPlayer, yaw)
	ownPitch = math.max(math.rad(-50), math.min(math.rad(65), findPitch(getDistanceBetweenPoints2D(x, y, toX, toY), toZ - z)))

	local now = getTickCount()
	if now - sentAt >= PITCH_INTERVAL and (not sentPitch or math.abs(sentPitch - ownPitch) > 0.04) then
		sentAt, sentPitch = now, ownPitch
		setElementData(localPlayer, "fire:pitch", math.floor(ownPitch * 100) / 100)
	end
end

local function updateOwnHose()
	local wantsWater = getKeyState("mouse1") and not isCursorShowing() and not isPedDead(localPlayer) and not getPedOccupiedVehicle(localPlayer)
		and not isMTAWindowActive()
	if wantsWater ~= isSpraying then
		isSpraying = wantsWater
		triggerServerEvent("fire:spray", resourceRoot, isSpraying)
	end
	if isSpraying then
		aim()
	end
	local x, y = screenWidth * AIM_X, screenHeight * AIM_Y
	dxDrawCircle(x, y, 7, 0, 360, tocolor(255, 255, 255, 70), tocolor(120, 200, 255, 160), 20)
end

setTimer(function()
	if isSpraying and hasHose(localPlayer) then
		local points = getHoseWater(localPlayer)
		reportWater(points)
		local last = points[#points]
		extinguishFire(last[1], last[2], last[3], 2.5) -- the small fires of the game itself
	end
end, 500, 0)

-- DRAWING

local function drawWater(player)
	local points, isHit = getHoseWater(player)
	local now = getTickCount() / 1000
	local count = #points - 1
	for index = 1, count do
		local from, to = points[index], points[index + 1]
		local share = index / 30
		dxDrawLine3D(from[1], from[2], from[3], to[1], to[2], to[3], tocolor(205, 228, 245, 200 * (1 - share * 0.75)), 5 + index * 0.9)
		dxDrawLine3D(from[1], from[2], from[3], to[1], to[2], to[3], tocolor(255, 255, 255, 170 * (1 - share)), 2.5 + index * 0.3)
	end
	if not mist then
		return
	end
	-- Clouds of drops that fly along the way of the water.
	for drop = 1, DROPS do
		local way = ((drop / DROPS + now * 1.6) % 1) * count
		local index = math.floor(way)
		local from, to = points[index + 1], points[index + 2]
		if from and to then
			local size = 0.1 + way * 0.035
			local shift = math.sin(drop * 12.9) * size * 0.4
			dxDrawMaterialLine3D(from[1] + shift, from[2] - shift, from[3] + shift, to[1] + shift, to[2] - shift, to[3] + shift, mist, size * 2, tocolor(235, 245, 255, 150))
		end
	end
	if isHit then
		local last = points[#points]
		for drop = 1, 5 do
			local age = (now * 2.4 + drop / 5) % 1
			local angle, distance = drop * 2.4 + math.floor(now * 2.4 + drop / 5) * 1.7, age * 0.8
			local x, y, z = last[1] + math.cos(angle) * distance, last[2] + math.sin(angle) * distance, last[3] + 0.15 + age * 0.5 - age * age * 0.5
			local size = 0.35 + age * 0.7
			dxDrawMaterialLine3D(x, y, z + size, x, y, z - size, mist, size * 2, tocolor(235, 245, 255, 170 * (1 - age)))
		end
	end
end

-- The hose lies on the ground between the truck and the player.
local function drawHose(player, source)
	local fromX, fromY, fromZ = source.x, source.y, source.z
	if isElement(source.truck) then
		fromX, fromY, fromZ = FireGear.getHosePlace(source.truck)
	end
	if not fromX then
		return
	end
	local toX, toY, toZ = getNozzlePosition(player)
	local distance = getDistanceBetweenPoints3D(fromX, fromY, fromZ, toX, toY, toZ)
	local parts = math.max(4, math.min(24, math.ceil(distance / 1.5)))
	local sideX, sideY = -(toY - fromY) / math.max(0.1, distance), (toX - fromX) / math.max(0.1, distance)
	local lastX, lastY, lastZ = fromX, fromY, fromZ
	local _, _, playerZ = getElementPosition(player)
	for part = 1, parts do
		local share = part / parts
		local bend = math.sin(share * math.pi * 3) * math.min(0.8, distance * 0.05) * math.sin(share * math.pi)
		local x, y = fromX + (toX - fromX) * share + sideX * bend, fromY + (toY - fromY) * share + sideY * bend
		local z = fromZ + (toZ - fromZ) * share
		-- down to the ground after the start, and up to the hand at the end
		local down = math.min(1, share * distance / 1.2, (1 - share) * distance / 1.2)
		local ground = getGroundPosition(x, y, math.max(z, playerZ) + 0.3)
		if ground ~= 0 and ground < z then
			z = z + (ground + 0.06 - z) * down
		end
		dxDrawLine3D(lastX, lastY, lastZ, x, y, z, HOSE_COLOR, 7)
		lastX, lastY, lastZ = x, y, z
	end
end

local function removeNozzle(player)
	if isElement(nozzles[player]) then
		destroyElement(nozzles[player])
	end
	nozzles[player] = nil
end

local function updateNozzle(player, isWet)
	if not nozzles[player] then
		local model = getGearModel("hose_nozzle")
		nozzles[player] = model and createObject(model, 0, 0, 0)
		if not nozzles[player] then
			return
		end
		setElementCollisionsEnabled(nozzles[player], false)
	end
	local x, y, z = getNozzlePosition(player)
	setElementPosition(nozzles[player], x, y, z)
	setElementRotation(nozzles[player], isWet and math.deg(getPitch(player)) or -35, 0, getPedRotation(player))
	setElementInterior(nozzles[player], getElementInterior(player))
	setElementDimension(nozzles[player], getElementDimension(player))
end

local function updateSound(player, isWet)
	if isWet and not isElement(sounds[player]) then
		local x, y, z = getElementPosition(player)
		sounds[player] = playSound3D("sounds/hose.wav", x, y, z, true) or nil
		if sounds[player] then
			attachElements(sounds[player], player)
			setSoundMaxDistance(sounds[player], 45)
			setSoundVolume(sounds[player], 0.5)
		end
	elseif not isWet and sounds[player] then
		if isElement(sounds[player]) then
			destroyElement(sounds[player])
		end
		sounds[player] = nil
	end
end

local holders = {} -- the players with a hose close by

setTimer(function()
	holders = {}
	local x, y, z = getCameraMatrix()
	for _, player in ipairs(getElementsByType("player", root, true)) do
		if hasHose(player) and getElementDimension(player) == getElementDimension(localPlayer)
			and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) <= VIEW_DISTANCE then
			table.insert(holders, player)
			holders[player] = true
		end
	end
	for player in pairs(nozzles) do
		if not holders[player] then
			removeNozzle(player)
		end
	end
	for player in pairs(sounds) do
		if not holders[player] then
			updateSound(player, false)
		end
	end
	if holders[1] and not mist then
		mist = dxCreateTexture("buildings/images/mist.png", "dxt5", true, "clamp")
	end
end, 500, 0)

addEventHandler("onClientPreRender", root, function()
	for _, player in ipairs(holders) do
		if isElement(player) and hasHose(player) then
			local isWet = getElementData(player, "fire:spray") == true
			updateNozzle(player, isWet)
			updateSound(player, isWet)
			drawHose(player, getElementData(player, "fire:hose"))
			if isWet then
				drawWater(player)
			end
		end
	end
end)

addEventHandler("onClientRender", root, function()
	if blocked then
		updateOwnHose()
	end
end)
