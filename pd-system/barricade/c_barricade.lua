--[[
	Shows the riot barricades, and keeps the driver from pushing one through a building.

	A barricade has a middle section on the nose of the vehicle and a wing on each side. The wings start next to the
	vehicle and swing to the front. The models are made for this script, see barricade/riot_*.
]]

local FOLDER = "barricade/"
local BASE_MODEL = 3458 -- a fixed object: the default one is a loose trash can, which other cars would push around
local KMH = 180 -- velocity to km/h
local VIEW_DISTANCE = 300

-- Where the sections are fixed, in metres from the middle of the vehicle
local FRONT = 3.6
local HINGE = 1.45
local ABOVE_ROAD = 0.2
local USUAL_HEIGHT = -0.65

local GROW_SHARE = 0.4 -- the first part of the time it goes up, the rest the wings swing out
local DRIVER_ALPHA = 110 -- the driver looks through it while driving

-- Lines along the front of the wall, which may not touch a building
local WALL_FRONT = FRONT + 0.5
local WALL_SIDE = 4
local WALL_HEIGHTS = { 1, 2.3 }

local SECTIONS = {
	{ name = "middle", x = 0, turn = 0 },
	{ name = "right", x = HINGE, turn = -90 },
	{ name = "left", x = -HINGE, turn = 90 },
}

local models = {} -- [name] = model ID
local barricades = {} -- [vehicle] = { objects, z, progress, isUp, alpha, sound }

local function loadModels()
	local textures = engineLoadTXD(FOLDER .. "riot_barricade.txd")
	for _, section in ipairs(SECTIONS) do
		local model = engineRequestModel("object", BASE_MODEL)
		if not model then
			return
		end
		engineImportTXD(textures, model)
		engineReplaceCOL(engineLoadCOL(FOLDER .. "riot_" .. section.name .. ".col"), model)
		engineReplaceModel(engineLoadDFF(FOLDER .. "riot_" .. section.name .. ".dff"), model, true)
		engineSetModelLODDistance(model, VIEW_DISTANCE)
		models[section.name] = model
	end
end

-- A point from the middle of the vehicle, in the world
local function getPoint(vehicle, x, y, z)
	local matrix = getElementMatrix(vehicle)
	return x * matrix[1][1] + y * matrix[2][1] + z * matrix[3][1] + matrix[4][1],
		x * matrix[1][2] + y * matrix[2][2] + z * matrix[3][2] + matrix[4][2],
		x * matrix[1][3] + y * matrix[2][3] + z * matrix[3][3] + matrix[4][3]
end

-- The bottom of the wall, just above the road
local function getBottom(vehicle)
	local _, _, left = getVehicleComponentPosition(vehicle, "wheel_lf_dummy")
	local _, _, right = getVehicleComponentPosition(vehicle, "wheel_rf_dummy")
	local size = getVehicleModelWheelSize(Barricade.MODEL, "front_axle")
	if not left or not right or not size then
		return USUAL_HEIGHT
	end
	return math.max(-0.95, math.min(-0.5, (left + right) / 2 - size / 2 + ABOVE_ROAD))
end

-- Puts the sections where they are at this moment of folding
local function place(vehicle, barricade)
	local progress = barricade.progress
	local height = math.max(0.02, getEasingValue(math.min(1, progress / GROW_SHARE), "OutQuad"))
	local folded = 1 - getEasingValue(math.max(0, (progress - GROW_SHARE) / (1 - GROW_SHARE)), "InOutQuad")
	for index, section in ipairs(SECTIONS) do
		local object = barricade.objects[index]
		setElementAttachedOffsets(object, section.x, FRONT, barricade.z, 0, 0, section.turn * folded)
		setObjectScale(object, 1, 1, height)
		setElementCollisionsEnabled(object, progress == 1)
	end
end

