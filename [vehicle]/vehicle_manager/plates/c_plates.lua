--[[
	Draws the number plates that were placed in /vehlib, with the real number of each vehicle, in the look of the game.
]]

local FILES = "plates/"
local FADE_START, FADE_END = 45, 65 -- metres from the camera
local UPDATE_INTERVAL = 500
local KEEP_TIME = 20000 -- ms that the picture of a number stays when no vehicle with it is near
local NIGHT, INSIDE, LAMP, STUDIO = 0.42, 0.85, 0.8, 0.95 -- how bright the plates are, 1 is a sunny day

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-."
local LETTER_WIDTH, LETTER_HEIGHT, LETTERS_PER_ROW = 64, 160, 13 -- in letters.png
local SPACE = 0.5 -- of a letter

local BOOT_DOOR, BOOT_COMPONENT, IS_GONE = 1, "boot_dummy", 4
local BUMPERS, BUMPER_IS_GONE = { front = 5, rear = 6 }, 3

local places = {} -- by model
local shown = {} -- what is near: { vehicle, side, place, picture }
local pictures = {} -- by shape and number: { shape, text, texture, isTarget, usedAt }
local preview -- { vehicle, places } of the tool in /vehlib

local sin, cos, rad = math.sin, math.cos, math.rad

---- The picture of a number

local function drawPicture(picture)
	local shape = VehiclePlates.SHAPES[picture.shape]
	dxDrawImage(0, 0, shape.width, shape.height, FILES .. shape.file)
	local left, top, width, height, letterWidth = unpack(shape.letters)
	local count = 0
	for letter in picture.text:gmatch(".") do
		count = count + (letter == " " and SPACE or 1)
	end
	letterWidth = math.min(letterWidth, width / count)
	local x = left + (width - count * letterWidth) / 2
	for letter in picture.text:gmatch(".") do
		local index = letter ~= " " and LETTERS:find(letter, 1, true)
		if index then
			local column, row = (index - 1) % LETTERS_PER_ROW, math.floor((index - 1) / LETTERS_PER_ROW)
			dxDrawImageSection(x, top, letterWidth, height, column * LETTER_WIDTH, row * LETTER_HEIGHT, LETTER_WIDTH, LETTER_HEIGHT, FILES .. "letters.png")
		end
		x = x + letterWidth * (letter == " " and SPACE or 1)
	end
end

-- As a texture it looks better from far away, and it stays when the game is minimized.
local function createTexture(picture)
	local shape = VehiclePlates.SHAPES[picture.shape]
	local target = dxCreateRenderTarget(shape.width, shape.height, false)
	if not target then
		return
	end
	dxSetRenderTarget(target, true)
	drawPicture(picture)
	dxSetRenderTarget()
	local pixels = dxGetTexturePixels(target)
	local file = pixels and dxConvertPixels(pixels, "jpeg", 95)
	local texture = file and dxCreateTexture(file, "dxt1", true, "clamp")
	if texture then
		destroyElement(target)
	end
	picture.texture, picture.isTarget = texture or target, not texture
end

local function getPicture(shape, text)
	local key = shape .. ":" .. text
	pictures[key] = pictures[key] or { shape = shape, text = text }
	pictures[key].usedAt = getTickCount()
	return pictures[key]
end

local function removePicture(key)
	if pictures[key].texture then
		destroyElement(pictures[key].texture)
	end
	pictures[key] = nil
end

-- One in each frame, so that a full car park doesn't stop the game for a moment.
addEventHandler("onClientRender", root, function()
	for _, picture in pairs(pictures) do
		if not picture.texture then
			return createTexture(picture)
		end
	end
end)

addEventHandler("onClientRestore", root, function()
	for _, picture in pairs(pictures) do
		if picture.isTarget then
			destroyElement(picture.texture)
			picture.texture = nil
		end
	end
end)

---- Where a plate is

