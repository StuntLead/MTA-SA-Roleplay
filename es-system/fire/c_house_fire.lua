--[[
	Shows burning buildings: flames, light, smoke, black walls, sounds and a mark on the map. Also finds the walls a new
	fire can climb, and reports what the water and the fire extinguisher of the player hit. s_house_fire.lua decides the rest.
]]

local VIEW_DISTANCE = 160
local MAX_EFFECTS = 36
local MAX_LIGHTS = 3
local EFFECTS = { "fire", "fire_med", "fire_large" } -- for each level
local SOOT_DISTANCE, SOOT_SIZE = 70, 2.9
local SOOT_TIME = 10 * 60 * 1000 -- the walls stay black for a while
local WATER_RADIUS = 1.9
local EXTINGUISHER_REACH = 5

local screenWidth, screenHeight = guiGetScreenSize()
local fires = {} -- [id] = { spots = , interior = , dimension = , mark = , isTraining = , blip = , sound = , outAt = }
local soot
local smokeUntil, smokeStrength = 0, 0
local progress

local function isHere(fire)
	return fire.interior == getElementInterior(localPlayer) and fire.dimension == getElementDimension(localPlayer)
end

local function destroyThings(list)
	for key, element in pairs(list) do
		if isElement(element) then
			destroyElement(element)
		end
		list[key] = nil
	end
end

local function getCenter(fire)
	local x, y, z, count = 0, 0, 0, 0
	for _, spot in ipairs(fire.spots) do
		if spot.level > 0 then
			x, y, z, count = x + spot.x, y + spot.y, z + spot.z, count + 1
		end
	end
	if count > 0 then
		return x / count, y / count, z / count, count
	end
end

-- MAP

local function refreshBlips()
	local isFirefighter = LSES.isFirefighter(localPlayer)
	for _, fire in pairs(fires) do
		local isShown = isFirefighter and fire.mark and not fire.outAt and not fire.isTraining
		if isShown and not fire.blip then
			fire.blip = createBlip(fire.mark[1], fire.mark[2], fire.mark[3], 20)
		elseif not isShown and fire.blip then
			destroyElement(fire.blip)
			fire.blip = nil
		end
	end
end
setTimer(refreshBlips, 5000, 0)

-- WHAT THE SERVER TELLS

addEvent("fire:start", true)
addEventHandler("fire:start", resourceRoot, function(id, data)
	local fire = { spots = {}, interior = data.interior, dimension = data.dimension, mark = data.mark, isTraining = data.isTraining, effects = {}, lights = {}, smoke = {} }
	for index, spot in ipairs(data.spots) do
		fire.spots[index] = { x = spot[1], y = spot[2], z = spot[3], nx = spot[4], ny = spot[5], nz = spot[6], level = spot[7], soot = spot[7] > 0 and 0.4 or 0 }
	end
	fires[id] = fire
	refreshBlips()
end)

addEvent("fire:levels", true)
addEventHandler("fire:levels", resourceRoot, function(id, changes)
	local fire = fires[id]
	if fire then
		for position = 1, #changes, 2 do
			local spot = fire.spots[changes[position]]
			if spot then
				spot.level = changes[position + 1]
			end
		end
	end
end)

local function removeFire(id)
	local fire = fires[id]
	destroyThings(fire.effects)
	destroyThings(fire.lights)
	destroyThings(fire.smoke)
	for _, key in ipairs({ "sound", "blip" }) do
		if isElement(fire[key]) then
			destroyElement(fire[key])
		end
	end
	fires[id] = nil
end

addEvent("fire:out", true)
addEventHandler("fire:out", resourceRoot, function(id)
	local fire = fires[id]
	if fire then
		for _, spot in ipairs(fire.spots) do
			spot.level = 0
		end
		fire.outAt = getTickCount()
		refreshBlips()
		if fire.isTraining then
			removeFire(id)
		end
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	triggerServerEvent("fire:request", resourceRoot)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for id in pairs(fires) do
		removeFire(id)
	end
end)

-- FLAMES, LIGHT AND SMOKE

-- The spots that burn close to the camera, the closest first.
local function findVisibleSpots()
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local visible = {}
	for _, fire in pairs(fires) do
		if isHere(fire) then
			for index, spot in ipairs(fire.spots) do
				if spot.level > 0 then
					local distance = getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, spot.x, spot.y, spot.z)
					if distance <= VIEW_DISTANCE then
						table.insert(visible, { fire = fire, index = index, spot = spot, distance = distance })
					end
				end
			end
		end
	end
	table.sort(visible, function(a, b) return a.distance < b.distance end)
	return visible
end

