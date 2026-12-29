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
local EXAMPLE_PLATE = "NH9 1234"
local LOOK_SPEED = 7 -- how fast the camera goes to what it should show
local LIGHT = { AmbientColor = { 92, 94, 100 }, AmbientObjColor = { 92, 94, 100 }, DirectionalColor = { 190, 190, 195 } }

local studio -- while it is open: { x, y, z, room, vehicle, model, colors, turn, height, zoom, distance, point, closeness, ... }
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
	if setVehiclePlateText then
		setVehiclePlateText(vehicle, EXAMPLE_PLATE)
	end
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

-- Moves the camera towards what LibraryStudio.look wants. point is what it looks at, in the space of the vehicle, and
-- closeness goes from 0 for the whole vehicle to 1 for this point.
local function moveCamera(elapsed)
	local part = 1 - math.exp(-LOOK_SPEED * elapsed / 1000)
	if studio.wantedTurn then
		local missing = (studio.wantedTurn - studio.turn + 180) % 360 - 180
		studio.turn = studio.turn + missing * part
		studio.height = studio.height + (studio.wantedHeight - studio.height) * part
	end
	local wanted, point = studio.wantedPoint, studio.point
	if wanted and studio.closeness < 0.01 then
		studio.point = { unpack(wanted) }
	elseif wanted then
		for index, value in ipairs(wanted) do
			point[index] = point[index] + (value - point[index]) * part
		end
	end
	studio.closeness = studio.closeness + ((wanted and 1 or 0) - studio.closeness) * part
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
	moveCamera(math.min(100, now - studio.tick))
	studio.tick = now
	measure()
	if studio.isPlaced then
		setElementPosition(studio.vehicle, studio.x, studio.y, studio.z + studio.bottom)
		setElementRotation(studio.vehicle, 0, 0, studio.turn)
	end

	local distance = studio.distance or 6
	local x, y, z = studio.x, studio.y, studio.z + (studio.size or 1.5) * 0.45
	if studio.point then
		local part, point, turn = studio.closeness, studio.point, math.rad(studio.turn)
		x = x + (point[1] * math.cos(turn) - point[2] * math.sin(turn)) * part
		y = y + (point[1] * math.sin(turn) + point[2] * math.cos(turn)) * part
		z = z + (studio.z + LibraryStudio.getBottom() + point[3] - z) * part
		distance = distance + (point[4] - distance) * part
	end
	distance = distance * studio.zoom
	local width, height = guiGetScreenSize()
	local half = distance * math.tan(math.rad(FOV / 2)) -- of what can be seen at the vehicle, in metres
	local side, down = half * left, half * height / width * bottom
	z = z - down
	local flat, up = distance * math.cos(studio.height), distance * math.sin(studio.height)
	setCameraMatrix(x - side, y - flat, z + up, x - side, y, z, 0, FOV)
end

-- Turns the vehicle, 0 is from behind, and goes near a point of it: { x, y, z } in its space. Without a point it shows the
-- whole vehicle, and without anything it turns by itself again.
function LibraryStudio.look(turn, height, point, distance)
	if not studio then
		return
	end
	studio.isTurned, studio.zoom = turn ~= nil, 1
	studio.wantedTurn, studio.wantedHeight = turn, height
	studio.wantedPoint = point and { point[1], point[2], point[3], distance }
end

function LibraryStudio.isOpen()
	return studio ~= nil
end

-- Whether the vehicle is loaded and stands in its place
function LibraryStudio.isReady()
	return studio ~= nil and studio.vehicle ~= nil and studio.isPlaced == true
end

function LibraryStudio.getVehicle()
	return studio and studio.vehicle
end

-- How far the ground is below the middle of the vehicle
function LibraryStudio.getBottom()
	return studio and studio.bottom or 0
end

function LibraryStudio.turn(x, y)
	studio.isTurned, studio.wantedTurn = true, nil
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
		x = x, y = y, z = math.max(0, z) + HEIGHT, turn = START_TURN, height = 0.16, zoom = 1, closeness = 0, tick = getTickCount(),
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