local function remove(vehicle)
	local barricade = barricades[vehicle]
	if not barricade then
		return
	end
	barricades[vehicle] = nil
	for _, object in ipairs(barricade.objects) do
		if isElement(object) then
			destroyElement(object)
		end
	end
	if isElement(barricade.sound) then
		destroyElement(barricade.sound)
	end
end

local function create(vehicle, progress)
	if barricades[vehicle] or not models.left then
		return
	end
	local barricade = { objects = {}, z = getBottom(vehicle), progress = progress, isUp = true, alpha = 255 }
	local x, y, z = getElementPosition(vehicle)
	for index, section in ipairs(SECTIONS) do
		local object = createObject(models[section.name], x, y, z)
		setElementInterior(object, getElementInterior(vehicle))
		setElementDimension(object, getElementDimension(vehicle))
		setObjectBreakable(object, false)
		setElementCollidableWith(object, vehicle, false)
		attachElements(object, vehicle, section.x, FRONT, barricade.z)
		barricade.objects[index] = object
	end
	barricades[vehicle] = barricade
	place(vehicle, barricade)
end

local function playMoving(vehicle, barricade)
	if isElement(barricade.sound) then
		destroyElement(barricade.sound)
	end
	local x, y, z = getPoint(vehicle, 0, FRONT, 0)
	barricade.sound = playSound3D(FOLDER .. "move.mp3", x, y, z)
	if barricade.sound then
		setSoundMaxDistance(barricade.sound, 60)
		setElementInterior(barricade.sound, getElementInterior(vehicle))
		setElementDimension(barricade.sound, getElementDimension(vehicle))
		attachElements(barricade.sound, vehicle, 0, FRONT, 0)
	end
end

local function hasBarricade(element)
	return getElementType(element) == "vehicle" and getElementModel(element) == Barricade.MODEL and getElementData(element, Barricade.DATA)
end

-- DRIVING

-- Is there something from the map in the way of the wall?
local function isBlocked(vehicle, bottom)
	for _, height in ipairs(WALL_HEIGHTS) do
		local x, y, z = getPoint(vehicle, -WALL_SIDE, WALL_FRONT, bottom + height)
		local otherX, otherY, otherZ = getPoint(vehicle, WALL_SIDE, WALL_FRONT, bottom + height)
		if not isLineOfSightClear(x, y, z, otherX, otherY, otherZ, true, false, false, true, false, false, false, vehicle) then
			return true
		end
	end
	return false
end

local function limitDriving(vehicle, barricade)
	if not isVehicleOnGround(vehicle) then
		return
	end
	local x, y, z = getElementVelocity(vehicle)
	local speed = (x * x + y * y + z * z) ^ 0.5
	local limit = Barricade.MAX_SPEED / KMH
	local isChanged = false
	if speed > limit then
		local factor = math.max(limit / speed, 0.96) -- not all at once
		x, y, z = x * factor, y * factor, z * factor
		isChanged = true
	end

	local front = getElementMatrix(vehicle)[2]
	local forward = x * front[1] + y * front[2] + z * front[3]
	if forward > 0 and isBlocked(vehicle, barricade.z) then
		x, y, z = x - front[1] * forward, y - front[2] * forward, z - front[3] * forward
		isChanged = true
	end
	if isChanged then
		setElementVelocity(vehicle, x, y, z)
	end
end

-- The driver would see nothing but the wall, so it fades for them while they drive.
local function updateAlpha(vehicle, barricade, isDriver)
	local x, y, z = getElementVelocity(vehicle)
	local isMoving = (x * x + y * y + z * z) ^ 0.5 * KMH > 4
	local wanted = isDriver and isMoving and DRIVER_ALPHA or 255
	if barricade.alpha ~= wanted then
		barricade.alpha = barricade.alpha < wanted and math.min(wanted, barricade.alpha + 6) or math.max(wanted, barricade.alpha - 6)
		for _, object in ipairs(barricade.objects) do
			setElementAlpha(object, barricade.alpha)
		end
	end
end

