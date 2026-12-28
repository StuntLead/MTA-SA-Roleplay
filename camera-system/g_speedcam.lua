--[[
	Speedcams: a pole with a CCTV on it, and the area on the road where speed is measured. For the server and the clients.

	pole = { x, y, z, rz, height }
		The bottom of the pole, the rotation of the CCTV model, and how high the CCTV hangs. The model of the CCTV has its
		wall plate on the right, and its lens looks 55 degrees to the left of its front.

	area = { shape, x, y, z, length, width, rz, floor, ceiling }
		The shape is "box" or "circle". The length of a box goes along its heading. A circle has its diameter as length and
		width. Only vehicles between the floor and the ceiling are measured, so not those on a bridge above the area.
]]

Speedcam = {
	POLE_MODEL = 16101, CCTV_MODEL = 2921,
	MIN_HEIGHT = 2.5, MAX_HEIGHT = 9,

	MIN_LIMIT = 36, MAX_LIMIT = 400, -- km/h
	MIN_SIZE = 5, MAX_SIZE = 200, -- metres
	MAX_DISTANCE = 200, -- between the pole, the area and the player who saves them
	MAX_RISE = 200, -- between the floor and the ceiling

	MAX_NAME_LENGTH = 50,
}

local POLE_MODEL_HEIGHT = 10.93 -- it is made shorter by its scale
local POLE_ABOVE_CCTV, POLE_BELOW_GROUND = 0.15, 0.2
local PLATE_DISTANCE = 0.045 -- from the middle of the pole

local LENS_HEADING = 55
local LENS_X, LENS_Y, LENS_Z = -1.22, 0.46, 0.21

-- Where the model of the pole is, and its scale.
function Speedcam.getPolePlace(pole)
	return pole.x, pole.y, pole.z - POLE_BELOW_GROUND, (pole.height + POLE_ABOVE_CCTV + POLE_BELOW_GROUND) / POLE_MODEL_HEIGHT
end

local function fromPole(pole, x, y, z)
	local sin, cos = math.sin(math.rad(pole.rz)), math.cos(math.rad(pole.rz))
	return pole.x + cos * x - sin * y, pole.y + sin * x + cos * y, pole.z + pole.height + z
end

function Speedcam.getCctvPlace(pole)
	return fromPole(pole, -PLATE_DISTANCE, 0, 0)
end

-- The position of the lens and the heading it looks at. With an area, also the pitch to look at the middle of it.
function Speedcam.getLens(pole, area)
	local x, y, z = fromPole(pole, LENS_X - PLATE_DISTANCE, LENS_Y, LENS_Z)
	local pitch = area and math.deg(math.atan2(area.z - z, math.max(1, math.sqrt((area.x - x) ^ 2 + (area.y - y) ^ 2))))
	return x, y, z, pole.rz + LENS_HEADING, pitch
end

-- The rotation with which the CCTV looks at a point.
function Speedcam.getRotationTo(pole, x, y)
	local copy = { x = pole.x, y = pole.y, z = pole.z, height = pole.height, rz = pole.rz }
	for _ = 1, 8 do -- the lens itself moves a little when it turns
		local lensX, lensY = Speedcam.getLens(copy)
		copy.rz = math.deg(math.atan2(lensX - x, y - lensY)) - LENS_HEADING
	end
	return (copy.rz + 180) % 360 - 180
end

-- The corners of a box, each a list of x and y.
function Speedcam.getCorners(area)
	local sin, cos = math.sin(math.rad(area.rz)), math.cos(math.rad(area.rz))
	local corners = {}
	for index, side in ipairs({ { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } }) do
		local right, front = side[1] * area.width / 2, side[2] * area.length / 2
		corners[index] = { area.x + cos * right - sin * front, area.y + sin * right + cos * front }
	end
	return corners
end

-- CHECKING WHAT A CLIENT SENT

local function getNumbers(data, fields)
	if type(data) ~= "table" then
		return nil
	end
	local result = {}
	for _, field in ipairs(fields) do
		local value = data[field]
		if type(value) ~= "number" or not (math.abs(value) < 100000) then -- "not", because nothing is true for NaN
			return nil
		end
		result[field] = value
	end
	return result
end

local function isBetween(value, lowest, highest)
	return value >= lowest and value <= highest
end

-- A copy with only valid values, or nil and what is wrong with it.
function Speedcam.clean(data)
	if type(data) ~= "table" then
		return nil, "it is not valid"
	end
	local pole = getNumbers(data.pole, { "x", "y", "z", "rz", "height" })
	local area = getNumbers(data.area, { "x", "y", "z", "length", "width", "rz", "floor", "ceiling" })
	local name, limit = tostring(data.name or ""), tonumber(data.limit)
	if not pole or not area then
		return nil, "the position is not valid"
	elseif #name > Speedcam.MAX_NAME_LENGTH then
		return nil, "the name can't be longer than " .. Speedcam.MAX_NAME_LENGTH .. " characters"
	elseif not limit or not isBetween(limit, Speedcam.MIN_LIMIT, Speedcam.MAX_LIMIT) then
		return nil, ("the speed limit must be from %d to %d km/h"):format(Speedcam.MIN_LIMIT, Speedcam.MAX_LIMIT)
	elseif not isBetween(pole.height, Speedcam.MIN_HEIGHT, Speedcam.MAX_HEIGHT) then
		return nil, ("the CCTV must hang from %.1f to %.1f metres high"):format(Speedcam.MIN_HEIGHT, Speedcam.MAX_HEIGHT)
	elseif not isBetween(area.length, Speedcam.MIN_SIZE, Speedcam.MAX_SIZE) or not isBetween(area.width, Speedcam.MIN_SIZE, Speedcam.MAX_SIZE) then
		return nil, ("the area must be from %d to %d metres long and wide"):format(Speedcam.MIN_SIZE, Speedcam.MAX_SIZE)
	elseif not isBetween(area.ceiling - area.floor, 1, Speedcam.MAX_RISE) then
		return nil, "the height of the area is not valid"
	elseif getDistanceBetweenPoints3D(pole.x, pole.y, pole.z, area.x, area.y, area.z) > Speedcam.MAX_DISTANCE then
		return nil, "the pole is too far from the area"
	end

	area.shape = data.area.shape == "circle" and "circle" or "box"
	if area.shape == "circle" then
		area.width, area.rz = area.length, 0
	end
	return { id = tonumber(data.id), name = name, limit = math.floor(limit), pole = pole, area = area }
end
