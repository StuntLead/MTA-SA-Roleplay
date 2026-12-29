--[[
	The drones as everyone sees them: the model with its rotors, lights and sound, moving smoothly between the places that
	the server sends. The one of the player themselves is moved by c_drone_pilot.lua.
]]

local FOLDER = "drone/"
local BASE_MODEL = 3458 -- a fixed object, the same as for the riot barricade
local VIEW_DISTANCE = 300

local MOTORS = { { 0.30, 0.27 }, { -0.30, 0.27 }, { -0.30, -0.27 }, { 0.30, -0.27 } }
local ROTOR_HEIGHT = 0.062
local ROTOR_SPEED = 1900 -- degrees per second
local FOLLOW = 7 -- how fast it goes to the place that the server sent, per second
local MAX_TILT = 22

local LIGHT_DISTANCE = 90
local SOUND_DISTANCE = 75
local VOLUME, VIEW_VOLUME = 0.7, 0.12

local HIT_DISTANCE, SHOTGUN_HIT_DISTANCE = 0.55, 1.1 -- metres between a bullet and the middle of the drone
local WEAPONS = { [22] = true, [23] = true, [24] = true, [25] = true, [26] = true, [27] = true, [28] = true, [29] = true, [30] = true,
	[31] = true, [32] = true, [33] = true, [34] = true, [38] = true }
local SHOTGUNS = { [25] = true, [26] = true, [27] = true }

local models = {} -- body, rotor
local drones = {} -- [element] = see create
local ownDrone = nil -- its element, when c_drone_pilot.lua moves it
local viewedDrone = nil -- the camera of this one is on the screen

local function loadModels()
	local textures = engineLoadTXD(FOLDER .. "drone.txd")
	for name, file in pairs({ body = "drone.dff", rotor = "rotor.dff" }) do
		local model = engineRequestModel("object", BASE_MODEL)
		if not model then
			return
		end
		engineImportTXD(textures, model)
		engineReplaceModel(engineLoadDFF(FOLDER .. file), model, true)
		engineSetModelLODDistance(model, VIEW_DISTANCE)
		models[name] = model
	end
end

-- For the one that stands on the roof of the command truck
function Drones.getModels()
	return models.body, models.rotor, MOTORS, ROTOR_HEIGHT
end

-- THE PARTS

local function createPart(model, drone)
	local object = createObject(model, drone.x, drone.y, drone.z)
	setElementCollisionsEnabled(object, false)
	return object
end

local function create(x, y, z, heading, pitch, isLightOn)
	local drone = {
		x = x, y = y, z = z, heading = heading, pitch = pitch, -- where it is shown
		toX = x, toY = y, toZ = z, toHeading = heading, toPitch = pitch, -- where it goes to
		speedX = 0, speedY = 0, spin = 0, isLightOn = isLightOn, rotors = {}, lamps = {},
	}
	if models.body and models.rotor then
		drone.body = createPart(models.body, drone)
		for i, motor in ipairs(MOTORS) do
			drone.rotors[i] = createPart(models.rotor, drone)
			attachElements(drone.rotors[i], drone.body, motor[1], motor[2], ROTOR_HEIGHT)
		end
		for i, offset in ipairs({ -0.034, 0.034 }) do
			drone.lamps[i] = createMarker(x, y, z, "corona", 0.16, i == 1 and 255 or 0, 20, i == 1 and 0 or 255, 0)
			attachElements(drone.lamps[i], drone.body, offset, -0.17, 0.09)
		end
	end
	drone.sound = playSound3D(FOLDER .. "drone.wav", x, y, z, true)
	if drone.sound then
		setSoundMinDistance(drone.sound, 5)
		setSoundMaxDistance(drone.sound, SOUND_DISTANCE)
		setSoundVolume(drone.sound, VOLUME)
	end
	return drone
end

local function destroy(element)
	if isElement(element) then
		destroyElement(element)
	end
end

local function removeLight(drone)
	destroy(drone.beam)
	destroy(drone.spot)
	drone.beam, drone.spot = nil, nil
