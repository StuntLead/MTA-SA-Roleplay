--[[
	What several client files of the mall need: loading models, drawing pictures and logos, windows.
]]

MallTools = {}

local FILES, MODELS, CACHE = "mall/files/", "mall/models/", "mall/cache/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local LOGO_SIZE = 1024 -- pixels, a bigger logo only costs memory
local INK_BRIGHTNESS = 70 -- a logo without a background that is darker than this can have any color

local models = {}
local fonts = {}
local logos = {} -- by store: { path, texture, background, isInk }
local logoShader
local cursors = {} -- who needs the cursor

---- Models

-- options: isSeeThrough, distance = how far away it can be seen. Returns the new model, or nothing.
function MallTools.loadModel(file, textures, options)
	local model = engineRequestModel("object", BASE_MODEL)
	local shape, collision = engineLoadDFF(MODELS .. file .. ".dff"), engineLoadCOL(MODELS .. file .. ".col")
	if not model or not shape or not collision or not textures then
		outputDebugString("[Verona Mall] The model " .. file .. " couldn't be loaded.", 1)
		return
	end
	table.insert(models, model)
	engineImportTXD(textures, model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model, options.isSeeThrough == true)
	engineSetModelLODDistance(model, options.distance)
	return model
end

function MallTools.placeModel(model, x, y, z, angle)
	local object = createObject(model, x, y, z, 0, 0, angle or 0)
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
	end
	return object
end

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, model in ipairs(models) do
		engineFreeModel(model)
	end
end)

---- Drawing

function MallTools.getFont(size)
	fonts[size] = fonts[size] or dxCreateFont(FILES .. "Anton.ttf", size) or "default-bold"
	return fonts[size]
end

function MallTools.toUpper(text)
	return utf8 and utf8.upper and utf8.upper(text) or text:upper()
end

-- The text as big as it fits
function MallTools.drawText(text, x, y, width, height, color, size, alignX)
	local font = MallTools.getFont(size)
	local scale = math.min(1, width / math.max(1, dxGetTextWidth(text, 1, font)))
	dxDrawText(text, x, y, x + width, y + height, color, scale, font, alignX or "center", "center")
end

-- Draws something and returns it as a texture. That looks better from far away than what it's drawn on, and it stays when
-- the game is minimized. address: "clamp", or "wrap" for a pattern.
function MallTools.drawTexture(width, height, draw, address)
	local target = dxCreateRenderTarget(width, height, false)
	if not target then
		return
	end
	dxSetRenderTarget(target, true)
	draw()
	dxSetRenderTarget()
	local pixels = dxGetTexturePixels(target)
	local picture = pixels and dxConvertPixels(pixels, "jpeg", 95)
	local texture = picture and dxCreateTexture(picture, "argb", true, address or "clamp")
	if not texture then
		return target
	end
	destroyElement(target)
	return texture
end

function MallTools.createPictureShader(file, texture)
	-- The priority puts it before the shaders of the lighting resource
	local shader = dxCreateShader(FILES .. file, 10, 0, false, "world,object")
	if shader and texture then
		engineApplyShaderToWorldTexture(shader, texture)
	end
	return shader
end

---- Logos

local function getLogoShader()
	logoShader = logoShader or dxCreateShader(FILES .. "logo.fx")
	return logoShader
end

-- A logo with a background of its own keeps it. One without gets a white or a black one, whatever it's better to see on.
-- Returns the background and whether the logo is ink: only dark, without a background.
local function getBackground(texture)
	local pixels = dxGetTexturePixels(texture)
	local width, height = dxGetMaterialSize(texture)
	if not pixels then
		return tocolor(255, 255, 255), false
	end
	local r, g, b, a = dxGetPixelColor(pixels, 1, 1)
	if a and a > 250 then
		return tocolor(r, g, b), false
	end
	local sum, count, brightest = 0, 0, 0
	for column = 1, 24 do
		for row = 1, 12 do
			r, g, b, a = dxGetPixelColor(pixels, math.floor(width * (column - 0.5) / 24), math.floor(height * (row - 0.5) / 12))
			if a and a > 128 then
				sum, count = sum + r + g + b, count + 3
				brightest = math.max(brightest, r, g, b)
			end
		end
	end
	return count > 0 and sum / count > 150 and tocolor(16, 16, 18) or tocolor(250, 250, 250), count > 0 and brightest < INK_BRIGHTNESS
end

