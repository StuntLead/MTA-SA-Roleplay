-- The models of the building, and the function that places things.

SanModels = {}

local FOLDER = "building/models/"
local SHAPE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local textures

local function warn(name)
	outputDebugString("[SAN] The model " .. name .. " couldn't be loaded.", 1)
end

function SanModels.getCopy(model, distance)
	local copy = engineRequestModel("object", model)
	if copy then
		engineSetModelLODDistance(copy, distance)
	end
	return copy
end

-- The ground of the block, the only thing that isn't made of objects of the game
function SanModels.getGround(distance)
	local model = engineRequestModel("object", SHAPE_MODEL)
	textures = textures or engineLoadTXD(FOLDER .. "san_ground.txd")
	local shape, collision = engineLoadDFF(FOLDER .. "san_ground.dff"), engineLoadCOL(FOLDER .. "san_ground.col")
	if not model or not textures or not shape or not collision then
		warn("san_ground")
		return nil
	end
	engineImportTXD(textures, model)
	engineReplaceCOL(collision, model)
	engineReplaceModel(shape, model)
	engineSetModelLODDistance(model, distance, true)
	return model
end

-- Something to walk on and to bump into, without a look: the painted boxes themselves are not solid
function SanModels.placeShape(name, x, y, z, interior)
	local model = engineRequestModel("object", SHAPE_MODEL)
	local collision = engineLoadCOL(FOLDER .. "san_" .. name .. ".col")
	if not model or not collision then
		warn("san_" .. name)
		return nil
	end
	engineReplaceCOL(collision, model)
	local object = SanModels.place(model, x, y, z, 0, interior, interior and -1)
	if object then
		setElementAlpha(object, 0)
	end
	return object
end

-- interior and dimension: nothing for the street
function SanModels.place(model, x, y, z, rotation, interior, dimension, isFar)
	local object = model and createObject(model, x, y, z, 0, 0, rotation or 0, isFar == true)
	if not object then
		return nil
	end
	setElementFrozen(object, true)
	if not isFar then
		setObjectBreakable(object, false)
	end
	if interior then
		setElementInterior(object, interior)
		setElementDimension(object, dimension)
	end
	return object
end
