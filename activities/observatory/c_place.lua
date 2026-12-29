--[[
	The place outside: the two extra telescopes, the lamps, the Planet Walk, the sign over the door and the light on the
	walls at night. Everything goes away when the player is far from it.
]]

ObservatoryPlace = {}

local NEAR, FAR = 260, 290 -- metres: here it appears, and there it goes away
local CHECK_INTERVAL = 700
local PLANET_DISTANCE = 150 -- metres, where the planets stop being drawn
local INFO_DISTANCE = 4.6 -- from the middle of a bowl
local WALLS = { "sjmlahus21", "wilsd_08_la", "wilsd_06_la", "cornice01_la" } -- the textures of the walls
local ROOF = "lasjmslumruf" -- and of the domes
local HOUSE = { 1080, -2083, 1127, -1991 }
local WARM, COLD = { 1, 0.78, 0.48 }, { 0.36, 0.62, 1 }
local HEADING = "Planet Walk"
local WAY_TIME = 5 * 60000

local isNear = false
local objects = {}
local lights = {} -- the shaders
local shownNight
local blip

function ObservatoryPlace.isNear()
	return isNear
end

-- 1 at night, 0 by day
local function getNight()
	local hour, minute = getTime()
	hour = hour + minute / 60
	if hour >= 12 then
		return math.max(0, math.min((hour - 18.5) / 1.5, 1))
	end
	return math.max(0, math.min((7 - hour) / 1.5, 1))
end

---- What stands there

local function addObject(model, x, y, z, rotation)
	local object = createObject(model, x, y, z, 0, 0, rotation or 0)
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
		table.insert(objects, object)
	end
end

local function addLight(textures, color, reach, isEven)
	-- the light is drawn over the picture of the wall ("layered")
	local shader = dxCreateShader("observatory/shaders/wall_light.fx", 0, 0, true, "world")
	if not shader then
		outputDebugString("[Observatory] The light on the walls doesn't work.", 1)
		return
	end
	dxSetShaderValue(shader, "color", color[1], color[2], color[3])
	dxSetShaderValue(shader, "ground", Observatory.Z)
	dxSetShaderValue(shader, "reach", reach)
	dxSetShaderValue(shader, "isEven", isEven and 1 or 0)
	dxSetShaderValue(shader, "area", HOUSE[1], HOUSE[2], HOUSE[3], HOUSE[4])
	for _, texture in ipairs(textures) do
		engineApplyShaderToWorldTexture(shader, texture)
	end
	table.insert(lights, shader)
end

local function appear()
	isNear, shownNight = true, nil
	for _, telescope in ipairs(Observatory.TELESCOPES) do
		if telescope.isOwn then
			addObject(Observatory.TELESCOPE_MODEL, telescope[1], telescope[2], telescope[3], telescope[4])
		end
	end
	for _, x in ipairs(Observatory.LAMPS) do
		for _, y in ipairs(Observatory.LAMP_SIDES) do
			addObject(Observatory.LAMP_MODEL, x, y, Observatory.Z + 2.72, 90)
		end
	end
	for _, planet in ipairs(Observatory.PLANETS) do
		addObject(Observatory.BOWL_MODEL, planet.x, planet.y, Observatory.Z + Observatory.BOWL_HEIGHT / 2 - 0.02)
	end
	addLight(WALLS, WARM, 8.5)
	addLight({ ROOF }, COLD, 14, true)
end

local function disappear()
	isNear = false
	for _, list in ipairs({ objects, lights }) do
		for index, element in ipairs(list) do
			if isElement(element) then
				destroyElement(element)
			end
			list[index] = nil
		end
	end
	if not StarBook.isOpen() and not Telescope.isActive() then
		SkyView.free()
	end
end

setTimer(function()
	local x, y, z = getCameraMatrix()
	local distance = getDistanceBetweenPoints3D(x, y, z, Observatory.X, Observatory.Y, Observatory.Z)
	local isOutside = getElementInterior(localPlayer) == 0 and getElementDimension(localPlayer) == 0
	if not isNear and isOutside and distance < NEAR then
		appear()
	elseif isNear and (not isOutside or distance > FAR) then
		disappear()
	end
	local night = isNear and getNight()
	if night and night ~= shownNight then
		shownNight = night
		for _, shader in ipairs(lights) do
			dxSetShaderValue(shader, "strength", night * 1.35)
		end
	end
end, CHECK_INTERVAL, 0)

