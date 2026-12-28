--[[
	The hospital and the fire station are models of our own. They are loaded and put on the map here, on every client,
	once a scripter has built them with /setuplses.
]]

local FOLDER = "buildings/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300
local GARAGE_DOOR = 10154

local BUILDINGS = {
	-- file, textures, position, interior, dimension
	{ "fire_station", "lsfd", 1247, -1250, 12.6, 0, 0 },
	{ "fire_station_rooms", "lsfd", 1237, -1252, 12.6, 0, 0 },
	{ "fire_station_yard", "lsfd", 1262, -1255, 12.6, 0, 0 },
	{ "fire_station_glass", "lsfd", 1247, -1250, 12.6, 0, 0, hasGlass = true },
	{ "hospital_front", "hospital_outside", 1180, -1330, 13.0, 0, 0 },
	{ "hospital_back", "hospital_outside", 1144, -1330, 12.6, 0, 0 },
	{ "hospital_roof", "hospital_outside", 1161, -1316, 30.5, 0, 0 },
	{ "hospital_ground", "hospital", 1142, -1373, 1010, Hospital.INTERIOR, Hospital.DIMENSION },
	{ "hospital_first", "hospital", 1142, -1373, 1020, Hospital.INTERIOR, Hospital.DIMENSION },
	{ "hospital_basement", "hospital", 1142, -1378, 1000, Hospital.INTERIOR, Hospital.DIMENSION },
	{ "hospital_glass", "hospital", 1142, -1373, 1010, Hospital.INTERIOR, Hospital.DIMENSION, hasGlass = true },
}

-- Nobody can hurt the people who work here.
addEventHandler("onClientPedDamage", resourceRoot, function()
	cancelEvent()
end)

local isLoaded = false
local models = {}
local doorShader

local function loadBuilding(building, textures)
	local file, textureFile, x, y, z, interior, dimension = unpack(building)
	textures[textureFile] = textures[textureFile] or engineLoadTXD(FOLDER .. textureFile .. ".txd")
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(FOLDER .. file .. ".dff"), engineLoadCOL(FOLDER .. file .. ".col")
	if not model or not shape or not collision or not textures[textureFile] then
		outputDebugString("[LSES] The building " .. file .. " couldn't be loaded.", 1)
		return false
	end
	table.insert(models, model)
	engineImportTXD(textures[textureFile], model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, building.hasGlass == true)
	engineSetModelLODDistance(model, VIEW_DISTANCE)

	local object = createObject(model, x, y, z)
	if not object then
		return false
	end
	setElementInterior(object, interior)
	setElementDimension(object, dimension)
	setElementFrozen(object, true)
	setObjectBreakable(object, false)
	return true
end

-- THE RED GARAGE DOORS

local function isGarageDoor(element)
	return getElementType(element) == "object" and getElementModel(element) == GARAGE_DOOR
		and tostring(getElementData(element, "gate:description") or ""):find("Fire Station: Garage door", 1, true) == 1
end

local function paintDoor(element)
	if isLoaded and isGarageDoor(element) then
		if not doorShader then
			local picture = dxCreateTexture("buildings/images/lsfd_door.png", "dxt1", true, "clamp")
			doorShader = picture and dxCreateShader("buildings/door.fx", 0, 0, false, "object")
			if not doorShader then
				return
			end
			dxSetShaderValue(doorShader, "picture", picture)
		end
		engineApplyShaderToWorldTexture(doorShader, "*", element)
	end
end

local function updateDoorLight()
	if doorShader then
		local hour, minute = getTime()
		local noon = math.abs(hour + minute / 60 - 13) -- hours away from the brightest time
		dxSetShaderValue(doorShader, "light", math.max(0.35, math.min(0.68, 1 - noon * 0.058)))
	end
end

addEventHandler("onClientElementStreamIn", root, function()
	paintDoor(source)
end)

local function build()
	if isLoaded or not LSES.isBuilt() then
		return
	end
	isLoaded = true
	local textures = {}
	for _, building in ipairs(BUILDINGS) do
		loadBuilding(building, textures)
	end
	for _, object in ipairs(getElementsByType("object", root, true)) do
		paintDoor(object)
	end
	setTimer(updateDoorLight, 5000, 0)
	triggerEvent("lses:built", resourceRoot)
end

addEvent("lses:built", false)
addEventHandler("onClientResourceStart", resourceRoot, build)
addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if source == resourceRoot and key == "lses:built" then
		build()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, model in ipairs(models) do
		engineFreeModel(model)
	end
end)
