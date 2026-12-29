--[[
	Walls, floors, desks and letters out of one plain box of the game (a hangar door of Area 69). It is stretched to the size
	that is needed, and a shader paints it. Pictures, signs and screens are very flat boxes with another shader.

	A group is everything that comes and goes together: a floor, or the outside.
]]

SanPaint = {}

local BASE_MODEL, VIEW_DISTANCE = 3095, 290
local SIZE, MIDDLE = { 9, 9, 0.552 }, { 0.0074, 0.0056, 0.2794 } -- of the box: along x, y and z
local MAX_LENGTH = 8.9 -- a box that is made bigger than it was disappears too early at the edge of the screen
local PICTURE_DEPTH = 0.015
local FOLDER = "building/pictures/"
local PICTURE_LIGHT = 0.62 -- the game makes everything brighter, up to two times
local SIGNS = 1024 -- pixels, the size of the picture with all door signs

local MATERIALS = { -- picture with its size in meters, or a colour. isFlat: no darker sides, isLamp: bright at night too
	oak = { 3.2, 3.2 }, slat = { 1.6, 1.6 }, carpet = { 2, 2 }, carpetr = { 2, 2 }, marble = { 3.2, 3.2 }, marbled = { 3.2, 3.2 },
	studio = { 5, 5 }, tile = { 1.6, 1.6 }, wallw = { 1.2, 4.4 }, wallb = { 1.2, 4.4 }, acou = { 2.4, 2.4 },
	ceil = { 4.8, 4.8, isFlat = true }, ceild = { 4.8, 4.8 },
	white = { color = { 0.93, 0.93, 0.92 } }, black = { color = { 0.07, 0.07, 0.08 } }, dark = { color = { 0.17, 0.18, 0.21 } },
	grey = { color = { 0.55, 0.57, 0.6 } }, red = { color = { 0.82, 0.15, 0.19 } }, blue = { color = { 0.12, 0.23, 0.47 } },
	gold = { color = { 0.79, 0.64, 0.29 } }, green = { color = { 0.13, 0.66, 0.25 } }, steel = { color = { 0.72, 0.74, 0.77 } },
	deep = { color = { 0.06, 0.1, 0.22 } }, glow = { color = { 1, 1, 0.97 }, isFlat = true, isLamp = true },
	sign = { color = { 0.86, 0.13, 0.17 }, isLamp = true },
}

local model
local textures, shaders = {}, {}
local hasFailed = false
local light, origin = 1, { 0, 0, 0 }

local function getTexture(name)
	if not textures[name] then
		local path = FOLDER .. name .. ".png"
		textures[name] = dxCreateTexture(fileExists(path) and path or FOLDER .. name .. ".jpg", "dxt1", true, "wrap") or nil
	end
	return textures[name]
end
SanPaint.getTexture = getTexture

local function makeShader(file)
	local shader = dxCreateShader("building/shaders/" .. file .. ".fx", 0, 0, false, "object")
	if not shader and not hasFailed then
		hasFailed = true
		outputDebugString("[SAN] The shader " .. file .. " doesn't work on this computer, so the walls look plain.", 2)
	end
	return shader or nil
end

local function lightUp(name)
	dxSetShaderValue(shaders[name], "light", MATERIALS[name].isLamp and 1 or light)
	dxSetShaderValue(shaders[name], "origin", unpack(origin))
end

local function getShader(name)
	local material = MATERIALS[name]
	if not material then
		return nil
	elseif not shaders[name] then
		local shader = makeShader("paint")
		if not shader then
			return nil
		end
		dxSetShaderValue(shader, "picture", getTexture(material.color and "plain" or name))
		dxSetShaderValue(shader, "tile", material[1] or 1, material[2] or 1)
		dxSetShaderValue(shader, "tint", unpack(material.color or { 1, 1, 1 }))
		dxSetShaderValue(shader, "isShaded", not material.isFlat)
		shaders[name] = shader
		lightUp(name)
	end
	return shaders[name]
end

-- The object that fills the space between two corners
local function placeBox(x0, x1, y0, y1, z0, z1, interior, dimension)
	model = model or SanModels.getCopy(BASE_MODEL, VIEW_DISTANCE)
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
	local object = createObject(model or BASE_MODEL, x, y, z, rx, ry, 0)
	if not object then
		return nil
	end
	setElementCollisionsEnabled(object, false)
	setElementFrozen(object, true)
	setObjectScale(object, sx, sy, sz)
	if interior then
		setElementInterior(object, interior)
		setElementDimension(object, dimension)
	end
	return object
