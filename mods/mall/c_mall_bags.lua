--[[
	Makes the bags: MallBags.create(number, look, isInShop) returns an object. The models have no color, shaders give each
	object the colors of its look. isInShop: it's in a lit room, so at night it's brighter than one on the street.
]]

MallBags = {}

local FILES = "mall/files/"
local VIEW_DISTANCE = 60
local BRIGHTNESS, NIGHT_SHOP_BRIGHTNESS = 0.74, 1.12 -- the models are darker at night
local MAINS = { "vm_bag_canvas", "vm_bag_grain", "vm_bag_quilt", "vm_bag_nylon", "vm_bag_chevron" }
local WHITE = { 255, 255, 255 }
local DARK_MARK = 0.3
local TRAVEL_BAG = Mall.BAGS[1]
local PATTERN_SIZE = 256
local FLOWERS = { -- in the pattern of the canvas: which one, its size, and where (in quarters of the picture)
	{ 1, 36, { { 0, 0 }, { 2, 2 }, { 4, 0 }, { 0, 4 }, { 4, 4 } } },
	{ 2, 51, { { 3, 1 }, { 1, 3 } } },
	{ 3, 47, { { 2, 0 }, { 0, 2 }, { 2, 4 }, { 4, 2 } } },
}
local EMBLEM = 54

local models = {}
local textures
local shaders = {} -- by what they do, as text: { shader, isInShop }
local pictures = {} -- "pattern" and "crocodile"
local shopBrightness = BRIGHTNESS

local function drawPattern()
	dxDrawRectangle(0, 0, PATTERN_SIZE, PATTERN_SIZE, tocolor(0, 0, 0))
	local quarter = PATTERN_SIZE / 4
	for _, place in ipairs({ { 1, 1 }, { 3, 3 } }) do
		MallTools.drawLogo(TRAVEL_BAG.store, place[1] * quarter - EMBLEM / 2, place[2] * quarter - EMBLEM / 2, EMBLEM, EMBLEM, WHITE)
	end
	for _, flower in ipairs(FLOWERS) do
		local size = flower[2]
		for _, place in ipairs(flower[3]) do
			dxDrawImageSection(place[1] * quarter - size / 2, place[2] * quarter - size / 2, size, size, (flower[1] - 1) * 64, 0, 64, 64, pictures.flowers)
		end
	end
end

local function updatePattern()
	pictures.flowers = pictures.flowers or dxCreateTexture(FILES .. "flowers.png", "argb", true, "clamp")
	MallTools.getLogo(TRAVEL_BAG.store)
	local old = pictures.pattern
	pictures.pattern = pictures.flowers and MallTools.drawTexture(PATTERN_SIZE, PATTERN_SIZE, drawPattern, "wrap") or nil
	return old
end

-- The canvas with the logo in it. ink: { r, g, b } of the pattern, tint: of the rest
function MallBags.getPattern()
	if not pictures.pattern then
		updatePattern()
	end
	return pictures.pattern
end

local function getCrocodile()
	pictures.crocodile = pictures.crocodile or dxCreateTexture(FILES .. "bag-croc.jpg", "argb", true, "wrap")
	return pictures.crocodile
end

local function setColor(shader, name, color, factor)
	factor = (factor or 1) / 255
	dxSetShaderValue(shader, name, color[1] * factor, color[2] * factor, color[3] * factor)
end

-- One shader for all bags that need the same. setUp(shader) is called for a new one.
local function getShader(file, key, isInShop, setUp)
	key = file .. "|" .. key .. "|" .. tostring(isInShop)
	if not shaders[key] then
		local shader = MallTools.createPictureShader(file)
		if not shader then
			return
		end
		dxSetShaderValue(shader, "brightness", isInShop and shopBrightness or BRIGHTNESS)
		setUp(shader)
		shaders[key] = { shader = shader, isInShop = isInShop, setUp = setUp }
	end
	return shaders[key].shader
end

local function getTintShader(color, isInShop)
	return getShader("bag.fx", table.concat(color, ","), isInShop, function(shader)
		setColor(shader, "tint", color)
	end)
end

