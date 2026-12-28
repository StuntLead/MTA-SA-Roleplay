-- Puts the park on the pier, on every client: the models, the neon lights, the lamps at night, the music and the metal detector.

local FOLDER = "park/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300
local FAR_VIEW_DISTANCE = 1300 -- for the simple models that take over far away
local LOADING_INTERVAL = 50 -- one model at a time, so the game doesn't stand still

-- Things of the old pier that make room: its railings with the bunting and the wires, the poles of the wires, and the old Ferris wheel
local OLD_THINGS = {
	{ 1232, 374.8, -2006.2, 9.5 }, { 6466, 374.7, -2054.88, 8.7 }, { 1308, 400.8, -2081.2, 6.6 }, { 1308, 400.8, -2050.5, 6.6 },
	{ 6298, 389.77, -2028.47, 19.8, 10 }, { 6461, 389.77, -2028.47, 19.8, 10 }, { 6463, 389.77, -2028.47, 19.8, 10 },
	{ 3752, 389.77, -2028.47, 19.8, 40 }, { 3751, 389.77, -2028.47, 19.8, 40 }, -- its cabins
}

local DECK = Park.DECK
local MODELS = {
	-- file, position, the simple model for far away
	{ "park_deck_west", 338, -2050, DECK, "park_west_far" },
	{ "park_deck_east", 432, -2050, DECK, "park_east_far" },
	{ "park_gate", 370.2, -2008, DECK, "park_gate_far" },
	{ "park_station", 318, -2052, DECK },
	{ "park_tickets", 350.5, -2017.5, DECK },
	{ "park_things_west", 338, -2050, DECK },
	{ "park_things_east", 432, -2050, DECK },
	{ "park_pier_end", 380, -2050, DECK },
	{ "ride_carousel", 423.5, -2027.5, DECK },
	{ "ride_tower", 450.25, -2028.75, DECK, "ride_tower_far" },
	{ "ride_ship", 421.5, -2074.75, DECK },
	{ "ride_bumper", 448.25, -2074.5, DECK },
	{ "ride_wheel", 389.8, -2028.5, DECK, "ride_wheel_far" },
	{ "coaster_1", 283, -2058, 16, "coaster_1_far" },
	{ "coaster_2", 206, -2070, 36, "coaster_2_far" },
	{ "coaster_3", 206, -2057, 27, "coaster_3_far" },
	{ "coaster_4", 266, -2052, 20, "coaster_4_far" },
	{ "coaster_5", 293, -2028, 13, "coaster_5_far" },
	{ "coaster_6", 237, -2004, 15, "coaster_6_far" },
	{ "coaster_7", 203, -2019, 12, "coaster_7_far" },
	{ "coaster_8", 274, -2027, 10, "coaster_8_far" },
}

local PALM = 649
local PALMS = {
	{ 330, -2027 }, { 345, -2034.5 }, { 330, -2062 }, { 343, -2074 }, { 330, -2078 },
	{ 406, -2023 }, { 437, -2039 }, { 428.5, -2053 }, { 446, -2054 }, { 411.5, -2052.5 },
}

local LAMPS = {
	{ 322.5, -2016 }, { 336, -2016 }, { 358, -2021.5 }, { 326, -2027 }, { 340, -2027 }, { 333, -2040 }, { 347, -2042 }, { 326, -2054 },
	{ 340, -2054 }, { 347, -2063 }, { 326, -2070 }, { 336, -2070 }, { 322.5, -2086 }, { 334, -2086 }, { 346, -2086 },
	{ 403, -2015.5 }, { 418, -2014 }, { 437.5, -2014 }, { 460.5, -2015 }, { 436.8, -2028 }, { 406.5, -2030 }, { 406.5, -2044 },
	{ 421, -2048 }, { 437, -2048 }, { 453, -2048 }, { 461.5, -2056 }, { 413, -2058 }, { 434, -2061 }, { 434, -2075 }, { 413, -2087 },
	{ 434, -2087 }, { 461.5, -2087 },
}
local GATE_BALLS = { { 358.65, -2008, 19.35 }, { 381.75, -2008, 19.35 } }
local LAMP_HEIGHT = 4.55
local MAX_GLOWS, GLOW_DISTANCE = 14, 130 -- the game shows only a limited number of glowing lights
local MAX_LIGHTS, LIGHT_DISTANCE = 6, 45

local textures
local models = {}
local shaders = {}

---- Models

-- Returns the ID of the new model.
function Park.loadModel(file, isFar)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(FOLDER .. file .. ".dff"), engineLoadCOL(FOLDER .. file .. ".col")
	if not model or not shape or not collision or not textures then
		outputDebugString("[Fun Pier] The model " .. file .. " couldn't be loaded.", 1)
		return false
	end
	table.insert(models, model)
	engineImportTXD(textures, model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model)
	if isFar then
		engineSetModelLODDistance(model, FAR_VIEW_DISTANCE, true)
	else
		engineSetModelLODDistance(model, VIEW_DISTANCE)
	end
	return model
end

local function placeModel(file, x, y, z, farFile)
	local model = Park.loadModel(file)
	local object = model and createObject(model, x, y, z)
	if not object then
		return
	end
	setElementFrozen(object, true)
	setObjectBreakable(object, false)
	local farModel = farFile and Park.loadModel(farFile, true)
	local farObject = farModel and createObject(farModel, x, y, z, 0, 0, 0, true)
	if farObject then
		setElementCollisionsEnabled(farObject, false)
		setLowLODElement(object, farObject)
	end
end

local function loadShaders()
	for texture, file in pairs({ fp_neon = "neon", fp_bulbs = "bulbs" }) do
		-- 10: goes before the shader of the lighting resource, which wants to have every texture
		local shader = dxCreateShader("park/" .. file .. ".fx", 10, 0, false, "world,object")
		if shader then
			engineApplyShaderToWorldTexture(shader, texture)
			shaders[file] = shader
		end
	end