end

local function remove(element)
	local drone = drones[element]
	if not drone then
		return
	end
	drones[element] = nil
	for _, rotor in ipairs(drone.rotors) do
		destroy(rotor)
	end
	for _, lamp in ipairs(drone.lamps) do
		destroy(lamp)
	end
	destroy(drone.body)
	destroy(drone.sound)
	removeLight(drone)
end

-- THE SEARCHLIGHT

local function updateLight(drone)
	if not drone.isLightOn or drone.isBroken then
		return removeLight(drone)
	end
	local frontX, frontY, frontZ = Drones.getFront(drone.heading, drone.pitch)
	local x, y, z = drone.x, drone.y, drone.z - 0.1
	local endX, endY, endZ = x + frontX * LIGHT_DISTANCE, y + frontY * LIGHT_DISTANCE, z + frontZ * LIGHT_DISTANCE
	local isHit, hitX, hitY, hitZ = processLineOfSight(x + frontX * 0.5, y + frontY * 0.5, z + frontZ * 0.5, endX, endY, endZ, true, true, true, true, false)
	if isHit then
		endX, endY, endZ = hitX, hitY, hitZ
	end
	local distance = getDistanceBetweenPoints3D(x, y, z, endX, endY, endZ)
	local radius = 0.4 + distance * 0.1

	if not drone.beam then
		drone.beam = createSearchLight(x, y, z, endX, endY, endZ, 0.05, radius, true)
		drone.spot = createLight(0, endX, endY, endZ, radius * 2.2, 255, 250, 230)
		return
	end
	setSearchLightStartPosition(drone.beam, x, y, z)
	setSearchLightEndPosition(drone.beam, endX, endY, endZ)
	setSearchLightEndRadius(drone.beam, radius)
	-- a little in front of what it hits, or the light would be inside the wall
	setElementPosition(drone.spot, endX - frontX * 0.5, endY - frontY * 0.5, endZ - frontZ * 0.5 + 0.3)
	setLightRadius(drone.spot, isHit and radius * 2.2 or 0.1)
end

-- MOVING

local function getAngle(from, to, part)
	return (from + ((to - from + 180) % 360 - 180) * part) % 360
end

local function limitTilt(value)
	return math.max(-MAX_TILT, math.min(MAX_TILT, value))
end

local function updateParts(drone, seconds, isHidden)
	-- It leans to where it flies.
	local heading = math.rad(drone.heading)
	local forward = -drone.speedX * math.sin(heading) + drone.speedY * math.cos(heading)
	local right = drone.speedX * math.cos(heading) + drone.speedY * math.sin(heading)
	setElementPosition(drone.body, drone.x, drone.y, drone.z)
	setElementRotation(drone.body, limitTilt(-forward * 1.4), limitTilt(right * 1.4), drone.heading)

	drone.spin = (drone.spin + ROTOR_SPEED * seconds) % 360
	for i, rotor in ipairs(drone.rotors) do
		local motor = MOTORS[i]
		setElementAttachedOffsets(rotor, motor[1], motor[2], ROTOR_HEIGHT, 0, 0, i % 2 == 0 and drone.spin or -drone.spin)
	end
	if drone.isHidden ~= isHidden then
		drone.isHidden = isHidden
		setElementAlpha(drone.body, isHidden and 0 or 255)
		for _, rotor in ipairs(drone.rotors) do
			setElementAlpha(rotor, isHidden and 0 or 255)
		end
		if drone.sound then
			setSoundVolume(drone.sound, isHidden and VIEW_VOLUME or VOLUME)
		end
	end
	local blink = getTickCount() % 700
	for i, lamp in ipairs(drone.lamps) do
		local isOn = not isHidden and (i == 1 and blink < 120 or i == 2 and blink >= 350 and blink < 470)
		setMarkerColor(lamp, i == 1 and 255 or 0, 20, i == 1 and 0 or 255, isOn and 200 or 0)
	end
end