end

---- Groups

-- x, y, z: added to all positions. interior and dimension: nothing for the street
function SanPaint.newGroup(x, y, z, interior, dimension)
	return { x = x, y = y, z = z, interior = interior, dimension = dimension, elements = {}, pictures = {} }
end

function SanPaint.keep(group, element)
	if element then
		table.insert(group.elements, element)
	end
	return element
end

local function addBox(group, shader, x0, x1, y0, y1, z0, z1)
	local object = placeBox(group.x + x0, group.x + x1, group.y + y0, group.y + y1, group.z + z0, group.z + z1, group.interior, group.dimension)
	if object and shader then
		engineApplyShaderToWorldTexture(shader, "*", object)
	end
	SanPaint.keep(group, object)
end

-- list: { x0, x1, y0, y1, z0, z1, material }
function SanPaint.addBoxes(group, list)
	for _, box in ipairs(list) do
		addBox(group, getShader(box[7]), unpack(box, 1, 6))
	end
end

--[[
	picture: { name, axis, position on the axis, middle, width, bottom, top, side that it looks to (1 or -1) }, and for a part
	of the picture: left, top, width and height in pixels.
	texture: nothing for the file with that name. area: { left, top, width, height } of the texture, as parts of it
]]
function SanPaint.addPicture(group, picture, texture, area)
	local name, axis, position, middle, width, bottom, top, side, left, high, wide, tall = unpack(picture)
	local shader = makeShader("picture")
	texture = texture or getTexture(name)
	if not shader or not texture then
		return
	end
	area = area or left and { left / SIGNS, high / SIGNS, wide / SIGNS, tall / SIGNS } or { 0, 0, 1, 1 }
	local isX = axis == "x"
	-- somebody who looks at it has this end on the left
	local start = middle + ((side > 0) == isX and -width / 2 or width / 2)
	local way = (middle - start) * 2
	dxSetShaderValue(shader, "picture", texture)
	dxSetShaderValue(shader, "light", PICTURE_LIGHT)
	dxSetShaderValue(shader, "first", group.x + (isX and position or start), group.y + (isX and start or position), group.z + top)
	dxSetShaderValue(shader, "second", isX and 0 or way, isX and way or 0, 0)
	dxSetShaderValue(shader, "height", top - bottom)
	dxSetShaderValue(shader, "front", isX and side or 0, isX and 0 or side, 0)
	dxSetShaderValue(shader, "area", unpack(area))
	SanPaint.keep(group, shader)
	table.insert(group.pictures, shader)

	local near, far = math.min(position, position - side * PICTURE_DEPTH), math.max(position, position - side * PICTURE_DEPTH)
	local columns, rows = math.ceil(width / MAX_LENGTH), math.ceil((top - bottom) / MAX_LENGTH)
	for column = 1, columns do
		local from = middle - width / 2 + (column - 1) * width / columns
		local to = from + width / columns
		for row = 1, rows do
			local low = bottom + (row - 1) * (top - bottom) / rows
			local up = low + (top - bottom) / rows
			if isX then
				addBox(group, shader, near, far, from, to, low, up)
			else
				addBox(group, shader, from, to, near, far, low, up)
			end
		end
	end
	return shader
end

-- newLight: how bright the paint is. The game makes everything brighter, up to two times, so 1 is too much. x, y, z: where the pictures of the walls start
function SanPaint.setLight(newLight, x, y, z)
	light, origin = newLight, { x, y, z }
	for name in pairs(shaders) do
		lightUp(name)
	end
end

function SanPaint.destroyGroup(group)
	for _, element in ipairs(group.elements) do
		if isElement(element) then
			destroyElement(element)
		end
	end
	group.elements, group.pictures = {}, {}
end

function SanPaint.readList(path)
	local file = fileOpen(path, true)
	local content = file and fromJSON(fileRead(file, fileGetSize(file)))
	if file then
		fileClose(file)
	end
	if type(content) ~= "table" then
		outputDebugString("[SAN] The file " .. path .. " couldn't be read.", 1)
		return {}
	end
	return content
end
