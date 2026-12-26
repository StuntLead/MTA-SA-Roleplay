-- Shared by the server and the clients: what can be set on a gate, and the maths behind its two states.

Gates = {
	-- Metres, for gates without distances of their own.
	DEFAULT_FOOT_RANGE = 5,
	DEFAULT_CAR_RANGE = 20,

	-- Who can open a gate. The position in this list is the gateType in the database.
	TYPES = {
		{ label = "Everyone" },
		{ label = "Password", code = "Password" },
		{ label = "Item", code = "Item IDs" },
		{ label = "Item with value", code = "Item ID + value" },
		{ label = "Keypad code", code = "Code" },
		{ label = "Zone trigger (not working)" },
		{ label = "Faction", code = "Faction IDs" },
		{ label = "Query string", code = "Query" },
		{ label = "Vehicle key", code = "Vehicle IDs" },
		{ label = "Keycard", code = "Card code" },
	},

	SOUNDS = { "none", "metalgate", "alarmbell" },

	LIMITS = {
		footRange = { 0, 200 }, -- metres, 0 = cannot be opened on foot
		carRange = { 0, 200 }, -- metres, 0 = cannot be opened from a vehicle
		openingTime = { 0.5, 600 }, -- seconds
		closeAfter = { 0, 86400 }, -- seconds, 0 = stays open
	},
	MAX_TEXT_LENGTH = 255,
}

local function isNumber(value)
	return type(value) == "number" and value == value and math.abs(value) < 100000
end

function Gates.clamp(field, value)
	local limit = Gates.LIMITS[field]
	return math.max(limit[1], math.min(limit[2], value))
end

-- The shortest way to turn from one angle to another, from -180 to 180 degrees.
function Gates.getTurn(from, to)
	local turn = (to - from + 180) % 360 - 180
	return turn == -180 and to > from and 180 or turn
end

-- The right, front and up directions of an object with this rotation, as rows, and its position as the fourth.
function Gates.getMatrix(x, y, z, rx, ry, rz)
	rx, ry, rz = math.rad(rx), math.rad(ry), math.rad(rz)
	local sinX, cosX = math.sin(rx), math.cos(rx)
	local sinY, cosY = math.sin(ry), math.cos(ry)
	local sinZ, cosZ = math.sin(rz), math.cos(rz)
	return {
		{ cosZ * cosY - sinZ * sinX * sinY, sinZ * cosY + cosZ * sinX * sinY, -cosX * sinY },
		{ -cosX * sinZ, cosZ * cosX, sinX },
		{ cosZ * sinY + sinZ * sinX * cosY, sinZ * sinY - cosZ * sinX * cosY, cosX * cosY },
		{ x, y, z },
	}
end

function Gates.toWorld(matrix, x, y, z)
	local right, front, up, position = matrix[1], matrix[2], matrix[3], matrix[4]
	return
		position[1] + right[1] * x + front[1] * y + up[1] * z,
		position[2] + right[2] * x + front[2] * y + up[2] * z,
		position[3] + right[3] * x + front[3] * y + up[3] * z
end

local function cleanPosition(position)
	if type(position) ~= "table" then
		return nil
	end
	local result = {}
	for index = 1, 6 do
		if not isNumber(position[index]) then
			return nil
		end
		result[index] = position[index]
	end
	return result
end

-- A copy of a gate sent by a client with only valid values, or nil and what is wrong with it.
function Gates.clean(gate)
	if type(gate) ~= "table" then
		return nil, "the gate is not valid"
	end

	local result = {
		id = tonumber(gate.id),
		closed = cleanPosition(gate.closed),
		open = cleanPosition(gate.open),
		code = tostring(gate.code or ""),
		note = tostring(gate.note or ""),
		sound = "none",
	}
	if not result.closed or not result.open then
		return nil, "the position is not valid"
	end

	for _, field in ipairs({ "model", "interior", "dimension", "type" }) do
		local value = gate[field]
		if not isNumber(value) or value < 0 or value % 1 ~= 0 then
			return nil, "the " .. field .. " is not valid"
		end
		result[field] = value
	end
	if not Gates.TYPES[result.type] then
		return nil, "the type is not valid"
	end

	for field in pairs(Gates.LIMITS) do
		if not isNumber(gate[field]) then
			return nil, "a distance or time is not valid"
		end
		result[field] = Gates.clamp(field, gate[field])
	end

	if #result.code > Gates.MAX_TEXT_LENGTH or #result.note > Gates.MAX_TEXT_LENGTH then
		return nil, "a text is too long"
	end

	for _, sound in ipairs(Gates.SOUNDS) do
		if sound == gate.sound then
			result.sound = sound
		end
	end
	return result
end