local function updateEffects()
	local isShown = {} -- [spot] = true
	for number, item in ipairs(findVisibleSpots()) do
		if number > MAX_EFFECTS then
			break
		end
		local spot, effects = item.spot, item.fire.effects
		isShown[spot] = true
		if spot.shownLevel ~= spot.level or not isElement(effects[item.index]) then
			if isElement(effects[item.index]) then
				destroyElement(effects[item.index])
			end
			effects[item.index] = createEffect(EFFECTS[spot.level], spot.x + spot.nx * 0.25, spot.y + spot.ny * 0.25, spot.z + spot.nz * 0.1 - (spot.nz < 0.5 and 0.5 or 0), 0, 0, 0, VIEW_DISTANCE, false)
			spot.shownLevel = spot.level
		end
	end
	for _, fire in pairs(fires) do
		for index, effect in pairs(fire.effects) do
			if not isShown[fire.spots[index]] then
				if isElement(effect) then
					destroyElement(effect)
				end
				fire.effects[index] = nil
			end
		end
	end
end

-- Up to three lights at the hottest spots, and smoke above a fire outside.
local function updateSurroundings(fire)
	local burning = {}
	if isHere(fire) then
		for _, spot in ipairs(fire.spots) do
			if spot.level > 0 then
				table.insert(burning, spot)
			end
		end
	end

	table.sort(burning, function(a, b) return a.level > b.level end)
	for number = 1, MAX_LIGHTS do
		local spot = burning[1 + (number - 1) * math.ceil(#burning / MAX_LIGHTS)]
		local light = fire.lights[number]
		if spot then
			if not isElement(light) then
				light = createLight(0, spot.x, spot.y, spot.z, 10, 255, 130, 40)
				fire.lights[number] = light
			end
			if light then
				setElementPosition(light, spot.x + spot.nx, spot.y + spot.ny, spot.z + spot.nz)
				setLightRadius(light, 6 + spot.level * 3 + math.random())
			end
		elseif isElement(light) then
			destroyElement(light)
			fire.lights[number] = nil
		end
	end

	table.sort(burning, function(a, b) return a.z > b.z end)
	for number = 1, 2 do
		local spot = fire.interior == 0 and #burning >= number * 6 and burning[number * 2 - 1]
		if spot and not isElement(fire.smoke[number]) then
			fire.smoke[number] = createEffect("riot_smoke", spot.x + spot.nx * 0.5, spot.y + spot.ny * 0.5, spot.z + 1, 0, 0, 0, 300, false)
		elseif not spot and isElement(fire.smoke[number]) then
			destroyElement(fire.smoke[number])
			fire.smoke[number] = nil
		end
	end

	local x, y, z, count = getCenter(fire)
	if x and isHere(fire) then
		if not isElement(fire.sound) then
			fire.sound = playSound3D("sounds/house_fire.wav", x, y, z, true)
			if fire.sound then
				setElementInterior(fire.sound, fire.interior)
				setElementDimension(fire.sound, fire.dimension)
				setSoundMinDistance(fire.sound, 8)
				setSoundMaxDistance(fire.sound, 90)
			end
		end
		if fire.sound then
			setElementPosition(fire.sound, x, y, z)
			setSoundVolume(fire.sound, math.min(1, 0.3 + count / 25))
		end
	elseif isElement(fire.sound) then
		destroyElement(fire.sound)
		fire.sound = nil
	end
end

setTimer(function()
	if not next(fires) then
		return
	end
	updateEffects()
	for id, fire in pairs(fires) do
		if fire.outAt and getTickCount() - fire.outAt > SOOT_TIME then
			removeFire(id)
		else
			updateSurroundings(fire)
			for _, spot in ipairs(fire.spots) do
				if spot.level > 0 then
					spot.soot = math.min(1, spot.soot + 0.02 * spot.level)
				end
			end
		end
	end
end, 500, 0)

-- BLACK WALLS

local function drawSoot()
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	for _, fire in pairs(fires) do
		if isHere(fire) then
			for _, spot in ipairs(fire.spots) do
				if spot.soot > 0 and getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, spot.x, spot.y, spot.z) <= SOOT_DISTANCE then
					if not soot then
						soot = dxCreateTexture("buildings/images/soot.png", "dxt5", true, "clamp")
						if not soot then
							return
						end
					end
					local x, y, z = spot.x + spot.nx * 0.05, spot.y + spot.ny * 0.05, spot.z + spot.nz * 0.05
					local half = SOOT_SIZE / 2
					-- up along a wall, and to the north on a floor or a ceiling
					local upX, upY, upZ = 0, 0, half
					if math.abs(spot.nz) > 0.7 then
						upY, upZ = half, 0
					end
					dxDrawMaterialLine3D(x + upX, y + upY, z + upZ, x - upX, y - upY, z - upZ, soot, SOOT_SIZE, tocolor(255, 255, 255, 235 * spot.soot), x + spot.nx, y + spot.ny, z + spot.nz)
				end
			end
		end
	end
end

-- SMOKE IN THE LUNGS

addEvent("fire:smoke", true)
addEventHandler("fire:smoke", resourceRoot, function(strength)
	if getTickCount() > smokeUntil - 1500 and math.random(2) == 1 then
		local x, y, z = getElementPosition(localPlayer)
		local sound = playSound3D("sounds/cough.wav", x, y, z)
		if sound then
			setElementInterior(sound, getElementInterior(localPlayer))
			setElementDimension(sound, getElementDimension(localPlayer))
			setSoundVolume(sound, 0.6)
		end
	end
	smokeUntil, smokeStrength = getTickCount() + 3000, strength
end)

addEvent("fire:progress", true)
addEventHandler("fire:progress", resourceRoot, function(burning, total)
	progress = { burning = burning, total = total, shownUntil = getTickCount() + 1500 }
end)

addEventHandler("onClientRender", root, function()
	if next(fires) then
		drawSoot()
	end
	local now = getTickCount()
	if now < smokeUntil then
		local fade = math.min(1, (smokeUntil - now) / 1000)
		dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(30, 28, 26, (70 + 110 * smokeStrength) * fade))
	end
	if progress then
		if now > progress.shownUntil then
			progress = nil
			return
		end
		local width, x, y = 300, (screenWidth - 300) / 2, screenHeight * 0.82
		local text = progress.burning == 0 and "The fire is out" or progress.burning == 1 and "One spot still burns" or progress.burning .. " spots burn"
		dxDrawRectangle(x, y, width, 48, tocolor(12, 18, 24, 190))
		dxDrawText(text, x, y + 5, x + width, y + 27, tocolor(255, 170, 60), 1, "default-bold", "center", "center")
		dxDrawRectangle(x + 12, y + 32, width - 24, 6, tocolor(80, 80, 80, 180))
		dxDrawRectangle(x + 12, y + 32, (width - 24) * (1 - progress.burning / progress.total), 6, tocolor(70, 160, 255))
	end
end)