end

local function build()
	textures = engineLoadTXD(FOLDER .. "funpier.txd")
	for _, thing in ipairs(OLD_THINGS) do
		removeWorldModel(thing[1], thing[5] or 3, thing[2], thing[3], thing[4])
	end
	loadShaders()
	for _, model in ipairs(MODELS) do
		placeModel(unpack(model))
		coroutine.yield()
	end
	for _, place in ipairs(PALMS) do
		local palm = createObject(PALM, place[1], place[2], DECK + 0.75, 0, 0, (place[1] * 37 + place[2] * 91) % 360)
		if palm then
			setElementFrozen(palm, true)
			setObjectBreakable(palm, false)
		end
	end
	coroutine.yield()
	RideView.load()
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	local builder = coroutine.create(build)
	local timer
	timer = setTimer(function()
		local isFine, message = coroutine.resume(builder)
		if not isFine then
			outputDebugString("[Fun Pier] " .. tostring(message), 1)
		end
		if coroutine.status(builder) == "dead" then
			killTimer(timer)
		end
	end, LOADING_INTERVAL, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, thing in ipairs(OLD_THINGS) do
		restoreWorldModel(thing[1], thing[5] or 3, thing[2], thing[3], thing[4])
	end
	for _, model in ipairs(models) do
		engineFreeModel(model)
	end
end)

-- Nobody can hurt the people who work here.
addEventHandler("onClientPedDamage", resourceRoot, function()
	if getElementData(source, "park:person") then
		cancelEvent()
	end
end)

---- The lamps at night: the nearest ones glow and light up the people below them

local glows, lights = {}, {}

function Park.isNight()
	local hour = getTime()
	return hour >= 20 or hour < 6
end

local function setNumber(list, number, create)
	while #list < number do
		table.insert(list, create())
	end
	while #list > number do
		destroyElement(table.remove(list))
	end
end

local places = {}
for _, lamp in ipairs(LAMPS) do
	table.insert(places, { lamp[1], lamp[2], DECK + LAMP_HEIGHT, isLamp = true })
end
for _, ball in ipairs(GATE_BALLS) do
	table.insert(places, ball)
end

local function updateLamps()
	local x, y, z = getCameraMatrix()
	local isNight = Park.isNight()
	if shaders.neon then
		dxSetShaderValue(shaders.neon, "brightness", isNight and 1 or 0.85)
	end
	local near = {}
	if isNight and getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0 then
		for _, place in ipairs(places) do
			place.distance = getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3])
			if place.distance < GLOW_DISTANCE then
				table.insert(near, place)
			end
		end
		table.sort(near, function(a, b) return a.distance < b.distance end)
	end
	setNumber(glows, math.min(#near, MAX_GLOWS), function()
		return createMarker(0, 0, 0, "corona", 1.5, 255, 214, 150, 70)
	end)
	for index, glow in ipairs(glows) do
		setElementPosition(glow, near[index][1], near[index][2], near[index][3])
	end
	local lit = {}
	for _, place in ipairs(near) do
		if place.isLamp and place.distance < LIGHT_DISTANCE and #lit < MAX_LIGHTS then
			table.insert(lit, place)
		end
	end
	setNumber(lights, #lit, function()
		return createLight(0, 0, 0, 0, 11, 255, 205, 140)
	end)
	for index, light in ipairs(lights) do
		setElementPosition(light, lit[index][1], lit[index][2], lit[index][3])
	end
end
setTimer(updateLamps, 1000, 0)

---- Music: a waltz from the fairground organ

local ORGANS = { { 350.5, -2017.5, 11 }, { 423.5, -2027.5, 11 } } -- the ticket stand and the carousel
local music = {}
local isMusicOn = true

local function playMusic()
	for index, place in ipairs(ORGANS) do
		music[index] = playSound3D("park/sounds/organ.wav", place[1], place[2], place[3], true)
		if music[index] then
			setSoundVolume(music[index], 0.32)
			setSoundMinDistance(music[index], 7)
			setSoundMaxDistance(music[index], 75)
		end
	end
end
addEventHandler("onClientResourceStart", resourceRoot, playMusic)

addCommandHandler("parkmusic", function()
	isMusicOn = not isMusicOn
	if isMusicOn then
		playMusic()
	else
		for _, sound in pairs(music) do
			stopSound(sound)
		end
		music = {}
	end
	outputChatBox("The music of the Fun Pier is " .. (isMusicOn and "on." or "off."), 255, 194, 14)
end)

---- The metal detector at the entrance: a line over the whole width, for people and for cars

local LINE, FROM_X, TO_X = -2008, 359.5, 381
local FRAMES = { { 362.75, -2008, 9.4 }, { 377.25, -2008, 9.4 } }
local lastY = 0

setTimer(function()
	local x, y, z = getElementPosition(localPlayer)
	if lastY > LINE and y <= LINE and lastY - y < 20 and x > FROM_X and x < TO_X and z > 5 and z < 12 and getElementDimension(localPlayer) == 0 then
		triggerServerEvent("park:detector", resourceRoot)
	end
	lastY = y
end, 100, 0)

addEvent("park:alarm", true)
addEventHandler("park:alarm", resourceRoot, function(side)
	local x, y, z = unpack(FRAMES[side])
	local sound = playSound3D("park/sounds/alarm.wav", x, y, z)
	if sound then
		setSoundVolume(sound, 0.7)
		setSoundMaxDistance(sound, 45)
	end
	local red = createMarker(x, y, z + 0.2, "corona", 1.2, 255, 30, 30, 160)
	setTimer(destroyElement, 1500, 1, red)
end)