addEventHandler("onClientPreRender", root, function(milliseconds)
	for vehicle, barricade in pairs(barricades) do
		if not isElement(vehicle) then
			remove(vehicle)
		else
			local wanted = barricade.isUp and 1 or 0
			if barricade.progress ~= wanted then
				local step = milliseconds / Barricade.DURATION
				barricade.progress = barricade.isUp and math.min(1, barricade.progress + step) or math.max(0, barricade.progress - step)
				place(vehicle, barricade)
			end
			if barricade.progress == 0 and not barricade.isUp then
				remove(vehicle)
			else
				local isDriver = getVehicleController(vehicle) == localPlayer
				updateAlpha(vehicle, barricade, isDriver)
				if isDriver then
					limitDriving(vehicle, barricade)
				end
			end
		end
	end
end)

-- The game lets go of an attached object in a hard crash, and it doesn't follow the vehicle into another dimension.
setTimer(function()
	for vehicle, barricade in pairs(barricades) do
		if isElement(vehicle) then
			local interior, dimension = getElementInterior(vehicle), getElementDimension(vehicle)
			for index, section in ipairs(SECTIONS) do
				local object = barricade.objects[index]
				if getElementInterior(object) ~= interior or getElementDimension(object) ~= dimension then
					setElementInterior(object, interior)
					setElementDimension(object, dimension)
				end
				if isElementStreamedIn(object) then
					local x, y, z = getElementPosition(object)
					if getDistanceBetweenPoints3D(x, y, z, getPoint(vehicle, section.x, FRONT, barricade.z)) > 2 then
						detachElements(object)
						attachElements(object, vehicle, section.x, FRONT, barricade.z)
						place(vehicle, barricade)
					end
				end
			end
		end
	end
end, 500, 0)

-- WHEN THERE IS ONE

addEventHandler("onClientElementDataChange", root, function(key, _, isUp)
	if key ~= Barricade.DATA or getElementType(source) ~= "vehicle" or not isElementStreamedIn(source) then
		return
	end
	if isUp and hasBarricade(source) then
		create(source, 0)
	end
	local barricade = barricades[source]
	if barricade and (barricade.progress == 0 or barricade.isUp ~= (isUp and true or false)) then
		barricade.isUp = isUp and true or false
		if isVehicleBlown(source) then
			remove(source)
		else
			playMoving(source, barricade)
		end
	end
end)

addEventHandler("onClientElementStreamIn", root, function()
	if hasBarricade(source) then
		create(source, 1)
	end
end)

addEventHandler("onClientElementStreamOut", root, function()
	remove(source)
end)

addEventHandler("onClientElementDestroy", root, function()
	remove(source)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	loadModels()
	for _, vehicle in ipairs(getElementsByType("vehicle", root, true)) do
		if hasBarricade(vehicle) then
			create(vehicle, 1)
		end
	end
end)

-- THE MENU

-- From the right-click menu of the vehicle. Only the client knows the map, so it looks if there is enough space.
addEvent("riotbarricade:menu", false)
addEventHandler("riotbarricade:menu", localPlayer, function(vehicle)
	if not isElement(vehicle) then
		return
	end
	if not getElementData(vehicle, Barricade.DATA) then
		local bottom = getBottom(vehicle)
		local x, y, z = getPoint(vehicle, 0, 0, bottom + 2)
		local leftX, leftY, leftZ = getPoint(vehicle, -WALL_SIDE, FRONT, bottom + 2)
		local rightX, rightY, rightZ = getPoint(vehicle, WALL_SIDE, FRONT, bottom + 2)
		if isBlocked(vehicle, bottom)
			or not isLineOfSightClear(x, y, z, leftX, leftY, leftZ, true, false, false, true, false, false, false, vehicle)
			or not isLineOfSightClear(x, y, z, rightX, rightY, rightZ, true, false, false, true, false, false, false, vehicle) then
			outputChatBox("There is not enough space for the riot barricade. It needs 8 metres.", 255, 0, 0)
			return
		end
	end
	triggerServerEvent("riotbarricade:toggle", vehicle)
end)