addEventHandler("onClientResourceStop", resourceRoot, disappear)

---- The planets

local function normalize(x, y, z)
	local length = math.max(1e-6, math.sqrt(x * x + y * y + z * z))
	return x / length, y / length, z / length
end

local function getHeight(planet)
	-- they float a little up and down
	return Observatory.Z + Observatory.BOWL_HEIGHT + planet.radius + 0.35 + 0.07 * math.sin(getTickCount() / 1400 + planet.x)
end

-- A square that looks at the camera, with the ball on it
local function drawBall(x, y, z, radius, planet, cameraX, cameraY, cameraZ)
	local shader, map = SkyView.getShader("planet"), SkyView.getPicture(planet.map)
	if not shader or not map then
		return
	end
	local frontX, frontY, frontZ = normalize(cameraX - x, cameraY - y, cameraZ - z)
	-- right = the view (-front) x up of the world
	local rightX, rightY = normalize(-frontY, frontX, 0)
	local upX, upY, upZ = -rightY * frontZ, rightX * frontZ, rightY * frontX - rightX * frontY
	-- the axis of the planet leans to the east, so everything is turned back by that angle for its picture
	local lean = math.rad(planet.tilt or 0)
	local cos, sin = math.cos(lean), math.sin(lean)
	local function toPlanet(vectorX, vectorY, vectorZ)
		return vectorX * cos - vectorZ * sin, vectorY, vectorX * sin + vectorZ * cos
	end
	local sun = planet.sun or Observatory.SUN
	dxSetShaderValue(shader, "map", map)
	dxSetShaderValue(shader, "right", toPlanet(rightX, rightY, 0))
	dxSetShaderValue(shader, "up", toPlanet(upX, upY, upZ))
	dxSetShaderValue(shader, "front", toPlanet(frontX, frontY, frontZ))
	dxSetShaderValue(shader, "sun", toPlanet(normalize(sun.x - x, sun.y - y, (sun.z - z) * 0.6)))
	dxSetShaderValue(shader, "spin", -(getTickCount() / 1000 * planet.turn / 1800) % 1)
	dxSetShaderValue(shader, "dark", 0.22)
	dxSetShaderValue(shader, "glow", planet.isSun and 1 or 0)
	dxSetShaderValue(shader, "softness", 0.03)
	local rim = planet.rim
	dxSetShaderValue(shader, "rim", rim and rim[1] or 0, rim and rim[2] or 0, rim and rim[3] or 0, rim and rim[4] or 0)
	dxDrawMaterialLine3D(x + upX * radius, y + upY * radius, z + upZ * radius, x - upX * radius, y - upY * radius, z - upZ * radius, shader, radius * 2,
		tocolor(255, 255, 255), cameraX, cameraY, cameraZ)
end

-- One half of the ring of Saturn, behind the ball or in front of it
local function drawRing(planet, z, cameraX, cameraY, cameraZ, isFront)
	local ring = SkyView.getPicture("ring")
	if not ring then
		return
	end
	local lean = math.rad(planet.tilt)
	local normalX, normalZ = math.sin(lean), math.cos(lean)
	local viewX, viewY, viewZ = cameraX - planet.x, cameraY - planet.y, cameraZ - z
	local depth = viewX * normalX + viewZ * normalZ
	-- the way to the camera inside of the ring
	local alongX, alongY, alongZ = normalize(viewX - normalX * depth, viewY, viewZ - normalZ * depth)
	local reach = planet.radius * 2.15 * (isFront and 1 or -1)
	local side = depth >= 0 and 5 or -5
	dxDrawMaterialSectionLine3D(planet.x + alongX * reach, planet.y + alongY * reach, z + alongZ * reach, planet.x, planet.y, z, 0, 0, 512, 256, ring, planet.radius * 4.3,
		tocolor(255, 255, 255, 245), planet.x + normalX * side, planet.y, z + normalZ * side)
end

ObservatoryPlace.drawBall, ObservatoryPlace.drawRing = drawBall, drawRing

local SUN = { map = "sun", turn = 8, isSun = true }

