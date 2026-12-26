--[[
	Shared by the server and the clients: who may use the map editor, and what a map looks like on its way between them.

	A map has entries of two kinds:
	- "object": something that was placed, with its position, rotation and looks
	- "removal": a building or other object of the game itself that is gone. Many of them have a rough version (LOD) that
	  shows from far away, and that one has to go too.
]]

MapEditor = {
	MAX_ENTRIES = 5000,
	MAX_NAME_LENGTH = 100,
	MAX_POSITION = 20000, -- metres from the middle of the world
	MIN_SCALE = 0.05,
	MAX_SCALE = 50,
}

-- The order of the values when an entry is sent or stored as a list.
local FIELDS = {
	object = { "model", "x", "y", "z", "rx", "ry", "rz", "scale", "alpha", "interior", "dimension", "solid", "breakable", "doublesided" },
	removal = { "model", "x", "y", "z", "rx", "ry", "rz", "radius", "lodModel", "lodRadius", "interior" },
}

local LIMITS = {
	model = { 1, 65535, isWhole = true },
	x = { -MapEditor.MAX_POSITION, MapEditor.MAX_POSITION },
	y = { -MapEditor.MAX_POSITION, MapEditor.MAX_POSITION },
	z = { -MapEditor.MAX_POSITION, MapEditor.MAX_POSITION },
	rx = { -360, 360 },
	ry = { -360, 360 },
	rz = { -360, 360 },
	scale = { MapEditor.MIN_SCALE, MapEditor.MAX_SCALE },
	alpha = { 0, 255, isWhole = true },
	radius = { 0, 5000 },
	lodModel = { 0, 65535, isWhole = true }, -- 0 = it has none
	lodRadius = { 0, 5000 },
	interior = { -1, 255, isWhole = true }, -- a removal can be for all interiors, which is -1
	dimension = { -1, 65535, isWhole = true }, -- -1 is every dimension
}

function canUseMapEditor(player)
	return getElementData(player, "loggedin") == 1 and exports.integration:isPlayerScripter(player) == true
end

local function cleanValue(field, value)
	local limit = LIMITS[field]
	if not limit then
		if type(value) == "boolean" then
			return value
		end
		return nil
	end
	if type(value) ~= "number" or value ~= value or value < limit[1] or value > limit[2] or (limit.isWhole and value % 1 ~= 0) then
		return nil
	end
	return value
end

-- The entries as lists that are small enough to send.
function MapEditor.pack(entries)
	local content = { object = {}, removal = {} }
	for _, entry in ipairs(entries) do
		local values = {}
		for index, field in ipairs(FIELDS[entry.kind]) do
			local value = entry[field]
			values[index] = type(value) == "number" and math.floor(value * 100000 + 0.5) / 100000 or value
		end
		table.insert(content[entry.kind], values)
	end
	return content
end

-- The entries from such lists, or nil if anything in them is not valid.
function MapEditor.unpack(content)
	if type(content) ~= "table" then
		return nil
	end
	local entries = {}
	for _, kind in ipairs({ "object", "removal" }) do
		if type(content[kind]) ~= "table" then
			return nil
		end
		for _, values in ipairs(content[kind]) do
			if type(values) ~= "table" then
				return nil
			end
			local entry = { kind = kind }
			for index, field in ipairs(FIELDS[kind]) do
				entry[field] = cleanValue(field, values[index])
				if entry[field] == nil then
					return nil
				end
			end
			table.insert(entries, entry)
		end
	end
	return entries
end

local function clampNumber(field, value, default)
	local limit = LIMITS[field]
	value = tonumber(value) or default
	return math.max(limit[1], math.min(limit[2], value))
end

-- Turns the rows of the database into entries. In maps that were not made with the editor, a value can be missing.
function MapEditor.readRows(rows)
	local entries, removals, lods = {}, {}, {}
	for _, row in ipairs(rows) do
		local entry = { kind = row.radius and "removal" or "object", model = tonumber(row.model) }
		for field, column in pairs({ x = "posX", y = "posY", z = "posZ" }) do
			entry[field] = clampNumber(field, row[column], 0)
		end
		for field, column in pairs({ rx = "rotX", ry = "rotY", rz = "rotZ" }) do
			entry[field] = math.fmod(tonumber(row[column]) or 0, 360)
		end
		entry.interior = clampNumber("interior", row.interior, 0)

		if entry.kind == "object" then
			entry.scale = clampNumber("scale", row.scale, 1)
			entry.alpha = clampNumber("alpha", row.alpha, 255)
			entry.dimension = clampNumber("dimension", row.dimension, 0)
			entry.solid = tonumber(row.collisions) ~= 0
			entry.breakable = tonumber(row.breakable) == 1
			entry.doublesided = tonumber(row.doublesided) == 1
			table.insert(entries, entry)
		else
			entry.radius = clampNumber("radius", row.radius, 0)
			entry.lodModel = clampNumber("lodModel", row.lodModel, 0)
			entry.lodRadius = entry.lodModel > 0 and entry.radius or 0
			local id = tostring(row.id)
			local owner = id:match("^(.+) LOD$")
			if owner then
				table.insert(lods, { owner = owner, entry = entry })
			else
				removals[id] = entry
				table.insert(entries, entry)
			end
		end
	end

	-- The editor stores the rough version in a row of its own, because it needs a radius of its own.
	for _, lod in ipairs(lods) do
		local owner = removals[lod.owner]
		if owner then
			owner.lodModel, owner.lodRadius = lod.entry.model, lod.entry.radius
		else
			table.insert(entries, lod.entry)
		end
	end
	return entries
end