local function getMainShader(bag, look, isInShop)
	if look.isCrocodile then
		return getShader("bag-pattern.fx", "crocodile" .. bag.key .. table.concat(look[2], ","), isInShop, function(shader)
			dxSetShaderValue(shader, "gPicture", getCrocodile())
			dxSetShaderValue(shader, "scale", bag.scale)
			setColor(shader, "tint", { 0, 0, 0 })
			setColor(shader, "ink", look[2], 1.1)
		end)
	elseif bag == TRAVEL_BAG and MallBags.getPattern() then
		local ink = look.pattern or look[4]
		return getShader("bag-pattern.fx", table.concat(look[2], ",") .. "/" .. table.concat(ink, ","), isInShop, function(shader)
			dxSetShaderValue(shader, "gPicture", MallBags.getPattern())
			setColor(shader, "tint", look[2])
			setColor(shader, "ink", ink)
		end)
	end
	return getTintShader(look[2], isInShop)
end

local function getMarkShader(bag, look, isInShop)
	local boutique = Mall.BOUTIQUES[bag.store]
	if not MallTools.getLogo(bag.store) then
		return -- without a logo the bag has none
	end
	return getShader("bag-picture.fx", bag.key .. table.concat(look[4], ","), isInShop, function(shader)
		local logo = MallTools.getLogo(bag.store)
		if logo then
			dxSetShaderValue(shader, "gPicture", logo.texture)
			dxSetShaderValue(shader, "part", unpack(boutique.mark or { 0, 0, 1, 1 }))
			dxSetShaderValue(shader, "isInk", logo.isInk and 1 or 0)
			setColor(shader, "ink", look[4], boutique.isMarkDark and DARK_MARK or 1)
		end
	end)
end

local function getModel(bag)
	if models[bag.model] == nil then
		textures = textures or engineLoadTXD("mall/models/bags.txd")
		models[bag.model] = MallTools.loadModel(bag.model, textures, { isSeeThrough = true, distance = VIEW_DISTANCE }) or false
	end
	return models[bag.model]
end

function MallBags.create(number, lookNumber, isInShop, x, y, z, angle)
	local bag = Mall.BAGS[number]
	local look = bag and Mall.getLook(number, lookNumber)
	local model = look and getModel(bag)
	local object = model and MallTools.placeModel(model, x or 0, y or 0, z or 0, angle)
	if not object then
		return
	end
	setElementCollisionsEnabled(object, false)

	local function paint(shader, texture)
		if shader then
			engineApplyShaderToWorldTexture(shader, texture, object)
		end
	end
	local plain = getTintShader(look[2], isInShop)
	for _, texture in ipairs(MAINS) do
		paint(texture == bag.main and getMainShader(bag, look, isInShop) or plain, texture)
	end
	paint(getTintShader(look[3], isInShop), "vm_bag_trim")
	paint(getTintShader(look[4], isInShop), "vm_bag_metal")
	paint(getTintShader(look[4], isInShop), "vm_bag_chain")
	paint(getTintShader(WHITE, isInShop), "vm_bag_web")
	paint(getTintShader(WHITE, isInShop), "vm_bag_inside")
	paint(getTintShader(WHITE, isInShop), "vm_bag_plate")
	paint(getMarkShader(bag, look, isInShop), "vm_bag_mark")
	return object
end

-- How dark the models are now: 0 = day, 1 = night. The game changes that from 6 to 7 and from 20 to 21 o'clock.
function MallBags.getNight()
	local hour, minute = getTime()
	if hour == 6 then
		return 1 - minute / 60
	elseif hour == 20 then
		return minute / 60
	end
	return (hour < 6 or hour > 20) and 1 or 0
end

function MallBags.getShopBrightness()
	return BRIGHTNESS + (NIGHT_SHOP_BRIGHTNESS - BRIGHTNESS) * MallBags.getNight()
end

setTimer(function()
	local brightness = MallBags.getShopBrightness()
	if brightness ~= shopBrightness then
		shopBrightness = brightness
		for _, entry in pairs(shaders) do
			if entry.isInShop then
				dxSetShaderValue(entry.shader, "brightness", brightness)
			end
		end
	end
end, 2000, 0)

-- "mall:bagsChanged" says that all bags have to be made again, because they have a logo now.
addEvent("mall:bagsChanged", false)
addEventHandler("mall:picturesChanged", resourceRoot, function(name)
	for _, bag in ipairs(Mall.BAGS) do
		if name == Mall.getPictureName(bag.store) then
			local old = bag == TRAVEL_BAG and pictures.pattern and updatePattern()
			for _, entry in pairs(shaders) do
				entry.setUp(entry.shader)
			end
			if old then
				destroyElement(old)
			end
			triggerEvent("mall:bagsChanged", resourceRoot, bag.store)
		end
	end
end)
