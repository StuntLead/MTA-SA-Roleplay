--[[
	The 3D view of the vehicle library: a dark round room high above the player, with the chosen vehicle in the middle.
	Only this player sees it.
]]

LibraryStudio = {}

local HEIGHT = 900 -- metres above the player. The world below stays loaded, so closing is immediate.
local FILES = "vehicle-library/studio"
local BASE_MODEL = 3458 -- an object that doesn't move or break
local FOV = 45
local SPIN = 10 -- degrees per second, until somebody turns it
local START_TURN = 215
local LIGHT = { AmbientColor = { 92, 94, 100 }, AmbientObjColor = { 92, 94, 100 }, DirectionalColor = { 190, 190, 195 } }

local studio -- while it is open: { x, y, z, room, vehicle, model, colors, turn, height, zoom, distance, ... }
local model -- the model of the room
local shader

local function loadRoom()
	if not model then
		model = engineRequestModel("object", BASE_MODEL)
		engineImportTXD(engineLoadTXD(FILES .. ".txd"), model)
		engineReplaceCOL(engineLoadCOL(FILES .. ".col"), model)
		engineReplaceModel(engineLoadDFF(FILES .. ".dff"), model)
		engineSetModelLODDistance(model, 300)
	end
	return model
end

local function place(element)
	setElementInterior(element, getElementInterior(localPlayer))
	setElementDimension(element, getElementDimension(localPlayer))
end

local function updateColors()
	local vehicle, colors = studio.vehicle, studio.colors
	if vehicle and colors then
		setVehicleColor(vehicle, colors[1], colors[2], colors[1], colors[2])
	end
end

-- Shows a vehicle of the game, nothing for none.
function LibraryStudio.show(vehicleModel)
	if not studio or studio.model == vehicleModel then
		return
	end
	if studio.vehicle then
		destroyElement(studio.vehicle)
	end
	studio.model, studio.vehicle, studio.isPlaced = vehicleModel, nil, false
	local vehicle = vehicleModel and createVehicle(vehicleModel, studio.x, studio.y, studio.z + 2, 0, 0, studio.turn)
	if not vehicle then
		return
	end
	studio.vehicle = vehicle
	setElementData(vehicle, "dbid", -1, false) -- other scripts expect one
	place(vehicle)
	setElementFrozen(vehicle, true)
	setElementCollisionsEnabled(vehicle, false)
	setVehicleDamageProof(vehicle, true)
	setVehicleOverrideLights(vehicle, 1)
	if getVehicleType(vehicle) == "Train" then
		setTrainDerailed(vehicle, true)
	end
	updateColors()
end

-- Two color IDs of the game, or nothing for those that the vehicle has by itself
function LibraryStudio.setColors(color1, color2)
	if studio then
		studio.colors = color1 and { color1, color2 }
		updateColors()
	end
end

-- The game needs a moment to load a vehicle. Only then it's known how big it is.
local function measure()
	local vehicle = studio.vehicle
	if studio.isPlaced or not vehicle or not isElementStreamedIn(vehicle) then
		return
	end
	local x1, y1, z1, x2, y2, z2 = getElementBoundingBox(vehicle)
	if not x1 then
		return
	end
	studio.isPlaced = true
	studio.bottom = getElementDistanceFromCentreOfMassToBaseOfModel(vehicle) or -z1
	studio.size = z2 - z1
	studio.distance = math.max(4.6, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) * 1.12 + 1.2)
end

-- left, bottom: how much of the screen is covered there by the window, from 0 to 1
function LibraryStudio.update(left, bottom)
	if not studio then
		return
	end
	local now = getTickCount()
	if not studio.isTurned then
		studio.turn = studio.turn + SPIN * math.min(100, now - studio.tick) / 1000
	end
	studio.tick = now
	measure()
	if studio.isPlaced then
		setElementPosition(studio.vehicle, studio.x, studio.y, studio.z + studio.bottom)
		setElementRotation(studio.vehicle, 0, 0, studio.turn)
	end

	local distance = (studio.distance or 6) * studio.zoom
	local width, height = guiGetScreenSize()
	local half = distance * math.tan(math.rad(FOV / 2)) -- of what can be seen at the vehicle, in metres
	local side, down = half * left, half * height / width * bottom
	local z = studio.z + (studio.size or 1.5) * 0.45 - down
	local flat, up = distance * math.cos(studio.height), distance * math.sin(studio.height)
	setCameraMatrix(studio.x - side, studio.y - flat, z + up, studio.x - side, studio.y, z, 0, FOV)
end

function LibraryStudio.turn(x, y)
	studio.isTurned = true
	studio.turn = studio.turn + x * 0.4
	studio.height = math.max(0.02, math.min(1.2, studio.height + y * 0.004))
end

function LibraryStudio.zoom(direction)
	studio.zoom = math.max(0.5, math.min(1.6, studio.zoom + direction * 0.06))
end

function LibraryStudio.open()
	if studio then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	studio = {
		x = x, y = y, z = math.max(0, z) + HEIGHT, turn = START_TURN, height = 0.16, zoom = 1, tick = getTickCount(),
		wasChatVisible = isChatVisible(), hadClouds = getCloudsEnabled(), target = getCameraTarget(),
	}
	studio.room = createObject(loadRoom(), studio.x, studio.y, studio.z)
	setElementFrozen(studio.room, true)
	place(studio.room)
	shader = shader or dxCreateShader(FILES .. ".fx", 20, 0, false, "object")
	if shader then
		dxSetShaderValue(shader, "center", studio.x, studio.y, studio.z)
		engineApplyShaderToWorldTexture(shader, "*", studio.room)
	end
	showChat(false)
	setCloudsEnabled(false)
	setRainLevel(0)
	if setWorldProperty then
		for property, color in pairs(LIGHT) do
			setWorldProperty(property, unpack(color))
		end
	end
end

function LibraryStudio.close()
	if not studio then
		return
	end
	local old = studio
	LibraryStudio.show(nil)
	studio = nil
	destroyElement(old.room)
	showChat(old.wasChatVisible)
	setCloudsEnabled(old.hadClouds)
	resetRainLevel()
	if resetWorldProperty then
		for property in pairs(LIGHT) do
			resetWorldProperty(property)
		end
	end
	setCameraTarget(isElement(old.target) and old.target ~= getPedOccupiedVehicle(localPlayer) and old.target or localPlayer)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	LibraryStudio.close()
	if model then
		engineFreeModel(model)
	end
end)
