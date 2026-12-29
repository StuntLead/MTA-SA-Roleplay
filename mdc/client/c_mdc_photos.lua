--[[
	The pictures of people: the photo that an officer took, or the picture of their skin. And taking a photo: the camera of the
	game looks at the face, and what it sees is sent to the server as a small JPEG.
]]

local HEIGHT, RATIO = 352, 10 / 11 -- of a photo in pixels, and its width compared to the height
local QUALITY = 80
local MAX_TURN = 60 -- degrees to the side
local DISTANCE, VIEW = 1.05, 38 -- metres in front of the face, and the field of view
local HEAD = 8 -- the bone
local MAX_WAIT = 8000 -- for the server to save the photo
local COLORS = UI.COLORS

local photos = {} -- [ID of a character] = texture, or false while it's loading
local skins = {} -- [skin] = texture, or false if there is none
local session -- while a photo is taken: { person, id, turn, source, isTaking }
local screenWidth, screenHeight = guiGetScreenSize()

---- Showing

local function getPhoto(id)
	if photos[id] == nil then
		photos[id] = false
		Mdc.ask("photo", { id = id })
	end
	return photos[id]
end

addEvent("mdc:photo", true)
addEventHandler("mdc:photo", resourceRoot, function(id, bytes)
	if Mdc.isOpen() then
		photos[id] = dxCreateTexture(bytes, "argb", true, "clamp") or false
	end
end)

local function getSkin(skin)
	if skins[skin] == nil then
		local path = (":account/img/%03d.png"):format(skin)
		skins[skin] = fileExists(path) and dxCreateTexture(path, "argb", true, "clamp") or false
	end
	return skins[skin]
end

function Mdc.forgetPhoto(id)
	if photos[id] then
		destroyElement(photos[id])
	end
	photos[id] = nil
end

function Mdc.forgetPhotos()
	for id in pairs(photos) do
		Mdc.forgetPhoto(id)
	end
	for skin, texture in pairs(skins) do
		if texture then
			destroyElement(texture)
		end
		skins[skin] = nil
	end
end

-- person needs id, skin and hasPhoto. The height comes from the width, and is returned.
function Mdc.drawPhoto(person, x, y, width)
	local height = width / RATIO
	UI.rectangle(x, y, width, height, { 74, 90, 114 })
	UI.rectangle(x, y + height * 0.55, width, height * 0.45, { 62, 76, 98 })
	local photo = person.hasPhoto and getPhoto(person.id)
	if photo then
		UI.image(photo, x, y, width, height)
		return height
	end
	local skin = getSkin(person.skin)
	if skin then
		local pictureWidth, pictureHeight = dxGetMaterialSize(skin)
		local size = width * pictureHeight / pictureWidth -- the shoulders fill the whole width
		UI.image(skin, x, y + height - size, width, size)
	else
		UI.icon(Mdc.ICONS.person, x + width * 0.2, y + height * 0.2, width * 0.6, { 150, 165, 188 })
	end
	return height
end

---- Taking a photo