-- Falls down and stays where it hits the ground
local function updateBroken(drone, seconds)
	if drone.isOnGround or not drone.body then
		return
	end
	drone.fall = drone.fall + 9.8 * seconds
	drone.x, drone.y = drone.x + drone.speedX * seconds, drone.y + drone.speedY * seconds
	local nextZ = drone.z - drone.fall * seconds
	local isHit, _, _, groundZ = processLineOfSight(drone.x, drone.y, drone.z, drone.x, drone.y, nextZ - 0.2, true, true, false, true, false)
	local water = getWaterLevel(drone.x, drone.y, drone.z)
	if water and nextZ < water - 1 then
		drone.isOnGround = true
		setElementAlpha(drone.body, 0)
		for _, rotor in ipairs(drone.rotors) do
			setElementAlpha(rotor, 0)
		end
		return
	elseif isHit or drone.fall > 60 then
		drone.isOnGround = true
		drone.z = isHit and groundZ + 0.12 or nextZ
		setElementRotation(drone.body, 168, 14, drone.heading)
		fxAddSparks(drone.x, drone.y, drone.z, 0, 0, 1, 1.5, 12)
	else
		drone.z = nextZ
		drone.tumble = drone.tumble + 420 * seconds
		setElementRotation(drone.body, drone.tumble % 360, drone.tumble * 0.4 % 360, drone.heading)
	end
	setElementPosition(drone.body, drone.x, drone.y, drone.z)
end

local lastTick = 0
local isUpdating = false

