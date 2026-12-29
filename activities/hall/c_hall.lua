--[[
	The room of the hall, the sign above the door and the music. All of it is only there once a scripter has used /setuphall.
	The pins are in bowling/c_bowling_view.lua.
]]

local FOLDER = "hall/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local VIEW_DISTANCE = 300
local PARTS = {
	-- file, position from the front left corner, hasGlass
	{ "hall_room", 15, 17, 0 },
	{ "hall_things", 15, 17, 0 },
	{ "hall_glow", 15, 17, 2, true },
}
local MUSIC = "hall/sounds/music.wav"
local MUSIC_VOLUME = 0.22
local DOOR_VOLUME, DOOR_DISTANCE = 0.12, 18 -- what one hears of it on the street
local SIGN_HEIGHTS = { 2.9, 2.3, 1.6 } -- above the middle of the player

local TEXTURES = FOLDER .. "hall.txd"

local textures = {}
local models = {}
local room = {}
local sign
local music, doorMusic
local isMuted, isQuiet = false, false

-- Nobody can hurt the people who work here
addEventHandler("onClientPedDamage", resourceRoot, function()
	if getElementData(source, "hall:person") then
		cancelEvent()
	end
end)

local function getModel(name, hasGlass, folder, textureFile)
	if models[name] then
		return models[name]
	end
	folder, textureFile = folder or FOLDER, textureFile or TEXTURES
	textures[textureFile] = textures[textureFile] or engineLoadTXD(textureFile)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(folder .. name .. ".dff"), engineLoadCOL(folder .. name .. ".col")
	if not textures[textureFile] or not model or not shape or not collision then
		outputDebugString("[HALL] The model " .. name .. " couldn't be loaded.", 1)
		return nil
	end
	engineImportTXD(textures[textureFile], model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, hasGlass == true)
	engineSetModelLODDistance(model, VIEW_DISTANCE)
	models[name] = model
	return model
end

local function place(name, x, y, z, rotation, interior, dimension, hasGlass, folder, textureFile)
	local model = getModel(name, hasGlass, folder, textureFile)
	local object = model and createObject(model, x, y, z, 0, 0, rotation)
	if object then
		setElementInterior(object, interior)
		setElementDimension(object, dimension)
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
	end
	return object
end

-- Something small in the hall that moves and that nobody can touch
function Hall.placeThing(name, x, y, z, folder, textureFile)
	local object = place(name, x, y, z, 0, Hall.INTERIOR, Hall.DIMENSION, false, folder, textureFile)
	if object then
		setElementCollisionsEnabled(object, false)
	end
	return object
end

-- True while the player is in the hall and the room is there
function Hall.isThere()
	return room[1] ~= nil and Hall.isInside(localPlayer)
end

local function stopMusic()
	if isElement(music) then
		stopSound(music)
	end
	music = nil
end

local function show()
	local data = getElementData(resourceRoot, "hall:place")
	if type(data) ~= "table" then
		return
	end
	if not room[1] then
		for _, part in ipairs(PARTS) do
			local name, x, y, z, hasGlass = unpack(part)
			table.insert(room, place(name, Hall.X + x, Hall.Y + y, Hall.Z + z, 0, Hall.INTERIOR, Hall.DIMENSION, hasGlass) or nil)
		end
	end
	if isElement(sign) then
		destroyElement(sign)
	end
	if isElement(doorMusic) then
		stopSound(doorMusic)
	end
	local door = data.door
	local x, y, z, rotation = unpack(data.sign)
	sign = place("hall_sign", x, y, z, rotation, door[5], door[6], true)
	doorMusic = playSound3D(MUSIC, door[1], door[2], door[3] + 1, true)
	if doorMusic then
		setElementInterior(doorMusic, door[5])
		setElementDimension(doorMusic, door[6])
		setSoundMaxDistance(doorMusic, DOOR_DISTANCE)
		setSoundMinDistance(doorMusic, 2)
		setSoundVolume(doorMusic, DOOR_VOLUME)
	end
end
addEventHandler("onClientResourceStart", resourceRoot, show)
addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if key == "hall:place" and source == resourceRoot then
		show()
	end
end)

setTimer(function()
	local isThere = Hall.isThere()
	if isThere and not music and not isMuted then
		music = playSound(MUSIC, true) or nil
		if music then
			setSoundVolume(music, isQuiet and 0 or MUSIC_VOLUME)
		end
	elseif not isThere and music then
		stopMusic()
	end
end, 500, 0)

-- While the player hears something else, like an arcade game
function Hall.setQuiet(new)
	isQuiet = new
	if isElement(music) then
		setSoundVolume(music, isQuiet and 0 or MUSIC_VOLUME)
	end
end

function Hall.isMuted()
	return isMuted
end

-- Everyone decides for themselves if the music plays
function Hall.toggleMusic()
	isMuted = not isMuted
	if isMuted then
		stopMusic()
	end
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, model in pairs(models) do
		engineFreeModel(model)
	end
end)

---- A wall for the sign, behind the scripter who builds the hall

addEvent("hall:measure", true)
addEventHandler("hall:measure", resourceRoot, function()
	local x, y, z = getElementPosition(localPlayer)
	local _, _, rotation = getElementRotation(localPlayer)
	local angle = math.rad(rotation)
	local forwardX, forwardY = -math.sin(angle), math.cos(angle)
	for _, height in ipairs(SIGN_HEIGHTS) do
		local isHit, hitX, hitY, hitZ, _, normalX, normalY = processLineOfSight(x, y, z + height, x - forwardX * 6, y - forwardY * 6, z + height,
			true, false, false, true, false)
		if isHit and normalX and math.sqrt(normalX ^ 2 + normalY ^ 2) > 0.5 then
			local length = math.sqrt(normalX ^ 2 + normalY ^ 2)
			normalX, normalY = normalX / length, normalY / length
			if normalX * forwardX + normalY * forwardY > 0 then
				triggerServerEvent("hall:measured", resourceRoot, { hitX + normalX * 0.12, hitY + normalY * 0.12, hitZ, math.deg(math.atan2(-normalX, normalY)) % 360 })
				return
			end
		end
	end
	triggerServerEvent("hall:measured", resourceRoot, { x - forwardX * 0.8, y - forwardY * 0.8, z + SIGN_HEIGHTS[1], rotation })
end)
