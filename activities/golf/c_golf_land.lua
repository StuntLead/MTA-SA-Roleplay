--[[
	The island: its models, palms and furniture (g_golf_data.lua), the flags and the cups. It appears by itself.
]]

GolfLand = { flags = {} } -- [hole] = the flag

local FOLDER = "golf/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE, FAR_VIEW_DISTANCE = 300, 1300
local TREE_DISTANCE = 290 -- the palms of the game can be seen from further away, but only near the island
local NEAR = 450
local LOADING_INTERVAL = 50
local FLAG, FLAG_SIZE = 2993, 2.4
local SMALL_FLAG_SIZE = 1.1

local textures
local treeModels = {}
local isNear = false

local function loadModel(name, isFar)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(FOLDER .. name .. ".dff"), engineLoadCOL(FOLDER .. name .. ".col")
	if not textures or not model or not shape or not collision then
		outputDebugString("[Golf] The model " .. name .. " couldn't be loaded.", 1)
		return nil
	end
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

local function placeObject(model, x, y, z, rotation, size)
	local object = createObject(model, x, y, z, 0, 0, rotation or 0)
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
		if size and size ~= 1 then
			setObjectScale(object, size)
		end
	end
	return object
end

local function placePart(name, x, y, z, farName)
	local model = loadModel(name)
	local object = model and placeObject(model, x, y, z)
	local farModel = object and farName and loadModel(farName, true)
	local farObject = farModel and createObject(farModel, x, y, z, 0, 0, 0, true)
	if farObject then
		setElementCollisionsEnabled(farObject, false)
		setLowLODElement(object, farObject)
	end
end

local function placeFlag(x, y, z, size, cup)
	if cup then
		local object = placeObject(cup, x, y, z + 0.012)
		if object then
			setElementCollisionsEnabled(object, false)
		end
	end
	local flag = placeObject(FLAG, x, y, z - 0.02, 215, size)
	if flag then
		setElementCollisionsEnabled(flag, false)
	end
	return flag
end

local function build()
	textures = engineLoadTXD(FOLDER .. "golf.txd")
	for _, part in ipairs(Golf.MODELS) do
		placePart(unpack(part))
		coroutine.yield()
	end
	local cup = loadModel("golf_cup")
	for hole, data in ipairs(Golf.HOLES) do
		GolfLand.flags[hole] = placeFlag(data.cup[1], data.cup[2], data.cup[3], FLAG_SIZE, cup)
	end
	for _, place in ipairs(Golf.PRACTICE_CUPS) do
		placeFlag(place[1], place[2], Golf.getHeight(place[1], place[2]), SMALL_FLAG_SIZE, cup)
	end
	for _, target in ipairs(Golf.TARGETS) do
		placeFlag(target[1], target[2], Golf.getHeight(target[1], target[2]), FLAG_SIZE * 1.3)
	end
	coroutine.yield()
	for index, thing in ipairs(Golf.THINGS) do
		placeObject(unpack(thing))
		if index % 25 == 0 then
			coroutine.yield()
		end
	end
	for index, tree in ipairs(Golf.TREES) do
		placeObject(unpack(tree))
		treeModels[tree[1]] = true
		if index % 25 == 0 then
			coroutine.yield()
		end
	end
end

-- True while the player is at the island, for everything that isn't needed elsewhere
function GolfLand.isNear()
	return isNear
end

local function setTreeDistance(isFar)
	for model in pairs(treeModels) do
		if isFar then
			engineSetModelLODDistance(model, TREE_DISTANCE)
		else
			engineResetModelLODDistance(model)
		end
	end
end

setTimer(function()
	local x, y = getElementPosition(localPlayer)
	local isThere = Golf.isOnIsland(x, y, NEAR) and getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0
	if isThere ~= isNear and next(treeModels) then
		isNear = isThere
		setTreeDistance(isNear)
	end
end, 1000, 0)

addEventHandler("onClientResourceStart", resourceRoot, function()
	if not Golf.loadGround() then
		outputDebugString("[Golf] The ground couldn't be read.", 1)
	end
	local builder = coroutine.create(build)
	local timer
	timer = setTimer(function()
		local isFine, message = coroutine.resume(builder)
		if not isFine then
			outputDebugString("[Golf] " .. tostring(message), 1)
		end
		if coroutine.status(builder) == "dead" then
			killTimer(timer)
		end
	end, LOADING_INTERVAL, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	setTreeDistance(false)
end)
