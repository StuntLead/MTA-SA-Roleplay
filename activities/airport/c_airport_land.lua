--[[
	The airport itself: the cut hills, the models, the palms and the furniture (g_airport_data.lua). It appears by itself.
]]

AirportLand = { models = {} } -- [file] = the ID of the model

local FOLDER = "airport/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE, ROOM_DISTANCE, FAR_VIEW_DISTANCE = 300, 210, 1500
local LOADING_INTERVAL = 50
local MOVED = { "va_leaf", "va_leafglass", "va_hdoor", "va_gate", "va_stairs", "va_carpet", "va_roll", "va_sock" } -- others place them

local textures

local function warn(name)
	outputDebugString("[VIP Airport] The model " .. name .. " couldn't be loaded.", 1)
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
	AirportLand.models[name] = model
	return model
end

-- Places an object in the system of the airport
function AirportLand.place(model, u, v, z, rotation, size)
	local x, y = VipAirport.toWorld(u, v)
	return MansionLand.place(model, x, y, z, (rotation or 0) + VipAirport.ANGLE, size)
end

local function cutHills()
	for _, part in ipairs(VipAirport.HILLS) do
		local model, name, hasCollision = unpack(part)
		local shape = engineLoadDFF(FOLDER .. name .. ".dff")
		local collision = hasCollision and engineLoadCOL(FOLDER .. name .. ".col")
		if not shape or hasCollision and not collision then
			warn(name)
		else
			if collision then
				engineReplaceCOL(collision, model)
			end
			engineReplaceModel(shape, model)
		end
	end
	for _, thing in ipairs(VipAirport.REMOVED) do
		removeWorldModel(unpack(thing))
	end
end

local function placeList(list)
	for index, thing in ipairs(list) do
		AirportLand.place(unpack(thing))
		if index % 25 == 0 then
			coroutine.yield()
		end
	end
end

local function build()
	cutHills()
	coroutine.yield()
	textures = engineLoadTXD(FOLDER .. "airport.txd")
	coroutine.yield()
	local placed = {}
	for _, part in ipairs(VipAirport.MODELS) do
		local name, u, v, z, kind = unpack(part)
		local model = loadModel(name, kind)
		placed[name] = model and AirportLand.place(model, u, v, z)
		coroutine.yield()
	end
	for _, name in ipairs(MOVED) do
		loadModel(name, name == "va_leafglass" and "glass" or nil)
	end
	AirportDoors.build()
	coroutine.yield()
	for _, part in ipairs(VipAirport.FAR) do
		local name, u, v, z, near = unpack(part)
		local model = loadModel(name, "far")
		local x, y = VipAirport.toWorld(u, v)
		local far = model and createObject(model, x, y, z, 0, 0, VipAirport.ANGLE, true)
		if far and placed[near] then
			FarModels.link(placed[near], far)
		end
		coroutine.yield()
	end
	placeList(VipAirport.TREES)
	placeList(VipAirport.THINGS)
	AirportLights.start()
	AirportBoard.start()
	AirportArrival.start()
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	-- who is already here must not fall through the floor while it loads
	local element = getPedOccupiedVehicle(localPlayer) or localPlayer
	local u, v, z = VipAirport.getPlace(localPlayer)
	local isHeld = VipAirport.isInWorld(localPlayer) and VipAirport.isOnPlot(u, v, z) and not isElementFrozen(element)
	if isHeld then
		setElementFrozen(element, true)
	end
	local builder = coroutine.create(build)
	local timer
	timer = setTimer(function()
		local isFine, message = coroutine.resume(builder)
		if not isFine then
			outputDebugString("[VIP Airport] " .. tostring(message), 1)
		end
		if coroutine.status(builder) == "dead" then
			killTimer(timer)
			if isHeld and isElement(element) then
				setElementFrozen(element, false)
			end
		end
	end, LOADING_INTERVAL, 0)
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, thing in ipairs(VipAirport.REMOVED) do
		restoreWorldModel(unpack(thing))
	end
end)
