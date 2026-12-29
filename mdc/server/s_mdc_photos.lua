--[[
	Photos of people, that officers take with the police computer. They are files in the folder "photos", named after the ID
	of the character. Somebody without a photo has the picture of their skin.
]]

local MAX_SIZE = 90000 -- bytes
local MAX_DISTANCE = 12 -- metres between the officer and the person
local SPEED = 400000 -- bytes per second

local pending = {} -- [player] = the ID of the character that they take a photo of
local lastRequests = {} -- [player] = { [character] = ticks }

local function getPath(character)
	return "photos/" .. math.floor(tonumber(character) or 0) .. ".jpg"
end

-- Tells the open computers that they must load the photo again.
local function announce(character)
	for _, requests in pairs(lastRequests) do
		requests[character] = nil
	end
	Mdc.changed("photo", character)
end

function Mdc.hasPhoto(character)
	return fileExists(getPath(character))
end

function Mdc.removePhoto(character)
	if Mdc.hasPhoto(character) then
		fileDelete(getPath(character))
		announce(tonumber(character))
	end
end

local function read(character)
	local file = Mdc.hasPhoto(character) and fileOpen(getPath(character), true)
	if not file then
		return
	end
	local bytes = fileRead(file, fileGetSize(file))
	fileClose(file)
	return bytes
end

-- The photo comes with its own event, because it's bigger than an answer.
Mdc.on("photo", nil, function(player, data)
	local character = tonumber(data.id) or 0
	local requests = lastRequests[player] or {}
	lastRequests[player] = requests
	if requests[character] and getTickCount() - requests[character] < 1000 then
		return true
	end
	requests[character] = getTickCount()
	local bytes = read(character)
	if bytes then
		triggerLatentClientEvent(player, "mdc:photo", SPEED, false, resourceRoot, character, bytes)
	end
	return true
end)

local function isNear(player, person)
	local x, y, z = getElementPosition(player)
	return getElementInterior(player) == getElementInterior(person) and getElementDimension(player) == getElementDimension(person)
		and getDistanceBetweenPoints3D(x, y, z, getElementPosition(person)) < MAX_DISTANCE
end

-- Returns the player to take a photo of.
Mdc.on("startPhoto", "canSeeWarrants", function(player, data)
	local character = tonumber(data.id) or 0
	local person = exports.global:getPlayerFromCharacterID(character)
	if not isElement(person) or not isNear(player, person) then
		return nil, "This person must stand near you for a photo."
	elseif person == player then
		return nil, "Somebody else must take the photo of you."
	elseif getPedOccupiedVehicle(person) then
		return nil, "This person must get out of the vehicle first."
	end
	pending[player] = character
	return { person = person }
end)

addEvent("mdc:savePhoto", true)
addEventHandler("mdc:savePhoto", resourceRoot, function(bytes)
	local player = client
	local character = player and pending[player]
	if not character then
		return
	end
	pending[player] = nil
	local access = Mdc.getAccess(player)
	if not access or not access.group.canSeeWarrants then
		return
	elseif type(bytes) ~= "string" or #bytes > MAX_SIZE or bytes:sub(1, 3) ~= "\255\216\255" then -- not a JPEG
		return outputChatBox("The photo could not be saved.", player, 255, 0, 0)
	end
	local path = getPath(character)
	if fileExists(path) then
		fileDelete(path)
	end
	local file = fileCreate(path)
	if not file then
		return outputChatBox("The photo could not be saved.", player, 255, 0, 0)
	end
	fileWrite(file, bytes)
	fileClose(file)
	Mdc.log(player, "took a photo of character " .. character)
	announce(character)
	triggerClientEvent(player, "mdc:photoSaved", resourceRoot, character)
end)

addEventHandler("onPlayerQuit", root, function()
	pending[source], lastRequests[source] = nil, nil
end)
