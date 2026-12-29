-- The rooms, the doors and the people at the counters. The models are made for this place.

local FOLDER = "cityhall/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300
local EVERY_DIMENSION = -1
local DOOR_TIME = 700
local MIN_WAIT, MAX_WAIT = 700, 6000 -- until the floor is there

local ROOMS = { -- the last one is glass
	{ "ch_hall", 15, 0, 6 }, { "ch_court", 13, 18.7, 3 }, { "ch_press", 9.5, -16.7, 3 }, { "ch_council", 13, 18.2, 8 },
	{ "ch_office", 13, -16.2, 8 }, { "ch_mayor", 38, 0, 8 }, { "ch_panes", 18, 0, 6, true },
}

-- door, x and y of the hinge, rotation when closed, rotation when open
local LEAVES = {
	{ "court", 4.2, 11.2, 0, 70 }, { "court", 6.2, 11.2, 180, 110 },
	{ "press", 3, -11.2, 0, -70 }, { "press", 5, -11.2, 180, 250 },
	{ "council", 11, 11.2, 0, 70 }, { "council", 13, 11.2, 180, 110 },
	{ "office", 11, -11.2, 0, -70 }, { "office", 13, -11.2, 180, 250 },
	{ "secretary", 30.2, -1, 90, 20 }, { "secretary", 30.2, 1, -90, -20 },
	{ "mayor", 35.6, -1, 90, 20 }, { "mayor", 35.6, 1, -90, -20 },
}

local function askForJob()
	triggerEvent("onEmployment", localPlayer)
end

local function askForCard()
	triggerServerEvent("cityhall:makeIdCard", localPlayer)
end

-- A right click on them does the same, see c_ped_rightclick.lua
CityHall.PEOPLE = {
	{ name = "Jessie Smith", skin = 141, x = 11, y = -10, text = "Ask for a job", action = askForJob },
	{ name = "Ida Carder", skin = 150, x = 16.2, y = -10, text = "Get a new ID card for $5", action = askForCard },
}

local textures
local models = {}
local hall
local doors = {} -- { name, object, closed, opened, progress = 0 to 1 }
local inHouse = {} -- what is only in the City Hall itself
local wasInside = false
local isWaiting = false

---- Models

local function getModel(name, hasGlass)
	if models[name] then
		return models[name]
	end
	textures = textures or engineLoadTXD(FOLDER .. "cityhall.txd")
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(FOLDER .. name .. ".dff"), engineLoadCOL(FOLDER .. name .. ".col")
	if not textures or not model or not shape or not collision then
		outputDebugString("[CITY HALL] The model " .. name .. " couldn't be loaded.", 1)
		return
	end
	engineImportTXD(textures, model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, hasGlass == true)
	engineSetModelLODDistance(model, VIEW_DISTANCE)
	models[name] = model
	return model
end

local function place(model, x, y, z, rotation, dimension)
	x, y, z = CityHall.toWorld(x, y, z)
	local object = model and createObject(model, x, y, z, 0, 0, rotation)
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
		setElementInterior(object, CityHall.INTERIOR)
		setElementDimension(object, dimension)
	end
	return object or nil
end

---- What is only in the City Hall itself

local function furnish()
	for _, element in ipairs(inHouse) do
		destroyElement(element)
	end
	inHouse, doors = {}, {}
	local property = CityHall.getProperty()
	if not property then
		return
	end
	for _, leaf in ipairs(LEAVES) do
		local name, x, y, closed, opened = unpack(leaf)
		local object = place(getModel("ch_leaf"), x, y, CityHall.DOORS[name].z - 1, closed, property)
		if object then
			table.insert(inHouse, object)
			table.insert(doors, { name = name, object = object, closed = closed, opened = opened, progress = 0 })
		end
	end
	for _, person in ipairs(CityHall.PEOPLE) do
		local x, y, z = CityHall.toWorld(person.x, person.y, 1)
		local ped = createPed(person.skin, x, y, z, 0)
		if ped then
			setElementInterior(ped, CityHall.INTERIOR)
			setElementDimension(ped, property)
			setElementFrozen(ped, true)
			setElementData(ped, "talk", 1, false)
			setElementData(ped, "name", person.name, false)
			table.insert(inHouse, ped)
		end
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	for _, room in ipairs(ROOMS) do
		local object = place(getModel(room[1], room[5]), room[2], room[3], room[4], 0, EVERY_DIMENSION)
		hall = hall or object
	end
	furnish()
end)

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if source == resourceRoot and key == "cityhall:property" then
		furnish()
	end
end)

---- Doors

function CityHall.isDoorOpen(name)
	local open = getElementData(resourceRoot, "cityhall:doors")
	return type(open) == "table" and open[name] == true
end

local function ease(value)
	return value * value * (3 - 2 * value)
end

local function moveDoors(elapsed)
	for _, door in ipairs(doors) do
		local target = CityHall.isDoorOpen(door.name) and 1 or 0
		if door.progress ~= target then
			local step = elapsed / DOOR_TIME
			door.progress = target == 1 and math.min(1, door.progress + step) or math.max(0, door.progress - step)
			setElementRotation(door.object, 0, 0, door.closed + (door.opened - door.closed) * ease(door.progress))
		end
	end
end

---- Coming in

-- A dark screen until the floor is there
local function waitForFloor()
	if isWaiting or not hall or isElementStreamedIn(hall) then
		return
	end
	isWaiting = true
	local start = getTickCount()
	fadeCamera(false, 0)
	setElementFrozen(localPlayer, true)
	setTimer(function()
		local time = getTickCount() - start
		if not CityHall.isInside(localPlayer) or time >= MAX_WAIT or time >= MIN_WAIT and isElementStreamedIn(hall) then
			killTimer(sourceTimer)
			isWaiting = false
			setElementFrozen(localPlayer, false)
			fadeCamera(true, 0.6)
		else
			setElementFrozen(localPlayer, true) -- the object-system ends it too early
		end
	end, 100, 0)
end

addEventHandler("onClientPreRender", root, function(elapsed)
	local isInside = getElementData(localPlayer, "loggedin") == 1 and CityHall.isInside(localPlayer)
	if isInside and not wasInside then
		waitForFloor()
	end
	wasInside = isInside
	if isInside then
		moveDoors(elapsed)
	end
end)

-- Who falls through the floor comes back to the front door.
setTimer(function()
	if wasInside and not isWaiting and not isElementFrozen(localPlayer) then
		local _, _, z = CityHall.toLocal(getElementPosition(localPlayer))
		if z < -4 then
			triggerServerEvent("cityhall:fell", resourceRoot)
		end
	end
end, 1500, 0)

addEvent("cityhall:gavel", true)
addEventHandler("cityhall:gavel", resourceRoot, function()
	local x, y, z = CityHall.toWorld(unpack(CityHall.JUDGE))
	local sound = playSound3D("cityhall/gavel.wav", x, y, z)
	if sound then
		setElementInterior(sound, CityHall.INTERIOR)
		setElementDimension(sound, getElementDimension(localPlayer))
		setSoundMinDistance(sound, 8)
		setSoundMaxDistance(sound, 45)
	end
end)