local function drawPlanets(cameraX, cameraY, cameraZ, night)
	for _, planet in ipairs(Observatory.PLANETS) do
		local z = getHeight(planet)
		if getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, planet.x, planet.y, z) < PLANET_DISTANCE and getScreenFromWorldPosition(planet.x, planet.y, z, 400, false) then
			if planet.hasRing then
				drawRing(planet, z, cameraX, cameraY, cameraZ, false)
			end
			drawBall(planet.x, planet.y, z, planet.radius, planet, cameraX, cameraY, cameraZ)
			if planet.hasRing then
				drawRing(planet, z, cameraX, cameraY, cameraZ, true)
			end
		end
	end
	local sun = Observatory.SUN
	local glow = SkyView.getPicture("glow")
	if glow then
		local size = sun.radius * (3.1 + 0.15 * math.sin(getTickCount() / 700))
		dxDrawMaterialLine3D(sun.x, sun.y, sun.z + size, sun.x, sun.y, sun.z - size, glow, size * 2, tocolor(255, 170, 70, 90 + 130 * night))
	end
	drawBall(sun.x, sun.y, sun.z, sun.radius, SUN, cameraX, cameraY, cameraZ)
end

local function drawSign(night)
	local picture = SkyView.getPicture("sign")
	if picture then
		local x, y, z, width, height = unpack(Observatory.SIGN)
		local light = 205 + 50 * night
		dxDrawMaterialLine3D(x, y, z, x, y, z - height, picture, width, tocolor(light, light, light), x + 10, y, z - height / 2)
	end
end

addEventHandler("onClientRender", root, function()
	if not isNear or Telescope.isActive() and SkyView.getAxes() and Telescope.isInSky() then
		return
	end
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local night = getNight()
	drawPlanets(cameraX, cameraY, cameraZ, night)
	drawSign(night)
end)

---- The card of the planet the player stands at

addEventHandler("onClientRender", root, function()
	if not isNear or Telescope.isActive() or StarBook.isOpen() or getElementData(localPlayer, "exclusiveGUI") or isPedDead(localPlayer) or getPedOccupiedVehicle(localPlayer) then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	if math.abs(z - Observatory.Z - 1) > 3 then
		return
	end
	for _, planet in ipairs(Observatory.PLANETS) do
		if getDistanceBetweenPoints2D(x, y, planet.x, planet.y) < INFO_DISTANCE then
			local width = SportUI.start()
			local left, top = width / 2 - 330, 880
			SportUI.panel(left, top, 660, 128, 226, SkyView.GOLD, SkyView.SKYBLUE)
			SportUI.text(planet.name, left + 24, top + 10, 400, 38, SkyView.GOLD, 25)
			SportUI.text(HEADING, left + 420, top + 10, 216, 38, SportUI.GRAY, 14, "right")
			SportUI.text(planet.text, left + 24, top + 48, 612, 44, SportUI.WHITE, 16, "left", "top", true)
			SportUI.text(planet.detail, left + 24, top + 96, 612, 24, SkyView.SKYBLUE, 14)
			return
		end
	end
end)

---- Prompts and the way there

ParkPrompt.add(function(x, y, z)
	if not isNear or Telescope.isActive() or StarBook.isOpen() or getElementData(localPlayer, "exclusiveGUI") then
		return nil
	end
	for number, telescope in ipairs(Observatory.TELESCOPES) do
		if getDistanceBetweenPoints3D(x, y, z, telescope[1], telescope[2], telescope[3]) < Observatory.REACH then
			return { telescope[1], telescope[2], telescope[3] + 0.9, text = "Look through the telescope ($" .. Observatory.TELESCOPE_PRICE .. ")", radius = Observatory.REACH,
				action = function()
					triggerServerEvent("observatory:use", resourceRoot, number)
				end }
		end
	end
end, true)

addCommandHandler("observatory", function()
	outputChatBox(Observatory.NAME .. ": it's on the hill of Verdant Bluffs, west of the airport. You can see it on your map now.", 120, 230, 130)
	outputChatBox("On a clear night between " .. Observatory.OPENS .. ":00 and " .. Observatory.CLOSES .. ":00 the telescopes show the stars. /starbook shows what you have found.", 120, 230, 130)
	if not isElement(blip) then
		blip = createBlip(Observatory.X, Observatory.Y, Observatory.Z, 41)
		setTimer(function()
			if isElement(blip) then
				destroyElement(blip)
			end
		end, WAY_TIME, 1)
	end
end)
