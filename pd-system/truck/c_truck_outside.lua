--[[
	The outside of the command truck: a shell around the trailer of the game, and everything that folds out of it. While the
	truck drives, all parts are attached to the trailer. When it is set up, the trailer stands still and the parts are placed
	one by one, because attached objects can't turn in all directions.
]]

TruckOutside = {}

local FOLDER = "truck/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300
local SEE_THROUGH = { ct_shell = true, ct_slide = true, ct_awning = true, ct_cab = true, ct_room = true, ct_wall = true, ct_idoor = true }
local MODELS = {
	"ct_shell", "ct_dish", "ct_slide", "ct_awning", "ct_door", "ct_pole", "ct_steps", "ct_leg", "ct_mast", "ct_head", "ct_eye", "ct_briefing", "ct_cab", "ct_tape",
	"ct_room", "ct_wall", "ct_table", "ct_idoor",
}
local FLOODS = { { 1.42, -2.6 }, { 1.42, 2.2 }, { 1.42, 5.6 }, { -1.42, -2.6 }, { -1.42, 2.2 }, { -1.42, 5.6 } }
local FLOOD_HEIGHT, FLOOD_REACH, FLOOD_SIZE = 2.74, 6.5, 11
local FLASH = 380
local SHOT_REACH, SHOTGUN_REACH = 0.75, 1.3
local SHOTGUNS = { [25] = true, [26] = true, [27] = true }
local BRIEFING_DISTANCE = 45
local DOOR_REACH, DOOR_TIME, DOOR_INTERVAL = 3.5, 600, 250

local models = {}
local shells = {} -- [trailer] = { parts = { ... }, progress, door, lamps, floods, drone, sound }
local cabs = {} -- [tractor] = object
local spot

local function loadModels()
	local textures = engineLoadTXD(FOLDER .. "truck.txd")
	for _, name in ipairs(MODELS) do
		local model = engineRequestModel("object", BASE_MODEL)
		local shape, collision = engineLoadDFF(FOLDER .. name .. ".dff"), engineLoadCOL(FOLDER .. name .. ".col")
		if not model or not shape or not collision or not textures then
			return outputDebugString("[Command truck] The model " .. name .. " couldn't be loaded.", 1)
		end
		engineImportTXD(textures, model)
		engineReplaceCOL(collision, model)
		engineReplaceModel(shape, model, SEE_THROUGH[name] == true)
		engineSetModelLODDistance(model, VIEW_DISTANCE)
		models[name] = model
	end
end

function TruckOutside.getModel(name)
	return models[name]
end

---- Placing the parts

-- How far a part has moved: from 0 to 1, between two moments of folding out
local function getPart(progress, from, to)
	return getEasingValue(math.max(0, math.min(1, (progress - from) / (to - from))), "InOutQuad")
end
TruckOutside.getPart = getPart