local function update()
	local now = getTickCount()
	local seconds = math.min(0.25, (now - lastTick) / 1000)
	lastTick = now
	local gone = {}
	for element, drone in pairs(drones) do
		if not isElement(element) then
			gone[#gone + 1] = element
		elseif drone.isBroken then
			updateBroken(drone, seconds)
		else
			if element ~= ownDrone and seconds > 0 then
				local part = 1 - math.exp(-FOLLOW * seconds)
				local x, y, z = drone.x, drone.y, drone.z
				drone.x, drone.y, drone.z = x + (drone.toX - x) * part, y + (drone.toY - y) * part, z + (drone.toZ - z) * part
				drone.speedX, drone.speedY = (drone.x - x) / seconds, (drone.y - y) / seconds
				drone.heading = getAngle(drone.heading, drone.toHeading, part)
				drone.pitch = drone.pitch + (drone.toPitch - drone.pitch) * part
			end
			if drone.sound then
				setElementPosition(drone.sound, drone.x, drone.y, drone.z)
				setSoundSpeed(drone.sound, 1 + math.min(0.35, math.sqrt(drone.speedX ^ 2 + drone.speedY ^ 2) * 0.014))
			end
			if drone.body then
				updateParts(drone, seconds, element == viewedDrone)
			end
			updateLight(drone)
		end
	end
	for _, element in ipairs(gone) do
		remove(element)
	end
	if not next(drones) then
		isUpdating = false
		removeEventHandler("onClientPreRender", root, update)
	end
end

-- FOR THE OTHER SCRIPTS

-- Where a drone is on the screen now, or nil if this client doesn't know it
function Drones.getShown(element)
	local drone = drones[element]
	if drone and not drone.isBroken then
		return drone.x, drone.y, drone.z, drone.heading, drone.pitch
	end
end

-- The camera of this drone is on the screen, so its own model must not be in the way. nil for none.
function Drones.lookFrom(element)
	viewedDrone = element
end

-- The pilot's own drone doesn't wait for the server. nil gives it back.
function Drones.setOwn(element)
	ownDrone = element
end

function Drones.placeOwn(x, y, z, heading, pitch, speedX, speedY)
	local drone = ownDrone and drones[ownDrone]
	if drone then
		drone.x, drone.y, drone.z, drone.heading, drone.pitch = x, y, z, heading, pitch
		drone.toX, drone.toY, drone.toZ, drone.toHeading, drone.toPitch = x, y, z, heading, pitch
		drone.speedX, drone.speedY = speedX, speedY
	end
end

-- FROM THE SERVER

addEvent("drones:add", true)
addEventHandler("drones:add", resourceRoot, function(element, x, y, z, heading, pitch, isLightOn)
	if not isElement(element) then
		return
	end
	remove(element)
	if not isUpdating then
		isUpdating = true
		lastTick = getTickCount()
		addEventHandler("onClientPreRender", root, update)
	end
	drones[element] = create(x, y, z, heading, pitch, isLightOn)
end)

addEvent("drones:move", true)
addEventHandler("drones:move", resourceRoot, function(element, x, y, z, heading, pitch)
	local drone = drones[element]
	if drone and element ~= ownDrone then
		drone.toX, drone.toY, drone.toZ, drone.toHeading, drone.toPitch = x, y, z, heading, pitch
	end
end)

addEvent("drones:light", true)
addEventHandler("drones:light", resourceRoot, function(element, isOn)
	if drones[element] then
		drones[element].isLightOn = isOn
	end
end)

addEvent("drones:remove", true)
addEventHandler("drones:remove", resourceRoot, remove)

addEvent("drones:damaged", true)
addEventHandler("drones:damaged", resourceRoot, function(element)
	local drone = drones[element]
	if drone then
		fxAddSparks(drone.x, drone.y, drone.z, 0, 0, 1, 1, 8)
	end
end)

addEvent("drones:broken", true)
addEventHandler("drones:broken", resourceRoot, function(element)
	local drone = drones[element]
	if not drone or drone.isBroken then
		return
	end
	drone.isBroken, drone.fall, drone.tumble = true, 0, 0
	destroy(drone.sound)
	drone.sound = nil
	removeLight(drone)
	for _, lamp in ipairs(drone.lamps) do
		destroy(lamp)
	end
	drone.lamps = {}
	if drone.body then
		setElementAlpha(drone.body, 255)
		for _, rotor in ipairs(drone.rotors) do
			setElementAlpha(rotor, 255)
		end
	end
	fxAddSparks(drone.x, drone.y, drone.z, 0, 0, 1, 2, 20)
	local sound = playSound3D(FOLDER .. "broken.wav", drone.x, drone.y, drone.z)
	if sound then
		setSoundMinDistance(sound, 6)
		setSoundMaxDistance(sound, SOUND_DISTANCE)
	end
end)

-- SHOOTING AT IT

-- How near a line goes past a point
local function getLineDistance(x, y, z, startX, startY, startZ, endX, endY, endZ)
	local lineX, lineY, lineZ = endX - startX, endY - startY, endZ - startZ
	local length = lineX * lineX + lineY * lineY + lineZ * lineZ
	local part = length > 0 and ((x - startX) * lineX + (y - startY) * lineY + (z - startZ) * lineZ) / length or 0
	part = math.max(0, math.min(1, part))
	return getDistanceBetweenPoints3D(x, y, z, startX + lineX * part, startY + lineY * part, startZ + lineZ * part)
end

-- The model has no collisions, so every shot is compared with the place of the drones.
addEventHandler("onClientPlayerWeaponFire", localPlayer, function(weapon, _, _, hitX, hitY, hitZ)
	if not WEAPONS[weapon] or not next(drones) or weapon == 24 and getElementData(localPlayer, "deaglemode") ~= 1 then
		return
	end
	local startX, startY, startZ = getPedWeaponMuzzlePosition(localPlayer)
	if not startX or not hitX then
		return
	end
	local farthest = SHOTGUNS[weapon] and SHOTGUN_HIT_DISTANCE or HIT_DISTANCE
	for element, drone in pairs(drones) do
		if not drone.isBroken and getLineDistance(drone.x, drone.y, drone.z, startX, startY, startZ, hitX, hitY, hitZ) < farthest then
			triggerServerEvent("drones:hit", resourceRoot, element)
		end
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, loadModels)

addEventHandler("onClientResourceStop", resourceRoot, function()
	local list = {}
	for element in pairs(drones) do
		list[#list + 1] = element
	end
	for _, element in ipairs(list) do
		remove(element)
	end
	for _, model in pairs(models) do
		engineFreeModel(model)
	end
end)