local function stop(id)
	if not session then
		return
	end
	removeEventHandler("onClientPreRender", root, session.look)
	removeEventHandler("onClientHUDRender", root, session.capture)
	removeEventHandler("onClientRender", root, session.draw)
	removeEventHandler("onClientKey", root, session.press)
	if isElement(session.source) then
		destroyElement(session.source)
	end
	session = nil
	setCameraTarget(localPlayer)
	showCursor(false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
	if id then
		Mdc.reopenAt = id
		triggerServerEvent("mdc:start", resourceRoot)
	end
end

local function look()
	local person = session.person
	if not isElement(person) or not isElementStreamedIn(person) or isPedDead(localPlayer) then
		return stop()
	elseif session.isSent and getTickCount() - session.isSent > MAX_WAIT then
		return stop(session.id)
	end
	local x, y, z = getPedBonePosition(person, HEAD)
	local _, _, heading = getElementRotation(person)
	heading = math.rad(heading + session.turn)
	setCameraMatrix(x - math.sin(heading) * DISTANCE, y + math.cos(heading) * DISTANCE, z + 0.02, x, y, z - 0.03, 0, VIEW)
end

-- Before the texts and the HUD are drawn over the picture
local function capture()
	if not session.isTaking or not session.source then
		return
	end
	local id = session.id
	dxUpdateScreenSource(session.source, true)
	local width, height = dxGetMaterialSize(session.source)
	local photoWidth = math.floor(HEIGHT * RATIO)
	local pixels = dxGetTexturePixels(session.source, math.floor((width - photoWidth) / 2), math.floor((height - HEIGHT) / 2), photoWidth, HEIGHT)
	local bytes = pixels and dxConvertPixels(pixels, "jpeg", QUALITY)
	if not bytes then
		outputChatBox("The photo didn't work. Turn on \"Allow screen upload\" in the settings of MTA, in the tab Advanced.", 255, 155, 155)
		return stop(id)
	end
	playSoundFrontEnd(14)
	triggerLatentServerEvent("mdc:savePhoto", 400000, false, resourceRoot, bytes)
	session.isTaking, session.isSent = false, getTickCount()
end

local function draw()
	local height = screenHeight * 0.72
	local width = height * RATIO
	local x, y = (screenWidth - width) / 2, (screenHeight - height) / 2
	local dark = tocolor(8, 10, 14, 205)
	dxDrawRectangle(0, 0, screenWidth, y, dark)
	dxDrawRectangle(0, y + height, screenWidth, screenHeight - y - height, dark)
	dxDrawRectangle(0, y, x, height, dark)
	dxDrawRectangle(x + width, y, screenWidth - x - width, height, dark)
	local line = tocolor(255, 255, 255, 200)
	dxDrawRectangle(x - 2, y - 2, width + 4, 2, line)
	dxDrawRectangle(x - 2, y + height, width + 4, 2, line)
	dxDrawRectangle(x - 2, y, 2, height, line)
	dxDrawRectangle(x + width, y, 2, height, line)

	local text = "Enter or left mouse button: take the photo  |  Left / Right arrow: turn  |  Backspace: cancel"
	if session.isSent then
		local age = getTickCount() - session.isSent
		dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(255, 255, 255, math.max(0, 255 - age * 0.7)))
		text = "Saving the photo..."
	end
	dxDrawText(session.name, 0, 0, screenWidth, y, tocolor(230, 235, 242), 1.6, "default-bold", "center", "center")
	dxDrawText(text, 0, y + height, screenWidth, screenHeight, tocolor(230, 235, 242), 1.3, "default-bold", "center", "center")
end

local function press(key, isPressed)
	if not isPressed or isChatBoxInputActive() or isConsoleActive() or session.isSent then
		return
	elseif key == "enter" or key == "mouse1" then
		session.isTaking = true
	elseif key == "backspace" or key == "escape" then
		cancelEvent()
		stop(session.id)
	elseif key == "arrow_l" or key == "arrow_r" then
		session.turn = math.max(-MAX_TURN, math.min(MAX_TURN, session.turn + (key == "arrow_l" and -10 or 10)))
	end
end

addEvent("mdc:photoSaved", true)
addEventHandler("mdc:photoSaved", resourceRoot, function(id)
	stop(id)
end)

-- person: the file of somebody who stands near the player
function Mdc.takePhoto(person)
	Mdc.ask("startPhoto", { id = person.id }, function(result, problem)
		if not result then
			return Mdc.notify(problem, true)
		end
		Mdc.close()
		stop()
		-- The photo is cut out of the middle, so the picture is as big as the frame on the screen.
		local height = math.floor(HEIGHT / 0.72)
		session = {
			person = result.person, id = person.id, name = person.name, turn = 0, look = look, capture = capture, draw = draw, press = press,
			source = dxCreateScreenSource(math.floor(height * screenWidth / screenHeight), height),
		}
		setElementData(localPlayer, "exclusiveGUI", true, false)
		showCursor(true) -- it also keeps the player from walking away
		addEventHandler("onClientPreRender", root, look)
		addEventHandler("onClientHUDRender", root, capture)
		addEventHandler("onClientRender", root, draw)
		addEventHandler("onClientKey", root, press)
	end)
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	stop()
end)