-- Makes a very big logo smaller and keeps the small one for the next time.
local function loadLogo(path)
	local smallPath = CACHE .. path:match("([^/]+)%.%w+$") .. "-small.png"
	if fileExists(smallPath) then
		return dxCreateTexture(smallPath, "argb", true, "clamp")
	end
	local big = dxCreateTexture(path, "argb", true, "clamp")
	if not big then
		return
	end
	local width, height = dxGetMaterialSize(big)
	local scale = LOGO_SIZE / math.max(width, height)
	local shader = scale < 1 and getLogoShader()
	local target = shader and dxCreateRenderTarget(math.ceil(width * scale), math.ceil(height * scale), true)
	if not target then
		return big
	end
	dxSetRenderTarget(target, true)
	dxSetBlendMode("overwrite")
	dxSetShaderValue(shader, "gPicture", big)
	dxSetShaderValue(shader, "part", 0, 0, 1, 1)
	dxSetShaderValue(shader, "isInk", 0)
	dxDrawImage(0, 0, math.ceil(width * scale), math.ceil(height * scale), shader)
	dxSetBlendMode("blend")
	dxSetRenderTarget()
	local pixels = dxGetTexturePixels(target)
	local picture = pixels and dxConvertPixels(pixels, "png")
	local texture = picture and dxCreateTexture(picture, "argb", true, "clamp")
	destroyElement(target)
	if not texture then
		return big
	end
	destroyElement(big)
	local file = fileCreate(smallPath)
	if file then
		fileWrite(file, picture)
		fileClose(file)
	end
	return texture
end

-- The logo of a store: { texture, background, isInk }, or nothing without a picture. Loading a big one draws, so load it
-- before drawing something with it into a texture.
function MallTools.getLogo(number)
	local path = Mall.pictures[Mall.getPictureName(number)] or Mall.STORES[number].defaultPicture
	local logo = logos[number]
	if logo and logo.path ~= path then
		destroyElement(logo.texture)
		logos[number], logo = nil, nil
	end
	if path and not logo then
		local texture = loadLogo(path)
		if texture then
			logo = { path = path, texture = texture }
			logo.background, logo.isInk = getBackground(texture)
			logos[number] = logo
		end
	end
	return logo
end

-- Draws a logo as big as it fits. ink: its color { r, g, b }, if it can have any. part: left, top, right, bottom from 0 to 1.
-- Returns false if there is none.
function MallTools.drawLogo(number, x, y, width, height, ink, part)
	local logo, shader = MallTools.getLogo(number), getLogoShader()
	if not logo or not shader then
		return false
	end
	part = part or { 0, 0, 1, 1 }
	local logoWidth, logoHeight = dxGetMaterialSize(logo.texture)
	logoWidth, logoHeight = logoWidth * (part[3] - part[1]), logoHeight * (part[4] - part[2])
	local scale = math.min(width / logoWidth, height / logoHeight)
	logoWidth, logoHeight = logoWidth * scale, logoHeight * scale
	dxSetShaderValue(shader, "gPicture", logo.texture)
	dxSetShaderValue(shader, "part", unpack(part))
	dxSetShaderValue(shader, "isInk", ink and logo.isInk and 1 or 0)
	if ink then
		dxSetShaderValue(shader, "ink", ink[1] / 255, ink[2] / 255, ink[3] / 255)
	end
	dxDrawImage(x + (width - logoWidth) / 2, y + (height - logoHeight) / 2, logoWidth, logoHeight, shader)
	return true
end

-- A new picture has come: name, or nothing for all
addEvent("mall:picturesChanged", false)
addEventHandler("mall:picturesChanged", resourceRoot, function(name)
	for number, logo in pairs(logos) do
		if name == Mall.getPictureName(number) then
			destroyElement(logo.texture)
			logos[number] = nil
		end
	end
end)

---- Windows

function MallTools.createWindow(width, height, title)
	local screenWidth, screenHeight = guiGetScreenSize()
	local window = guiCreateWindow((screenWidth - width) / 2, (screenHeight - height) / 2, width, height, title, false)
	guiWindowSetSizable(window, false)
	return window
end

function MallTools.onClick(element, handler)
	addEventHandler("onClientGUIClick", element, function(button)
		if button == "left" then
			handler()
		end
	end, false)
end

-- The cursor is shown for as long as one of the windows needs it.
function MallTools.setCursor(window, isNeeded)
	cursors[window] = isNeeded or nil
	showCursor(next(cursors) ~= nil)
end

function MallTools.formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end
