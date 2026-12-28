--[[
	The equipment of the firefighters: its models, taking the hose and the ladder from a fire truck, and breaking doors.
]]

local FOLDER = "fire/models/"
local GEAR = { "ladder", "fire_axe", "hose_nozzle" }
local BASE_MODEL = 1337
local DOOR_INTERVAL = 4000
local DOOR_DISTANCE = 2.2
local FIRE_DISTANCE = 40

local models = {} -- [name] = its model
local axes = {} -- [player] = { object = , timer = }, while they break a door
local doors = {} -- the locked doors close by

function getGearModel(name)
	return models[name]
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	local textures = engineLoadTXD(FOLDER .. "fire_gear.txd")
	for _, name in ipairs(GEAR) do
		local model = engineRequestModel("object", BASE_MODEL)
		local shape = engineLoadDFF(FOLDER .. name .. ".dff")
		if model and shape and textures then
			engineImportTXD(textures, model)
			engineReplaceModel(shape, model)
			engineSetModelLODDistance(model, 120)
			models[name] = model
		end
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, model in pairs(models) do
		engineFreeModel(model)
	end
end)

-- THE TRUCKS AND HYDRANTS

-- The hose at the back of a fire truck, and the ladder on its sides.
Prompt.addFinder(function()
	if not LSES.isFirefighter(localPlayer) then
		return nil
	end
	local truck, what, x, y, z = FireGear.findTruck(localPlayer)
	if not truck then
		return nil
	end
	local text
	if what == "hose" then
		text = type(getElementData(localPlayer, "fire:hose")) == "table" and "Put the hose back" or "Take the fire hose"
	else
		text = getElementData(localPlayer, "fire:ladder") and "Put the ladder back" or "Take the ladder"
	end
	return { x, y, z, dimension = getElementDimension(localPlayer), radius = FireGear.TRUCK_RADIUS + 1, height = 0.6, text = text, action = function()
		triggerServerEvent("fire:truck", resourceRoot)
	end }
end)

-- A hydrant.
Prompt.addFinder(function()
	local index = FireGear.findHydrant(localPlayer)
	if index and LSES.isFirefighter(localPlayer) then
		local hydrant = HYDRANTS[index]
		return { hydrant[1], hydrant[2], hydrant[3], radius = 3, height = 0.8,
			text = type(getElementData(localPlayer, "fire:hose")) == "table" and "Put the hose back" or "Connect a hose", action = function()
				triggerServerEvent("fire:hydrant", resourceRoot)
			end }
	end
end)

-- THE AXE

-- The doors only change when somebody buys or locks a property, so a look every few seconds is enough.
setTimer(function()
	doors = {}
	if not LSES.isFirefighter(localPlayer) or not exports.global:hasItem(localPlayer, FireGear.AXE_ITEM) then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	for _, property in ipairs(getElementsByType("interior")) do
		local entrance, status = getElementData(property, "entrance"), getElementData(property, "status")
		if entrance and status and status.locked and entrance.int == interior and entrance.dim == dimension
			and getDistanceBetweenPoints3D(x, y, z, entrance.x, entrance.y, entrance.z) <= 60 and isFireNear(entrance, tonumber(getElementData(property, "dbid")), FIRE_DISTANCE) then
			table.insert(doors, entrance)
		end
	end
end, DOOR_INTERVAL, 0)

Prompt.addFinder(function(x, y, z)
	for _, door in ipairs(doors) do
		if getDistanceBetweenPoints3D(x, y, z, door.x, door.y, door.z) <= DOOR_DISTANCE then
			return { door.x, door.y, door.z, interior = door.int, dimension = door.dim, radius = DOOR_DISTANCE, text = "Break the door open", action = function()
				triggerServerEvent("fire:breakDoor", resourceRoot)
			end }
		end
	end
end)

local function removeAxe(player)
	local axe = axes[player]
	if axe then
		axes[player] = nil
		if isElement(axe.object) then
			destroyElement(axe.object)
		end
		if isTimer(axe.timer) then
			killTimer(axe.timer)
		end
	end
end

local function hitDoor(player)
	local x, y, z = getElementPosition(player)
	local sound = playSound3D("sounds/axe.wav", x, y, z)
	if sound then
		setElementInterior(sound, getElementInterior(player))
		setElementDimension(sound, getElementDimension(player))
		setSoundMaxDistance(sound, 50)
	end
	local angle = math.rad(getPedRotation(player))
	fxAddWood(x - math.sin(angle) * 0.8, y + math.cos(angle) * 0.8, z + 0.3, math.sin(angle), -math.cos(angle), 0.4)
end

addEvent("fire:axeSound", true)
addEventHandler("fire:axeSound", resourceRoot, function(player, seconds)
	if not isElement(player) then
		return
	end
	removeAxe(player)
	local axe = { object = models.fire_axe and createObject(models.fire_axe, 0, 0, -50) }
	axes[player] = axe
	if axe.object then
		setElementCollisionsEnabled(axe.object, false)
	end
	local hits = 0
	axe.timer = setTimer(function()
		if not isElement(player) then
			removeAxe(player)
			return
		end
		hits = hits + 1
		hitDoor(player)
		if hits >= seconds then
			removeAxe(player)
		end
	end, 1000, seconds)
end)

addEventHandler("onClientPlayerWasted", root, function()
	removeAxe(source)
end)

addEventHandler("onClientPlayerQuit", root, function()
	removeAxe(source)
end)

addEventHandler("onClientPreRender", root, function()
	for player, axe in pairs(axes) do
		if isElement(player) and isElement(axe.object) then
			setElementPosition(axe.object, getPedBonePosition(player, 25))
			setElementRotation(axe.object, -55 - 45 * math.sin(getTickCount() / 1000 * 2 * math.pi), 0, getPedRotation(player))
			setElementInterior(axe.object, getElementInterior(player))
			setElementDimension(axe.object, getElementDimension(player))
		end
	end
end)