-- The place and rotation of each part, seen from the trailer: { object's name, x, y, z, rx, ry, rz, isHidden, length }
local function getPlaces(shell, state, eye)
	local p = shell.progress
	local list = {}
	local function add(...)
		list[#list + 1] = { ... }
	end
	add("ct_shell", 0, 0, 0, 0, 0, 0)
	add("ct_slide", -1.47 - getPart(p, 0.15, 0.45), 2.2, 0.12, 0, 0, 0)
	add("ct_door", 1.48, 0.45, -0.06, 0, 0, 95 * (shell.door or 0))
	add("ct_awning", 1.5, 3.35, 2.32, 0, -82 * getPart(p, 0.3, 0.6), 0)
	add("ct_dish", 0, 5.75, 2.6, state.broken.dish and -25 or 55 * getPart(p, 0.7, 1), state.broken.dish and 20 or 0, 0)
	local legs = 0.72 * (1 - getPart(p, 0, 0.15))
	for _, x in ipairs({ -1.3, 1.3 }) do
		add("ct_leg", x, -0.4, -0.35 + legs, 0, 0, 0)
		add("ct_leg", x, 2.75, -0.35 + legs, 0, 0, 0)
	end
	local mast = getPart(p, 0.55, 1)
	for index = 0, 2 do
		add("ct_mast", Truck.MAST[1], Truck.MAST[2], 0.3 + mast * (2 + index * 2.2), 0, 0, 0, false, 1 - 0.22 * index)
	end
	local top = Truck.MAST_DOWN + mast * (Truck.MAST_UP - Truck.MAST_DOWN)
	add("ct_head", Truck.MAST[1], Truck.MAST[2], top, state.broken.mast and 25 or 0, 0, 0)
	add("ct_eye", Truck.MAST[1], Truck.MAST[2], top + 0.12, state.broken.mast and 40 or 0, 0, eye and eye[1] or 0)
	local steps = getPart(p, 0.1, 0.25)
	add("ct_steps", -0.2 + 1.67 * steps, 0, -0.08, 0, 0, 0, p < 0.1)
	add("ct_briefing", 1.2 + 1.4 * getPart(p, 0.6, 0.8), 3.35, Truck.GROUND, 0, 0, 0, p < 0.6)
	local pole = getPart(p, 0.6, 0.72)
	for _, y in ipairs({ 0.95, 5.75 }) do
		add("ct_pole", 3.5, y, 2.02 - 3.72 * math.max(0.02, pole), 0, 0, 0, p < 0.6, nil, math.max(0.02, pole))
	end
	return list
end

-- Turns the rotation of a part on the trailer into one in the world
local function getWorldRotation(matrix, rx, ry, rz)
	rx, ry, rz = math.rad(rx), math.rad(ry), math.rad(rz)
	local sinX, cosX, sinY, cosY, sinZ, cosZ = math.sin(rx), math.cos(rx), math.sin(ry), math.cos(ry), math.sin(rz), math.cos(rz)
	local axes = {
		{ cosZ * cosY - sinZ * sinX * sinY, cosY * sinZ + cosZ * sinX * sinY, -cosX * sinY },
		{ -cosX * sinZ, cosZ * cosX, sinX },
		{ cosZ * sinY + cosY * sinZ * sinX, sinZ * sinY - cosZ * cosY * sinX, cosX * cosY },
	}
	local world = {}
	for row = 1, 3 do
		world[row] = {}
		for column = 1, 3 do
			world[row][column] = axes[row][1] * matrix[1][column] + axes[row][2] * matrix[2][column] + axes[row][3] * matrix[3][column]
		end
	end
	return math.deg(math.asin(math.max(-1, math.min(1, world[2][3])))), math.deg(math.atan2(-world[1][3], world[3][3])), math.deg(math.atan2(-world[2][1], world[2][2]))
end
TruckOutside.getWorldRotation = getWorldRotation

local function place(trailer, shell, state)
	local isFolded = shell.progress == 0
	local places = getPlaces(shell, state, getElementData(trailer, "command:eye"))
	local matrix = not isFolded and getElementMatrix(trailer)
	for index, part in ipairs(places) do
		local object = shell.parts[index]
		local _, x, y, z, rx, ry, rz, isHidden, thickness, length = unpack(part, 1, 10)
		if isFolded then
			if isElementAttached(object) then
				setElementAttachedOffsets(object, x, y, z, rx, ry, rz)
			else
				attachElements(object, trailer, x, y, z, rx, ry, rz)
			end
		else
			if isElementAttached(object) then
				detachElements(object)
			end
			setElementPosition(object, Truck.toWorld(trailer, x, y, z))
			local worldX, worldY, worldZ = getWorldRotation(matrix, rx, ry, rz)
			setElementRotation(object, worldX, worldY, worldZ, "ZXY")
		end
		if thickness or length then
			setObjectScale(object, thickness or 1, thickness or 1, length or 1)
		end
		setElementAlpha(object, isHidden and 0 or 255)
		setElementCollisionsEnabled(object, shell.progress == 1)
	end
end

---- Creating and removing

local function destroy(element)
	if isElement(element) then
		destroyElement(element)
	end
end

local function removeAll(list)
	for _, element in ipairs(list or {}) do
		destroy(element)
	end
end

local function remove(trailer)
	local shell = shells[trailer]
	if shell then
		shells[trailer] = nil
		removeAll(shell.parts)
		removeAll(shell.lamps)
		removeAll(shell.floods)
		removeAll(shell.drone)
		destroy(shell.sound)
	end
end

local function create(trailer)
	local state = Truck.getState(trailer)
	if shells[trailer] or not state or not models.ct_idoor or not isElementStreamedIn(trailer) then
		return
	end
	local shell = { parts = {}, progress = state.up and 1 or 0, target = state.up and 1 or 0, door = 0 }
	local x, y, z = getElementPosition(trailer)
	for index, part in ipairs(getPlaces(shell, state)) do
		local object = createObject(models[part[1]], x, y, z)
		setElementInterior(object, getElementInterior(trailer))
		setElementDimension(object, getElementDimension(trailer))
		setElementCollidableWith(object, trailer, false)
		setObjectBreakable(object, false)
		shell.parts[index] = object
	end
	shells[trailer] = shell
	place(trailer, shell, state)
end

local function createCab(tractor)
	if cabs[tractor] or not models.ct_cab or not getElementData(tractor, "command:cab") then
		return
	end
	local object = createObject(models.ct_cab, getElementPosition(tractor))
	setElementCollisionsEnabled(object, false)
	setElementDimension(object, getElementDimension(tractor))
	setElementInterior(object, getElementInterior(tractor))
	attachElements(object, tractor)
	cabs[tractor] = object
end

local function removeCab(tractor)
	destroy(cabs[tractor])
	cabs[tractor] = nil
end

---- Lights, the drone on its pad, sparks

local function placeAt(element, trailer, x, y, z)
	attachElements(element, trailer, x, y, z)
	setElementDimension(element, getElementDimension(trailer))
end

local function updateLamps(trailer, shell, state)
	if state.blue and not shell.lamps then
		shell.lamps = {}
		for index, lamp in ipairs({ { 0.9, 6.71 }, { -0.9, 6.71 }, { -0.9, -3.94 }, { 0.9, -3.94 } }) do
			shell.lamps[index] = createMarker(0, 0, 0, "corona", 1.1, 40, 90, 255, 0)
			placeAt(shell.lamps[index], trailer, lamp[1], lamp[2], 2.7)
		end
	elseif not state.blue and shell.lamps then
		removeAll(shell.lamps)
		shell.lamps = nil
	end
	if shell.lamps then
		local isFirst = getTickCount() % (FLASH * 2) < FLASH
		local isOn = getTickCount() % 130 < 85
		for index, lamp in ipairs(shell.lamps) do
			setMarkerColor(lamp, 40, 90, 255, isOn and (index % 2 == 1) == isFirst and 230 or 0)
		end
	end

	local hasFloods = state.lights and shell.progress == 1
	if hasFloods and not shell.floods then
		shell.floods = {}
		for _, flood in ipairs(FLOODS) do
			local side = flood[1] > 0 and 1 or -1
			local lamp = createMarker(0, 0, 0, "corona", 1.5, 255, 248, 225, 150)
			placeAt(lamp, trailer, flood[1] + 0.1 * side, flood[2], FLOOD_HEIGHT)
			table.insert(shell.floods, lamp)
			local x, y, z = Truck.toWorld(trailer, side * FLOOD_REACH, flood[2], 0.5)
			table.insert(shell.floods, createLight(0, x, y, z, 9, 255, 248, 225) or nil)
		end
	elseif not hasFloods and shell.floods then
		removeAll(shell.floods)
		shell.floods = nil
	end
	if hasFloods and spot then
		for _, flood in ipairs(FLOODS) do
			local side = flood[1] > 0 and 1 or -1
			local half = FLOOD_SIZE / 2
			local x1, y1, z1 = Truck.toWorld(trailer, side * FLOOD_REACH - half, flood[2], Truck.GROUND + 0.06)
			local x2, y2, z2 = Truck.toWorld(trailer, side * FLOOD_REACH + half, flood[2], Truck.GROUND + 0.06)
			dxDrawMaterialLine3D(x1, y1, z1, x2, y2, z2, spot, FLOOD_SIZE, tocolor(255, 246, 220, 70), false, (x1 + x2) / 2, (y1 + y2) / 2, z1 + 10)
		end
	end
end

local function updateDrone(trailer, shell, state)
	if state.drone and not shell.drone then
		local body, rotor, motors, height = Drones.getModels()
		if body and rotor then
			local x, y, z = getElementPosition(trailer)
			shell.drone = { createObject(body, x, y, z) }
			for index, motor in ipairs(motors) do
				shell.drone[index + 1] = createObject(rotor, x, y, z)
				attachElements(shell.drone[index + 1], shell.drone[1], motor[1], motor[2], height)
			end
			for _, object in ipairs(shell.drone) do
				setElementCollisionsEnabled(object, false)
				setElementDimension(object, getElementDimension(trailer))
			end
			attachElements(shell.drone[1], trailer, unpack(Truck.PAD))
		end
	elseif not state.drone and shell.drone then
		removeAll(shell.drone)
		shell.drone = nil
	end
end

local function updateSparks(trailer, shell, state)
	local now = getTickCount()
	if next(state.broken) and now - (shell.lastSparks or 0) > 1500 then
		shell.lastSparks = now + math.random(0, 1000)
		if state.broken.dish then
			local x, y, z = Truck.toWorld(trailer, unpack(Truck.DISH))
			fxAddSparks(x, y, z, 0, 0, 1, 1, 8)
		end
		if state.broken.mast then
			local x, y, z = Truck.toWorld(trailer, Truck.MAST[1], Truck.MAST[2], shell.progress == 1 and Truck.MAST_UP or Truck.MAST_DOWN)
			fxAddSparks(x, y, z, 0, 0, 1, 1, 8)
		end
	end
end

-- With the steps out, the door opens for who stands in front of it.
local function updateDoor(trailer, shell, milliseconds)
	local now = getTickCount()
	if now - (shell.lastDoor or 0) > DOOR_INTERVAL then
		shell.lastDoor, shell.isOpen = now, false
		if shell.progress == 1 then
			local x, y, z = Truck.getDoor(trailer)
			for _, player in ipairs(getElementsByType("player", root, true)) do
				if getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < DOOR_REACH and not getPedOccupiedVehicle(player) then
					shell.isOpen = true
				end
			end
		end
	end
	local target = shell.isOpen and 1 or 0
	if shell.door ~= target then
		local change = milliseconds / DOOR_TIME
		shell.door = target == 1 and math.min(1, shell.door + change) or math.max(0, shell.door - change)
		shell.isDirty = true
	end
end

local function playMoving(trailer, shell)
	destroy(shell.sound)
	local x, y, z = getElementPosition(trailer)
	shell.sound = playSound3D("barricade/move.mp3", x, y, z, true)
	if shell.sound then
		setSoundMaxDistance(shell.sound, 60)
		setElementDimension(shell.sound, getElementDimension(trailer))
	end
end

---- Every frame

local lastFrame = getTickCount()

addEventHandler("onClientPreRender", root, function()
	local now = getTickCount()
	local passed = now - lastFrame
	local change = passed / Truck.SET_UP_TIME
	lastFrame = now
	for trailer, shell in pairs(shells) do
		local state = Truck.getState(trailer)
		if not state then
			remove(trailer)
		else
			local target = state.up and 1 or 0
			updateDoor(trailer, shell, passed)
			if shell.target ~= target then
				shell.target = target
				playMoving(trailer, shell)
			end
			if shell.progress ~= target then
				shell.progress = target == 1 and math.min(1, shell.progress + change) or math.max(0, shell.progress - change)
				place(trailer, shell, state)
				if shell.progress == target then
					destroy(shell.sound)
				end
			elseif shell.isDirty then
				place(trailer, shell, state)
			end
			shell.isDirty = false
			updateLamps(trailer, shell, state)
			updateDrone(trailer, shell, state)
			updateSparks(trailer, shell, state)
		end
	end
end)

addEventHandler("onClientElementStreamIn", root, function()
	if getElementType(source) == "vehicle" then
		create(source)
		createCab(source)
	elseif getElementData(source, "command:barrier") == "tape" and models.ct_tape then
		setElementModel(source, models.ct_tape)
	end
end)

local function onGone()
	remove(source)
	removeCab(source)
end
addEventHandler("onClientElementStreamOut", root, onGone)
addEventHandler("onClientElementDestroy", root, onGone)

addEventHandler("onClientElementDataChange", root, function(key)
	if key == "command:truck" then
		create(source)
		if shells[source] then
			shells[source].isDirty = true
		end
	elseif key == "command:eye" and shells[source] then
		shells[source].isDirty = true
	elseif key == "command:cab" and isElementStreamedIn(source) then
		createCab(source)
	elseif key == "command:barrier" and isElementStreamedIn(source) and getElementData(source, key) == "tape" and models.ct_tape then
		setElementModel(source, models.ct_tape)
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	loadModels()
	spot = dxCreateTexture("truck/spot.png", "argb", true, "clamp")
	for _, vehicle in ipairs(getElementsByType("vehicle", root, true)) do
		create(vehicle)
		createCab(vehicle)
	end
end)

---- For the other files

-- The nearest truck on the street: the trailer and its shell
function TruckOutside.getNear(reach)
	local x, y, z = getElementPosition(localPlayer)
	local nearest, distance
	for trailer in pairs(shells) do
		local away = getDistanceBetweenPoints3D(x, y, z, getElementPosition(trailer))
		if away < (distance or reach) and getElementDimension(trailer) == getElementDimension(localPlayer) then
			nearest, distance = trailer, away
		end
	end
	return nearest, nearest and shells[nearest]
end

-- The object with the screen at the briefing place, when somebody can see it
function TruckOutside.getBriefing(trailer)
	local shell = shells[trailer]
	if shell and shell.progress > 0.3 then
		local x, y, z = getCameraMatrix()
		return getDistanceBetweenPoints3D(x, y, z, getElementPosition(trailer)) < BRIEFING_DISTANCE and shell.parts[1] or nil
	end
end

-- Walls, cars and lamp posts in the way of what folds out
function TruckOutside.isBlocked(trailer)
	for _, line in ipairs({ { -2.75, -0.5, -2.75, 5 }, { -2, -0.5, -2, 5 }, { 2.4, -0.6, 2.4, 6 }, { 3.7, -0.6, 3.7, 6 } }) do
		for _, height in ipairs({ -0.6, 0.6, 1.9 }) do
			local x, y, z = Truck.toWorld(trailer, line[1], line[2], height)
			local toX, toY, toZ = Truck.toWorld(trailer, line[3], line[4], height)
			if not isLineOfSightClear(x, y, z, toX, toY, toZ, true, true, false, true, false, false, false, trailer) then
				return true
			end
		end
	end
	return false
end

addCommandHandler("truck", function()
	if Truck.isInside(localPlayer) then
		return
	end
	local trailer = TruckOutside.getNear(15)
	if trailer then
		triggerServerEvent("truck:ask", resourceRoot, "setUpOutside", TruckOutside.isBlocked(trailer))
	else
		outputChatBox("Stand next to the command truck, or sit in its Linerunner.", 255, 194, 14)
	end
end)

---- Shots at the dish and the mast

local function getLineDistance(x, y, z, startX, startY, startZ, endX, endY, endZ)
	local lineX, lineY, lineZ = endX - startX, endY - startY, endZ - startZ
	local length = lineX * lineX + lineY * lineY + lineZ * lineZ
	local part = length > 0 and ((x - startX) * lineX + (y - startY) * lineY + (z - startZ) * lineZ) / length or 0
	part = math.max(0, math.min(1, part))
	return getDistanceBetweenPoints3D(x, y, z, startX + lineX * part, startY + lineY * part, startZ + lineZ * part)
end

addEventHandler("onClientPlayerWeaponFire", localPlayer, function(weapon, _, _, hitX, hitY, hitZ)
	if not hitX or not next(shells) or weapon < 22 or weapon > 38 or weapon == 24 and getElementData(localPlayer, "deaglemode") ~= 1 then
		return
	end
	local startX, startY, startZ = getPedWeaponMuzzlePosition(localPlayer)
	if not startX then
		return
	end
	local reach = SHOTGUNS[weapon] and SHOTGUN_REACH or SHOT_REACH
	for trailer, shell in pairs(shells) do
		local x, y, z = Truck.toWorld(trailer, unpack(Truck.DISH))
		if getLineDistance(x, y, z, startX, startY, startZ, hitX, hitY, hitZ) < reach then
			fxAddSparks(x, y, z, 0, 0, 1, 1, 6)
			triggerServerEvent("truck:ask", resourceRoot, "hit", "dish")
		elseif shell.progress == 1 then
			x, y, z = Truck.toWorld(trailer, Truck.MAST[1], Truck.MAST[2], Truck.MAST_UP + 0.25)
			if getLineDistance(x, y, z, startX, startY, startZ, hitX, hitY, hitZ) < reach then
				fxAddSparks(x, y, z, 0, 0, 1, 1, 6)
				triggerServerEvent("truck:ask", resourceRoot, "hit", "mast")
			end
		end
	end
end)