-- In the space of the vehicle: the middle, what is right and up for somebody who looks at the plate, where it points to,
-- its width and height.
function VehiclePlates.getFrame(place, side)
	local direction, turn, lean = side == "rear" and -1 or 1, rad(place.turn), rad(place.lean)
	local flatX, flatY = -direction * sin(turn), direction * cos(turn)
	local up = { -flatX * sin(lean), -flatY * sin(lean), cos(lean) }
	local normal = { flatX * cos(lean), flatY * cos(lean), sin(lean) }
	local right = { up[2] * normal[3] - up[3] * normal[2], up[3] * normal[1] - up[1] * normal[3], up[1] * normal[2] - up[2] * normal[1] }
	local shape = VehiclePlates.SHAPES[place.shape]
	return { middle = { place.x, place.y, place.z }, right = right, up = up, normal = normal, width = place.width, height = place.width * shape.height / shape.width }
end

local function rotate(y, z, angle)
	return y * cos(angle) - z * sin(angle), y * sin(angle) + z * cos(angle)
end

-- The plate moves with the open boot lid. A lid goes up and a tailgate goes down, both away from the vehicle.
local function openWithBoot(vehicle, frame)
	local _, hingeY, hingeZ = getVehicleComponentPosition(vehicle, BOOT_COMPONENT, "root")
	local angle = getVehicleComponentRotation(vehicle, BOOT_COMPONENT, "parent")
	if not hingeY or not angle then
		return frame
	end
	angle = rad(math.min(angle % 360, 360 - angle % 360))
	local y, z = frame.middle[2] - hingeY, frame.middle[3] - hingeZ
	local upY, upZ = rotate(y, z, -angle)
	local downY, downZ = rotate(y, z, angle)
	if downY < upY - 0.001 then
		upY, upZ, angle = downY, downZ, -angle
	end
	local function turn(vector)
		local newY, newZ = rotate(vector[2], vector[3], -angle)
		return { vector[1], newY, newZ }
	end
	return {
		middle = { frame.middle[1], hingeY + upY, hingeZ + upZ }, right = frame.right, up = turn(frame.up), normal = turn(frame.normal),
		width = frame.width, height = frame.height,
	}
end

local function isPartGone(vehicle, side, part)
	if part == "boot" then
		return getVehicleDoorState(vehicle, BOOT_DOOR) == IS_GONE
	end
	return part == "bumper" and getVehiclePanelState(vehicle, BUMPERS[side]) == BUMPER_IS_GONE
end

---- What is near

-- Whether this player sees a Modloader vehicle for this model. Everybody can turn them off with F4.
function VehiclePlates.isModelReplaced(model)
	return getResourceFromName("modloader") and exports.modloader:isVehicleModelReplaced(model) == true or false
end

local function add(vehicle, vehiclePlaces)
	local text = (getVehiclePlateText(vehicle) or ""):upper():match("^%s*(.-)%s*$")
	if text == "" then
		return
	end
	for _, side in ipairs(VehiclePlates.SIDES) do
		local place = vehiclePlaces[side]
		if place then
			table.insert(shown, {
				vehicle = vehicle, side = side, place = place, frame = VehiclePlates.getFrame(place, side), picture = getPicture(place.shape, text),
			})
		end
	end
end

local function update()
	shown = {}
	local isReplaced = {}
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	for _, vehicle in ipairs(next(places) and getElementsByType("vehicle", root, true) or {}) do
		local model = getElementModel(vehicle)
		local vehiclePlaces = places[model]
		if vehiclePlaces and not (preview and preview.vehicle == vehicle) and not isVehicleBlown(vehicle) and tonumber(getElementData(vehicle, "show_plate")) ~= 0 then
			local x, y, z = getElementPosition(vehicle)
			if getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ) < FADE_END + 20 then
				if isReplaced[model] == nil then
					isReplaced[model] = VehiclePlates.isModelReplaced(model)
				end
				if isReplaced[model] == vehiclePlaces.isModded then
					add(vehicle, vehiclePlaces)
				end
			end
		end
	end
	if preview and isElement(preview.vehicle) then
		add(preview.vehicle, preview.places)
	end

	local now = getTickCount()
	for key, picture in pairs(pictures) do
		if now - picture.usedAt > KEEP_TIME then
			removePicture(key)
		end
	end
