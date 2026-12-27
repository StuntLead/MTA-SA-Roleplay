--[[
	LSPD CCTV: the camera model, for the server and the clients.

	The model is one piece. Its own position is the middle of its wall plate, with the wall on its right side. An arm
	goes from there to the camera itself, which looks 55 degrees to the left of the model's front.

	A place is a table with x, y, z, rx, ry and rz, the position and rotation of the model.
]]

Cctv = {
	MODEL = 2921,
	BOX = { -1.19, -0.4, -0.09, 0.01, 0.49, 0.71 }, -- its lowest x, y and z, and then the highest
	PLATE_DEPTH = 0.01, -- how far the wall plate reaches past the model's own position
	MAX_NAME_LENGTH = 50,

	FIELD_OF_VIEW = 70, -- not zoomed in
	MIN_PITCH = -80, MAX_PITCH = 25,
}

local LENS_HEADING, START_PITCH = 55, -15 -- where someone who starts watching looks, seen from the model
local LENS_X, LENS_Y, LENS_Z = -1.22, 0.46, 0.21

-- The right, front and up directions of the model, each a list of x, y and z.
function Cctv.getAxes(rx, ry, rz)
	rx, ry, rz = math.rad(rx), math.rad(ry), math.rad(rz)
	local sinX, cosX = math.sin(rx), math.cos(rx)
	local sinY, cosY = math.sin(ry), math.cos(ry)
	local sinZ, cosZ = math.sin(rz), math.cos(rz)
	return {
		{ cosZ * cosY - sinZ * sinX * sinY, sinZ * cosY + cosZ * sinX * sinY, -cosX * sinY },
		{ -cosX * sinZ, cosZ * cosX, sinX },
		{ cosZ * sinY + sinZ * sinX * cosY, sinZ * sinY - cosZ * sinX * cosY, cosX * cosY },
	}
end

-- A direction seen from the model, in the world.
local function turn(axes, x, y, z)
	local right, front, up = axes[1], axes[2], axes[3]
	return
		right[1] * x + front[1] * y + up[1] * z,
		right[2] * x + front[2] * y + up[2] * z,
		right[3] * x + front[3] * y + up[3] * z
end

-- A point seen from the model, in the world.
function Cctv.toWorld(place, x, y, z)
	x, y, z = turn(Cctv.getAxes(place.rx, place.ry, place.rz), x, y, z)
	return place.x + x, place.y + y, place.z + z
end

-- The position of the lens, and the heading and pitch it looks at.
function Cctv.getLens(place)
	local heading, pitch = math.rad(LENS_HEADING), math.rad(START_PITCH)
	local x, y, z = turn(Cctv.getAxes(place.rx, place.ry, place.rz),
		-math.sin(heading) * math.cos(pitch), math.cos(heading) * math.cos(pitch), math.sin(pitch))
	heading = math.deg(math.atan2(-x, y))
	pitch = math.deg(math.asin(math.max(-1, math.min(1, z))))

	local lensX, lensY, lensZ = Cctv.toWorld(place, LENS_X, LENS_Y, LENS_Z)
	return lensX, lensY, lensZ, heading, math.max(Cctv.MIN_PITCH, math.min(Cctv.MAX_PITCH, pitch))
end

-- The database has the heading of the lens, from when a CCTV always hung straight.
function Cctv.getModelHeading(lensHeading)
	return lensHeading - LENS_HEADING
end

function Cctv.getLensHeading(modelHeading)
	return modelHeading + LENS_HEADING
end

-- A copy of what a client sent with only valid values, or nil and what is wrong with it.
function Cctv.clean(data)
	if type(data) ~= "table" then
		return nil, "it is not valid"
	end
	local result = { id = tonumber(data.id), name = tostring(data.name or "") }
	for _, field in ipairs({ "x", "y", "z", "rx", "ry", "rz" }) do
		local value = data[field]
		if type(value) ~= "number" or not (math.abs(value) < 100000) then -- "not", because nothing is true for NaN
			return nil, "the position is not valid"
		end
		result[field] = value
	end
	if #result.name > Cctv.MAX_NAME_LENGTH then
		return nil, "the name can't be longer than " .. Cctv.MAX_NAME_LENGTH .. " characters"
	end
	return result
end
