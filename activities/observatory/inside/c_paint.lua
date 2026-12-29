--[[
	Walls, floors and desks out of one plain box of the game (a hangar door of Area 69). It is stretched to the size that is
	needed, and a shader paints it. Pictures and screens are very flat boxes with another shader. The offices of San
	Interglobal are made in the same way (san/building/c_paint.lua).
]]

InsidePaint = {}

local BASE_MODEL, VIEW_DISTANCE = 3095, 290
local SIZE, MIDDLE = { 9, 9, 0.552 }, { 0.0074, 0.0056, 0.2794 } -- of the box: along x, y and z
local MAX_LENGTH = 8.9 -- a box that is made bigger than it was disappears too early at the edge of the screen
local PICTURE_DEPTH = 0.015
local BALL_MODEL, BALL_RADIUS = 1598, 0.3
local FOLDER = "observatory/pictures/rooms/"
local ROOM_LIGHT = 0.55 -- the game makes everything brighter, up to two times
local PICTURE_LIGHT = 0.62
local SIGNS = 1024 -- pixels, the size of the picture with all door signs

local MATERIALS = { -- picture with its size in metres, or a colour. isFlat: no darker sides, isLamp: always bright
	marble = { 3.2, 3.2 }, marbled = { 3.2, 3.2 }, oak = { 3.2, 3.2 }, slat = { 1.6, 1.6 }, carpet = { 2, 2 }, carpetr = { 2, 2 },
	studio = { 5, 5 }, ceild = { 4.8, 4.8 },
	white = { color = { 0.93, 0.93, 0.92 } }, black = { color = { 0.07, 0.07, 0.08 } }, dark = { color = { 0.17, 0.18, 0.21 } },
	gold = { color = { 0.79, 0.64, 0.29 } }, red = { color = { 0.82, 0.15, 0.19 } }, steel = { color = { 0.72, 0.74, 0.77 } },
	deep = { color = { 0.06, 0.1, 0.22 } }, wood = { color = { 0.3, 0.17, 0.1 } },
	glow = { color = { 1, 1, 0.97 }, isFlat = true, isLamp = true }, cyan = { color = { 0.2, 0.62, 0.95 }, isFlat = true, isLamp = true },
}

local model
local textures, shaders = {}, {} -- shaders[name of the material, with "hall " before it for the star hall]
local hasFailed = false
local hallLight = 1

local function getTexture(name)
	if not textures[name] then
		for _, path in ipairs({ FOLDER .. name .. ".jpg", FOLDER .. name .. ".png", "observatory/pictures/" .. name .. ".png" }) do
			if fileExists(path) then
				textures[name] = dxCreateTexture(path, "dxt1", true, "wrap") or nil
				break
			end
		end
	end
	return textures[name]
end
InsidePaint.getTexture = getTexture

local function makeShader(file)
	local shader = dxCreateShader("observatory/shaders/" .. file .. ".fx", 0, 0, false, "object")
	if not shader and not hasFailed then
		hasFailed = true
		outputDebugString("[Observatory] The shader " .. file .. " doesn't work on this computer, so the walls look plain.", 2)
	end
	return shader or nil
end
InsidePaint.makeShader = makeShader

local function getShader(name, isHall)
	local material, key = MATERIALS[name], (isHall and "hall " or "") .. name
	if material and not shaders[key] then
		local shader = makeShader("paint")
		if not shader then
			return nil
		end
		dxSetShaderValue(shader, "picture", getTexture(material.color and "plain" or name))
		dxSetShaderValue(shader, "tile", material[1] or 1, material[2] or 1)
		dxSetShaderValue(shader, "tint", unpack(material.color or { 1, 1, 1 }))
		dxSetShaderValue(shader, "isShaded", not material.isFlat)
		dxSetShaderValue(shader, "origin", unpack(Inside.ORIGIN))
		dxSetShaderValue(shader, "light", material.isLamp and 1 or ROOM_LIGHT * (isHall and hallLight or 1))
		shaders[key] = shader
	end
	return shaders[key]
end

-- 1 is normal, the star show needs less
function InsidePaint.setHallLight(light)
	hallLight = light
	for name, material in pairs(MATERIALS) do
		if shaders["hall " .. name] then
			dxSetShaderValue(shaders["hall " .. name], "light", material.isLamp and 0.3 + 0.7 * light or ROOM_LIGHT * light)
		end
	end
end