end
setTimer(update, UPDATE_INTERVAL, 0)

---- Drawing

local function getDaylight()
	if LibraryStudio.isOpen() then
		return STUDIO
	elseif getElementInterior(localPlayer) > 0 then
		return INSIDE
	end
	local hour, minute = getTime()
	hour = hour + minute / 60
	local light = math.min((hour - 5) / 2, (21.5 - hour) / 2)
	return NIGHT + (1 - NIGHT) * math.max(0, math.min(1, light))
end

addEventHandler("onClientPreRender", root, function()
	if #shown == 0 then
		return
	end
	local daylight = getDaylight()
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	for _, plate in ipairs(shown) do
		local vehicle, place, texture = plate.vehicle, plate.place, plate.picture.texture
		if texture and isElement(vehicle) and isElementStreamedIn(vehicle) and not isPartGone(vehicle, plate.side, place.part) then
			local frame = preview and preview.vehicle == vehicle and VehiclePlates.getFrame(place, plate.side) or plate.frame
			if place.part == "boot" and getVehicleDoorOpenRatio(vehicle, BOOT_DOOR) > 0 then
				frame = openWithBoot(vehicle, frame)
			end
			local matrix = getElementMatrix(vehicle, false)
			local right, front, up, position = matrix[1], matrix[2], matrix[3], matrix[4]
			local function toWorld(vector)
				local x, y, z = vector[1], vector[2], vector[3]
				return x * right[1] + y * front[1] + z * up[1], x * right[2] + y * front[2] + z * up[2], x * right[3] + y * front[3] + z * up[3]
			end
			local x, y, z = toWorld(frame.middle)
			x, y, z = x + position[1], y + position[2], z + position[3]
			local normalX, normalY, normalZ = toWorld(frame.normal)
			local toCameraX, toCameraY, toCameraZ = cameraX - x, cameraY - y, cameraZ - z
			local distance = math.sqrt(toCameraX ^ 2 + toCameraY ^ 2 + toCameraZ ^ 2)
			-- Nobody can see the back of it.
			if distance < FADE_END and toCameraX * normalX + toCameraY * normalY + toCameraZ * normalZ > 0 then
				local upX, upY, upZ = toWorld(frame.up)
				local half = frame.height / 2
				local light = daylight
				if plate.side == "rear" and (getVehicleOverrideLights(vehicle) == 2 or areVehicleLightsOn(vehicle)) then
					light = math.max(light, LAMP)
				end
				local alpha = getElementAlpha(vehicle) * math.min(1, (FADE_END - distance) / (FADE_END - FADE_START))
				dxDrawMaterialLine3D(x + upX * half, y + upY * half, z + upZ * half, x - upX * half, y - upY * half, z - upZ * half, texture, frame.width,
					tocolor(250 * light, 252 * light, 255 * light, alpha), false, x + normalX, y + normalY, z + normalZ)
			end
		end
	end
end)

---- For the tool

-- What the staff have placed on this model, if it's for the vehicle that this player sees.
function VehiclePlates.getPlaces(model)
	local vehiclePlaces = places[model]
	return vehiclePlaces and vehiclePlaces.isModded == VehiclePlates.isModelReplaced(model) and vehiclePlaces or nil
end

-- Shows these places on one vehicle instead of the saved ones. Nothing ends it.
function VehiclePlates.setPreview(vehicle, vehiclePlaces)
	preview = vehicle and { vehicle = vehicle, places = vehiclePlaces } or nil
	update()
end

addEvent("vehlib:plates:all", true)
addEventHandler("vehlib:plates:all", resourceRoot, function(allPlaces)
	places = allPlaces
	update()
end)

addEvent("vehlib:plates:changed", true)
addEventHandler("vehlib:plates:changed", resourceRoot, function(model, vehiclePlaces)
	places[model] = vehiclePlaces
	update()
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	triggerServerEvent("vehlib:plates:ready", resourceRoot)
end)
