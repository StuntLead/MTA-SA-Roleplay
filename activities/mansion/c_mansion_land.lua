--[[
	The mansion itself: the flat hill, the models, the palms and the furniture (g_mansion_data.lua). It appears by itself.
]]

MansionLand = { models = {} } -- [file] = the ID of the model

local FOLDER = "mansion/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE, ROOM_DISTANCE, FAR_VIEW_DISTANCE = 300, 210, 1300
local LOADING_INTERVAL = 50
local HILL = { { 13756, "hollyhil04a", true }, { 13757, "hollyhil05", true }, { 13879, "lod_hollyhil04a" } }
local PINE = { 656, 3, 1376.8, -775.9, 91.7 } -- a tree of the old hill
local SAFE = 2332 -- the server places it
local FAR = { "ma_far", 1355, -750, 92 }
local MOVED = { "ma_leafa", "ma_leafb", "ma_leafc", "ma_gate", "ma_bookcase", "ma_curtains", "ma_fall" } -- others place them

local textures

local function warn(name)
	outputDebugString("[Mansion] The model " .. name .. " couldn't be loaded.", 1)
end

local function loadModel(name, kind)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(FOLDER .. name .. ".dff"), engineLoadCOL(FOLDER .. name .. ".col")
	if not textures or not model or not shape or not collision then
		warn(name)
		return nil
	end
	engineImportTXD(textures, model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, kind == "glass")
	if kind == "far" then
		engineSetModelLODDistance(model, FAR_VIEW_DISTANCE, true)
	else
		engineSetModelLODDistance(model, kind == "rooms" and ROOM_DISTANCE or VIEW_DISTANCE)
	end
	MansionLand.models[name] = model
	return model
end

function MansionLand.place(model, x, y, z, rotation, size)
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

local function flattenHill()
	for _, part in ipairs(HILL) do
		local model, name, hasCollision = unpack(part)
		local shape = engineLoadDFF(FOLDER .. name .. ".dff")
		local collision = hasCollision and engineLoadCOL(FOLDER .. name .. ".col")
		if not shape or hasCollision and not collision then
			warn(name)
			return
		end
		if collision then
			engineReplaceCOL(collision, model)
		end
		engineReplaceModel(shape, model)
	end
	removeWorldModel(unpack(PINE))
end

local function placeList(list)
	for index, thing in ipairs(list) do
		if thing[1] ~= SAFE then
			MansionLand.place(unpack(thing))
		end
		if index % 25 == 0 then
			coroutine.yield()
		end
	end
end

local function build()
	flattenHill()
	coroutine.yield()
	textures = engineLoadTXD(FOLDER .. "mansion.txd")
	local shell
	for _, part in ipairs(Mansion.MODELS) do
		local name, x, y, z, kind = unpack(part)
		local model = loadModel(name, kind)
		local object = model and MansionLand.place(model, x, y, z)
		if name == "ma_shell" then
			shell = object
		end
		coroutine.yield()
	end
	local portal = loadModel("ma_portal")
	if portal then
		MansionLand.place(portal, Mansion.PORTAL.x, Mansion.PORTAL.y, Mansion.PORTAL.z, Mansion.PORTAL.rotation)
	end
	for _, name in ipairs(MOVED) do
		loadModel(name)
	end
	MansionDoors.build()
	coroutine.yield()
	local farModel = loadModel(FAR[1], "far")
	local far = farModel and createObject(farModel, FAR[2], FAR[3], FAR[4], 0, 0, 0, true)
	if far and shell then
		FarModels.link(shell, far)
	end
	createWater(1346, -784, 91.75, 1396, -784, 91.75, 1346, -758, 91.75, 1396, -758, 91.75)
	placeList(Mansion.TREES)
	placeList(Mansion.THINGS)
	MansionEffects.start()
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	-- who is already here must not fall through the floor while it loads
	local isHeld = Mansion.isThere(localPlayer) and not isElementFrozen(localPlayer) and not getPedOccupiedVehicle(localPlayer)
	if isHeld then
		setElementFrozen(localPlayer, true)
	end
	local builder = coroutine.create(build)
	local timer
	timer = setTimer(function()
		local isFine, message = coroutine.resume(builder)
		if not isFine then
			outputDebugString("[Mansion] " .. tostring(message), 1)
		end
		if coroutine.status(builder) == "dead" then
			killTimer(timer)
			if isHeld then
				setElementFrozen(localPlayer, false)
			end
		end
	end, LOADING_INTERVAL, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	restoreWorldModel(unpack(PINE))
end)
