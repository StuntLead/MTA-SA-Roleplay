--[[
	The building in Rodeo: the front on the street, the rooms, the doors that move, and the people who work there.
	The way in and out is a door with the E key, see c_prompt.lua. The models are made for this place.
]]

local FOLDER = "models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300
local BLIP = 52
local FRONT = { 555, -1506.2, 20 }
local ROOMS = { { "bk_hall", 11, -3, 4 }, { "bk_back", 24, 6, 2 }, { "bk_panes", 12, 2, 3, true } } -- the last one is glass
local PALM = 625
local OLD_PALMS = { { 557.1, -1523.81, 14.38 }, { 556.21, -1516.78, 14.34 }, { 556.21, -1500.39, 14.34 }, { 557.1, -1490.02, 14.2 } }
local PALMS = { { 555.7, -1520.2, 14.34 }, { 555.7, -1492.2, 14.34 } }
local PLANT, PLANTS = 2811, { { 0.7, 8.4 }, { 0.7, -8.4 }, { 21.4, 8.4 }, { 1.5, 9.9 }, { 23, 12.5 } }

-- name, model, x, y, rotation when closed, rotation when open, time to open
local LEAVES = {
	{ "vault", "bk_vdoor", 29, 6.6, 0, 100, 5200 },
	{ "lounge", "bk_leaf", 6.6, 9.15, 0, 70, 700 },
	{ "lounge", "bk_leaf", 8.6, 9.15, 180, 110, 700 },
	{ "staff", "bk_leaf", 22.2, -8.3, 90, 20, 700 },
	{ "staff", "bk_leaf", 22.2, -6.3, -90, -20, 700 },
	{ "grille", "bk_grille", 36.6, 7.95, 0, 80, 1400 },
}
local TALKERS = { ["Jonathan Smith"] = true, ["Maxime Du Trieux"] = true } -- the ones that a right click knows, see gatekeepers-system
local MIN_WAIT, MAX_WAIT = 700, 5000 -- until the floor is there

local textures, models = {}, {}
local doors = {} -- { name, object, closed, opened, time, progress = 0 to 1 }
local hall

---- Models

-- folder and file: where the model and its textures are, if they aren't the ones of the bank
function Bank.getModel(name, hasGlass, folder, file)
	if models[name] then
		return models[name]
	end
	folder, file = folder or FOLDER, file or "bank.txd"
	textures[file] = textures[file] or engineLoadTXD(folder .. file)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(folder .. name .. ".dff"), engineLoadCOL(folder .. name .. ".col")
	if not textures[file] or not model or not shape or not collision then
		outputDebugString("[BANK] The model " .. name .. " couldn't be loaded.", 1)
		return
	end
	engineImportTXD(textures[file], model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, hasGlass == true)
	engineSetModelLODDistance(model, VIEW_DISTANCE)
	models[name] = model
	return model
end
local getModel = Bank.getModel

-- interior and dimension: nothing for the street
function Bank.placeObject(model, x, y, z, rotation, interior, dimension)
	local object = model and createObject(model, x, y, z, 0, 0, rotation or 0)
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
		if interior then
			setElementInterior(object, interior)
			setElementDimension(object, dimension)
		end
	end
	return object or nil
end
local place = Bank.placeObject

function Bank.placePed(person, x, y, z, interior, dimension)
	local ped = createPed(person.skin, x, y, z, person.rotation)
	setElementInterior(ped, interior)
	setElementDimension(ped, dimension)
	setElementFrozen(ped, true)
	setElementData(ped, "talk", TALKERS[person.name] and 1 or nil, false)
	setElementData(ped, "name", person.name, false)
end

local function placeInside(model, x, y, z, rotation)
	x, y, z = Bank.toWorld(x, y, z)
	return place(model, x, y, z, rotation, Bank.INTERIOR, Bank.DIMENSION)
end

local function build()
	for _, palm in ipairs(OLD_PALMS) do
		removeWorldModel(PALM, 2, palm[1], palm[2], palm[3])
	end
	place(getModel("bk_front"), FRONT[1], FRONT[2], FRONT[3])
	for _, palm in ipairs(PALMS) do
		place(PALM, palm[1], palm[2], palm[3])
	end
	createBlip(Bank.STREET[1], Bank.STREET[2], Bank.STREET[3], BLIP, 2, 255, 255, 255, 255, 0, 500)

	for _, room in ipairs(ROOMS) do
		local object = placeInside(getModel(room[1], room[5]), room[2], room[3], room[4])
		hall = hall or object
	end
	for _, plant in ipairs(PLANTS) do
		placeInside(PLANT, plant[1], plant[2], 0)
	end
	for _, leaf in ipairs(LEAVES) do
		local name, model, x, y, closed, opened, time = unpack(leaf)
		table.insert(doors, { name = name, object = placeInside(getModel(model), x, y, 0, closed), closed = closed, opened = opened, time = time, progress = 0 })
	end

	for _, person in ipairs(Bank.PEDS) do
		Bank.placePed(person, person.x, person.y, person.z, person.interior, person.dimension)
	end
end
addEventHandler("onClientResourceStart", resourceRoot, build)

addEventHandler("onClientPedDamage", resourceRoot, cancelEvent) -- nobody can hurt the people who work here

---- Doors

function Bank.isDoorOpen(name)
	local open = getElementData(resourceRoot, "bank:doors")
	return type(open) == "table" and open[name] == true
end

local function ease(value)
	return value * value * (3 - 2 * value)
end

addEventHandler("onClientPreRender", root, function(elapsed)
	if getElementDimension(localPlayer) ~= Bank.DIMENSION then
		return
	end
	for _, door in ipairs(doors) do
		local target = Bank.isDoorOpen(door.name) and 1 or 0
		if door.progress ~= target and door.object then
			local step = elapsed / door.time
			door.progress = target == 1 and math.min(1, door.progress + step) or math.max(0, door.progress - step)
			setElementRotation(door.object, 0, 0, door.closed + (door.opened - door.closed) * ease(door.progress))
		end
	end
end)

---- In and out

-- A dark screen until the floor is there. floor: the object to wait for, or nothing
function Bank.arrive(floor)
	local start = getTickCount()
	fadeCamera(false, 0)
	setElementFrozen(localPlayer, true)
	setTimer(function()
		local time = getTickCount() - start
		local isReady = time >= MIN_WAIT and (not floor or isElementStreamedIn(floor))
		if isReady or time >= MAX_WAIT then
			killTimer(sourceTimer)
			setElementFrozen(localPlayer, false)
			setCameraTarget(localPlayer)
			fadeCamera(true, 0.6)
		else
			setElementFrozen(localPlayer, true) -- the object-system ends it too early
		end
	end, 100, 0)
end

addEvent("bank:moved", true)
addEventHandler("bank:moved", resourceRoot, function(isInside)
	Bank.arrive(isInside and hall)
end)

-- Who falls through the floor comes back to the street.
setTimer(function()
	if Bank.isInside(localPlayer) and not isElementFrozen(localPlayer) then
		local _, _, z = getElementPosition(localPlayer)
		if z < Bank.ORIGIN[3] - 5 then
			triggerServerEvent("bank:door", resourceRoot, false)
		end
	end
end, 2000, 0)

-- From other resources, after a click on a ped that makes cards
addEvent("bank-system:bankerInteraction", true)
addEventHandler("bank-system:bankerInteraction", root, function(ped)
	triggerServerEvent("bank:visit", resourceRoot, "counter", isElement(ped) and not isElementLocal(ped) and ped or nil, "cards")
end)