-- WATER

-- points: where the water goes. Tells the server which spots and vehicles it hits.
function reportWater(points)
	local hits = {}
	for id, fire in pairs(fires) do
		if not fire.outAt and isHere(fire) then
			local wet = {}
			for index, spot in ipairs(fire.spots) do
				for _, point in ipairs(points) do
					if getDistanceBetweenPoints3D(point[1], point[2], point[3], spot.x, spot.y, spot.z) <= WATER_RADIUS then
						table.insert(wet, index)
						break
					end
				end
			end
			if #wet > 0 then
				table.insert(hits, { id, wet })
			end
		end
	end

	local vehicles = {}
	local last = points[#points]
	if last and not getPedOccupiedVehicle(localPlayer) then
		for _, vehicle in ipairs(getElementsWithinRange(last[1], last[2], last[3], 5, "vehicle", getElementInterior(localPlayer), getElementDimension(localPlayer))) do
			if getElementData(vehicle, "vehicle:burning") then
				table.insert(vehicles, vehicle)
			end
		end
	end
	if #hits > 0 or #vehicles > 0 then
		triggerServerEvent("fire:water", resourceRoot, hits, vehicles)
	end
end

local function getExtinguisherPoints()
	if getPedWeapon(localPlayer) ~= FireGear.EXTINGUISHER or not getPedControlState(localPlayer, "fire") or isPedDead(localPlayer) then
		return nil
	end
	local x, y, z = getPedBonePosition(localPlayer, 25)
	local angle = math.rad(getPedRotation(localPlayer))
	local points = {}
	for distance = 1, EXTINGUISHER_REACH do
		table.insert(points, { x - math.sin(angle) * distance, y + math.cos(angle) * distance, z })
	end
	return points
end

setTimer(function()
	local points = getExtinguisherPoints()
	if points then
		reportWater(points)
	elseif next(fires) and getPedOccupiedVehicle(localPlayer) then
		local station = getResourceFromName("LSFD")
		if station and getResourceState(station) == "running" then
			points = exports.LSFD:getWaterPoints()
			if points then
				reportWater(points)
			end
		end
	end
end, 500, 0)

-- WHERE A NEW FIRE CAN BURN

local LIMITS = { small = { 14, 7 }, medium = { 32, 13 }, large = { 60, 24 } } -- spots, and metres around the start
local STEP = 2.2
local LOOK_DISTANCE = 80
local FLOOR_HEIGHT = 2.2 -- floors lower than this outside are the street, not a roof

local function look(x, y, z, toX, toY, toZ)
	local isHit, hitX, hitY, hitZ, _, nx, ny, nz = processLineOfSight(x, y, z, toX, toY, toZ, true, false, false, true, false)
	if not isHit then
		return nil
	end
	if nx * (toX - x) + ny * (toY - y) + nz * (toZ - z) > 0 then -- seen from behind
		nx, ny, nz = -nx, -ny, -nz
	end
	return { hitX, hitY, hitZ, nx, ny, nz }
end

-- Two directions along the surface of a spot.
local function getDirections(spot)
	local nx, ny, nz = spot[4], spot[5], spot[6]
	local ax, ay, az = -ny, nx, 0
	local length = math.sqrt(ax * ax + ay * ay)
	if length < 0.1 then
		ax, ay, length = 1, 0, 1
	end
	ax, ay = ax / length, ay / length
	return ax, ay, az, ny * az - nz * ay, nz * ax - nx * az, nx * ay - ny * ax
end

-- The surface goes on there, or around a corner.
local function goOn(spot, dx, dy, dz)
	local x, y, z, nx, ny, nz = unpack(spot)
	local fromX, fromY, fromZ = x + nx * 0.7, y + ny * 0.7, z + nz * 0.7
	local toX, toY, toZ = fromX + dx * STEP, fromY + dy * STEP, fromZ + dz * STEP
	local found = look(fromX, fromY, fromZ, toX, toY, toZ)
		or look(toX, toY, toZ, toX - nx * 1.9, toY - ny * 1.9, toZ - nz * 1.9)
	if not found then
		local behindX, behindY, behindZ = toX - nx * 1.6, toY - ny * 1.6, toZ - nz * 1.6
		found = look(behindX, behindY, behindZ, behindX - dx * (STEP + 0.3), behindY - dy * (STEP + 0.3), behindZ - dz * (STEP + 0.3))
	end
	return found
end

function findSpots(start, count, reach, isAllowed)
	local spots = { start }
	local position = 1
	while spots[position] and #spots < count do
		local spot = spots[position]
		position = position + 1
		local ax, ay, az, bx, by, bz = getDirections(spot)
		local turn = math.random() * math.pi / 4
		for step = 0, 7 do
			local angle = turn + step * math.pi / 4
			local cos, sin = math.cos(angle), math.sin(angle)
			local found = goOn(spot, ax * cos + bx * sin, ay * cos + by * sin, az * cos + bz * sin)
			if found and #spots < count and isAllowed(found) and getDistanceBetweenPoints3D(start[1], start[2], start[3], found[1], found[2], found[3]) <= reach then
				local isFree = true
				for _, other in ipairs(spots) do
					if getDistanceBetweenPoints3D(other[1], other[2], other[3], found[1], found[2], found[3]) < STEP * 0.72 then
						isFree = false
						break
					end
				end
				if isFree then
					table.insert(spots, found)
				end
			end
		end
	end
	for _, spot in ipairs(spots) do
		for index = 1, 6 do
			spot[index] = math.floor(spot[index] * 100 + 0.5) / 100
		end
	end
	return spots
end

addEvent("fire:scan", true)
addEventHandler("fire:scan", resourceRoot, function(size)
	local cameraX, cameraY, cameraZ, lookX, lookY, lookZ = getCameraMatrix()
	local length = getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, lookX, lookY, lookZ)
	local share = LOOK_DISTANCE / length
	local start = look(cameraX, cameraY, cameraZ, cameraX + (lookX - cameraX) * share, cameraY + (lookY - cameraY) * share, cameraZ + (lookZ - cameraZ) * share)
	local _, _, playerZ = getElementPosition(localPlayer)
	local isOutside = getElementInterior(localPlayer) == 0
	local function isAllowed(spot)
		return not isOutside or spot[6] < 0.7 or spot[3] > playerZ + FLOOR_HEIGHT
	end

	local spots = {}
	if start and isAllowed(start) then
		spots = findSpots(start, LIMITS[size][1], LIMITS[size][2], isAllowed)
	end
	triggerServerEvent("fire:scanned", resourceRoot, spots)
end)

-- Whether a building burns around a door, or behind it.
function isFireNear(entrance, property, distance)
	for _, fire in pairs(fires) do
		if not fire.outAt and not fire.isTraining then
			if fire.dimension ~= 0 and fire.dimension == property then
				return true
			end
			if fire.interior == entrance.int and fire.dimension == entrance.dim then
				for _, spot in ipairs(fire.spots) do
					if getDistanceBetweenPoints3D(entrance.x, entrance.y, entrance.z, spot.x, spot.y, spot.z) <= distance then
						return true
					end
				end
			end
		end
	end
	return false
end
