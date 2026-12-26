-- Draws the strobe lights of every nearby vehicle that has them turned on. See s_strobelights.lua.

local REFRESH_INTERVAL = 100 -- ms between checks of which vehicles have their lights on
local DRAW_DISTANCE = 250
local PULL_TO_CAMERA = 0.35 -- metres, so the bodywork around a light does not cut into its glow

local sets = {} -- [model][kind] = lights
local activeVehicles = {} -- [vehicle] = lights
local glow = nil

-- The editor puts { vehicle, lights } here, to show the lights being edited instead of the saved ones.
StrobeLights.preview = nil

-- For each pattern: how bright the light is, from 0 to 1, at a point between 0 and 1 in its cycle,
-- and optionally how large its glow is compared to normal.
-- The flashes stay in the first half, so a light with a delay of 50% flashes in between.
local function flashes(count)
	return function(phase)
		local step = math.floor(phase * 2 * (count * 2 - 1))
		return phase < 0.5 and step % 2 == 0 and 1 or 0
	end
end

local PATTERN_LEVELS = {
	blink = flashes(1),
	double = flashes(2),
	triple = flashes(3),
	strobe = function(phase)
		return math.floor(phase * 10) % 2 == 0 and 1 or 0
	end,
	-- Four quick flashes per cycle: "pop pop pop POP" or "pop pop POP pop", picked at random for each cycle.
	police = function(phase, isEarly)
		local position = phase * 4
		if position % 1 >= 0.55 then
			return 0
		elseif math.floor(position) == (isEarly and 2 or 3) then
			return 1, 1.4
		end
		return 0.3, 0.7
	end,
	fade = function(phase)
		return 0.5 - 0.5 * math.cos(phase * 2 * math.pi)
	end,
	steady = function()
		return 1
	end,
}

-- A coin toss for each cycle of a light. It has to give the same answer in every frame of that cycle.
local function tossCoin(light, cycle)
	return math.sin(cycle * 12.9898 + light.delay * 78.233 + light.period) * 43758.5453 % 1 < 0.5
end

-- How bright a light is right now, from 0 to 1, and how large its glow is compared to its size.
function StrobeLights.getLevel(light, time)
	local progress = time / light.period + 1 - light.delay
	local cycle = math.floor(progress)
	local level, scale = PATTERN_LEVELS[light.pattern](progress - cycle, tossCoin(light, cycle))
	return level * light.brightness, scale or 1
end

-- Turns a position on an element into a position in the world.
function StrobeLights.toWorld(matrix, x, y, z)
	return matrix[4][1] + x * matrix[1][1] + y * matrix[2][1] + z * matrix[3][1],
		matrix[4][2] + x * matrix[1][2] + y * matrix[2][2] + z * matrix[3][2],
		matrix[4][3] + x * matrix[1][3] + y * matrix[2][3] + z * matrix[3][3]
end

-- The camera's position, and the direction that is up on screen.
local function getCameraView()
	local x, y, z, lookX, lookY, lookZ = getCameraMatrix()
	local forwardX, forwardY, forwardZ = lookX - x, lookY - y, lookZ - z
	local flat = math.sqrt(forwardX * forwardX + forwardY * forwardY)
	local length = math.sqrt(flat * flat + forwardZ * forwardZ)
	if flat < 0.001 then
		return x, y, z, { 0, 1, 0 } -- looking straight up or down
	end
	return x, y, z, { -forwardX * forwardZ / (flat * length), -forwardY * forwardZ / (flat * length), flat / length }
end

local function drawVehicleLights(vehicle, lights, time, up, cameraX, cameraY, cameraZ)
	local matrix = getElementMatrix(vehicle)
	if getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, matrix[4][1], matrix[4][2], matrix[4][3]) > DRAW_DISTANCE then
		return
	end

	for _, light in ipairs(lights) do
		local level, scale = StrobeLights.getLevel(light, time)
		if level > 0 then
			local x, y, z = StrobeLights.toWorld(matrix, light.x, light.y, light.z)
			local distance = getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, x, y, z)
			if distance > PULL_TO_CAMERA * 2 then
				local pull = PULL_TO_CAMERA / distance
				x, y, z = x + (cameraX - x) * pull, y + (cameraY - y) * pull, z + (cameraZ - z) * pull

				local size = light.size * scale
				local upX, upY, upZ = up[1] * size, up[2] * size, up[3] * size
				dxDrawMaterialLine3D(x + upX, y + upY, z + upZ, x - upX, y - upY, z - upZ,
					glow, size * 2, tocolor(light.r, light.g, light.b, 255 * level))
			end
		end
	end
end

local function drawAll()
	local preview = StrobeLights.preview
	if not next(activeVehicles) and not preview then
		return
	end

	local time = getTickCount()
	local cameraX, cameraY, cameraZ, up = getCameraView()

	for vehicle, lights in pairs(activeVehicles) do
		if isElement(vehicle) and not (preview and preview.vehicle == vehicle) then
			drawVehicleLights(vehicle, lights, time, up, cameraX, cameraY, cameraZ)
		end
	end
	if preview and isElement(preview.vehicle) then
		drawVehicleLights(preview.vehicle, preview.lights, time, up, cameraX, cameraY, cameraZ)
	end
end

local function refreshActiveVehicles()
	activeVehicles = {}
	local interior = getCameraInterior()
	for _, vehicle in ipairs(getElementsByType("vehicle", root, true)) do
		if getVehicleSirensOn(vehicle) and not isVehicleBlown(vehicle) and getElementInterior(vehicle) == interior then
			local kind = getElementData(vehicle, "strobelights")
			local modelSets = kind and sets[getElementModel(vehicle)]
			local lights = modelSets and modelSets[kind]
			if lights and #lights > 0 then
				activeVehicles[vehicle] = lights
			end
		end
	end
end

local function putSet(model, kind, lights)
	sets[model] = sets[model] or {}
	sets[model][kind] = lights or nil
end

addEvent("strobelights:allSets", true)
addEventHandler("strobelights:allSets", resourceRoot, function(list)
	sets = {}
	for _, set in ipairs(list) do
		putSet(set.model, set.kind, set.lights)
	end
end)

addEvent("strobelights:set", true)
addEventHandler("strobelights:set", resourceRoot, putSet)

addEventHandler("onClientResourceStart", resourceRoot, function()
	glow = dxCreateShader("strobelights/glow.fx")
	if not glow then
		outputDebugString("[Strobe lights] The glow shader does not work on this computer, no strobe lights will be shown.", 2)
		return
	end

	setTimer(refreshActiveVehicles, REFRESH_INTERVAL, 0)
	addEventHandler("onClientPreRender", root, drawAll)
	triggerServerEvent("strobelights:ready", resourceRoot)
end)
