--[[
	The outside of the LSPD station is made of models of our own: the parking lot with the impound, the plaza, the roof
	and the garage. They are loaded here, on every client, once a scripter has built them with /setupstation.
	At night the lamps get a glow.
]]

local FOLDER = "station/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300

local MODELS = {
	-- file, position
	{ "station_yard", 1574, -1620, 12.38 },
	{ "station_front", 1546, -1675, 12.55 },
	{ "station_roof", 1562, -1675, 27.4 },
	{ "station_garage", 1560, -1680, 4.89 },
	{ "station_paint", 1565, -1665, 12.38, isSeeThrough = true },
	{ "station_fence", 1570, -1640, 12.38, isSeeThrough = true },
	{ "station_glass", 1560, -1650, 12.38, isSeeThrough = true },
}

local GLOW_DISTANCE = 170 -- metres
local ROOF_HEIGHT = 20 -- the lamps on the roof only glow for who is up there
local BLUE, WHITE, YELLOW = { 50, 95, 255 }, { 215, 222, 235 }, { 255, 190, 60 }
local LAMPS = {
	-- position, size, color
	{ 1554.6, -1678.35, 17.6, 1.1, BLUE }, -- at the front door
	{ 1554.6, -1672.85, 17.6, 1.1, BLUE },
	{ 1545.2, -1680.6, 13.2, 0.9, BLUE }, -- beside the stairs
	{ 1545.2, -1670.9, 13.2, 0.9, BLUE },
	{ 1549.5, -1604.7, 18.8, 1.4, WHITE }, -- above the parking lot
	{ 1566.5, -1604.7, 18.8, 1.4, WHITE },
	{ 1584, -1604.7, 18.8, 1.4, WHITE },
	{ 1600.2, -1604.7, 18.8, 1.4, WHITE },
	{ 1605.7, -1621.5, 18.8, 1.4, WHITE },
	{ 1540.2, -1619.8, 15, 0.5, WHITE }, -- the window of the impound office
	{ 1542.25, -1632.6, 14.9, 0.5, WHITE }, -- the guard
}
for _, pad in ipairs({ { 1565.8, -1651.3 }, { 1565.8, -1699.9 } }) do
	for _, corner in ipairs({ { -7.7, -7.7 }, { 7.7, -7.7 }, { 7.7, 7.7 }, { -7.7, 7.7 } }) do
		table.insert(LAMPS, { pad[1] + corner[1], pad[2] + corner[2], 27.95, 0.6, YELLOW, isOnRoof = true })
	end
end
local LIGHTS = { -- these also shine on people and vehicles
	{ 1552.5, -1675.6, 17.5, 9, BLUE },
	{ 1541.5, -1675.6, 15, 7, BLUE },
	{ 1558, -1610, 17, 14, WHITE },
	{ 1584, -1610, 17, 14, WHITE },
}

local isLoaded = false
local models = {}
local glows, lights = {}, {}

local function loadModel(entry, textures)
	local file, x, y, z = unpack(entry)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(FOLDER .. file .. ".dff"), engineLoadCOL(FOLDER .. file .. ".col")
	if not model or not shape or not collision or not textures then
		outputDebugString("[STATION] The model " .. file .. " couldn't be loaded.", 1)
		return
	end
	table.insert(models, model)
	engineImportTXD(textures, model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, entry.isSeeThrough == true)
	engineSetModelLODDistance(model, VIEW_DISTANCE)

	local object = createObject(model, x, y, z)
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
	end
end

local function removeAll(list)
	for index, element in pairs(list) do
		if isElement(element) then
			destroyElement(element)
		end
		list[index] = nil
	end
end

local function updateLamps()
	local hour = getTime()
	local x, y, z = getCameraMatrix()
	local isDark = (hour >= 20 or hour < 6) and Station.isOutside(localPlayer)
	for index, lamp in ipairs(LAMPS) do
		local isShining = isDark and getDistanceBetweenPoints3D(x, y, z, lamp[1], lamp[2], lamp[3]) < GLOW_DISTANCE
			and (not lamp.isOnRoof or z > ROOF_HEIGHT)
		if isShining and not glows[index] then
			glows[index] = createMarker(lamp[1], lamp[2], lamp[3], "corona", lamp[4], lamp[5][1], lamp[5][2], lamp[5][3], 150)
		elseif not isShining and glows[index] then
			destroyElement(glows[index])
			glows[index] = nil
		end
	end
	for index, light in ipairs(LIGHTS) do
		if isDark and not lights[index] then
			lights[index] = createLight(0, light[1], light[2], light[3], light[4], light[5][1], light[5][2], light[5][3])
		elseif not isDark and lights[index] then
			destroyElement(lights[index])
			lights[index] = nil
		end
	end
end

local function build()
	if isLoaded or not Station.isBuilt() then
		return
	end
	isLoaded = true
	local textures = engineLoadTXD(FOLDER .. "station.txd")
	for _, entry in ipairs(MODELS) do
		loadModel(entry, textures)
	end
	updateLamps()
	setTimer(updateLamps, 2000, 0)
end

addEventHandler("onClientResourceStart", resourceRoot, build)
addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if source == resourceRoot and key == "station:built" then
		build()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	removeAll(glows)
	removeAll(lights)
	for _, model in ipairs(models) do
		engineFreeModel(model)
	end
end)