-- The object that fills the space between two corners
local function placeBox(x0, x1, y0, y1, z0, z1)
	model = model or engineRequestModel("object", BASE_MODEL) or BASE_MODEL
	engineSetModelLODDistance(model, VIEW_DISTANCE)
	local width, depth, height = x1 - x0, y1 - y0, z1 - z0
	local x, y, z = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
	local rx, ry, sx, sy, sz = 0, 0, width / SIZE[1], depth / SIZE[2], height / SIZE[3]
	-- the thin side of the box goes to the thinnest side of the space, so that it only has to become smaller
	if width <= depth and width <= height then
		ry, sx, sz = 90, height / SIZE[1], width / SIZE[3]
		x, y, z = x - MIDDLE[3] * sz, y - MIDDLE[2] * sy, z + MIDDLE[1] * sx
	elseif depth <= width and depth <= height then
		rx, sy, sz = 90, height / SIZE[2], depth / SIZE[3]
		x, y, z = x - MIDDLE[1] * sx, y + MIDDLE[3] * sz, z - MIDDLE[2] * sy
	else
		x, y, z = x - MIDDLE[1] * sx, y - MIDDLE[2] * sy, z - MIDDLE[3] * sz
	end
	local object = InsidePaint.place(model, x, y, z, rx, ry, 0)
	if object then
		setElementCollisionsEnabled(object, false)
		setObjectScale(object, sx, sy, sz)
	end
	return object
end

---- Everything that is placed goes away together

local group = {}

function InsidePaint.keep(element)
	if element then
		table.insert(group, element)
	end
	return element or nil
end

-- A position inside of the observatory
function InsidePaint.place(model, x, y, z, rx, ry, rz)
	x, y, z = Inside.toWorld(x, y, z)
	local object = InsidePaint.keep(createObject(model, x, y, z, rx or 0, ry or 0, rz or 0))
	if object then
		setElementFrozen(object, true)
		setObjectBreakable(object, false)
		setElementInterior(object, Inside.INTERIOR)
		setElementDimension(object, getElementDimension(localPlayer))
	end
	return object
end

-- isHall: it gets dark there for the show
function InsidePaint.addBox(x0, x1, y0, y1, z0, z1, material, isHall)
	local object = placeBox(x0, x1, y0, y1, z0, z1)
	local shader = getShader(material, isHall)
	if object and shader then
		engineApplyShaderToWorldTexture(shader, "*", object)
	end
	return object
end

function InsidePaint.addBall(x, y, z, radius, material, isHall)
	local object = InsidePaint.place(BALL_MODEL, x, y, z)
	local shader = getShader(material, isHall)
	if object then
		setElementCollisionsEnabled(object, false)
		setObjectScale(object, radius / BALL_RADIUS)
		if shader then
			engineApplyShaderToWorldTexture(shader, "*", object)
		end
	end
	return object
end

--[[
	picture: { name, axis, position on the axis, middle, width, bottom, top, side that it looks to (1 or -1) }, and for a part
	of the picture: left, top, width and height in pixels. texture: nothing for the file with that name
]]
function InsidePaint.addPicture(picture, texture)
	local name, axis, position, middle, width, bottom, top, side, left, high, wide, tall = unpack(picture)
	local shader = InsidePaint.keep(makeShader("picture"))
	texture = texture or getTexture(name)
	if not shader or not texture then
		return
	end
	local isX = axis == "x"
	-- somebody who looks at it has this end on the left
	local start = middle + ((side > 0) == isX and -width / 2 or width / 2)
	local way = (middle - start) * 2
	dxSetShaderValue(shader, "picture", texture)
	dxSetShaderValue(shader, "light", PICTURE_LIGHT)
	dxSetShaderValue(shader, "first", Inside.toWorld(isX and position or start, isX and start or position, top))
	dxSetShaderValue(shader, "second", isX and 0 or way, isX and way or 0, 0)
	dxSetShaderValue(shader, "height", top - bottom)
	dxSetShaderValue(shader, "front", isX and side or 0, isX and 0 or side, 0)
	dxSetShaderValue(shader, "area", (left or 0) / SIGNS, (high or 0) / SIGNS, (wide or SIGNS) / SIGNS, (tall or SIGNS) / SIGNS)

	local near, far = math.min(position, position - side * PICTURE_DEPTH), math.max(position, position - side * PICTURE_DEPTH)
	local columns = math.ceil(width / MAX_LENGTH)
	for column = 1, columns do
		local from = middle - width / 2 + (column - 1) * width / columns
		local to = from + width / columns
		local object
		if isX then
			object = placeBox(near, far, from, to, bottom, top)
		else
			object = placeBox(from, to, near, far, bottom, top)
		end
		if object then
			engineApplyShaderToWorldTexture(shader, "*", object)
		end
	end
	return shader
end

function InsidePaint.clear()
	for _, list in ipairs({ group, shaders, textures }) do
		for key, element in pairs(list) do
			if isElement(element) then
				destroyElement(element)
			end
			list[key] = nil
		end
	end
end
