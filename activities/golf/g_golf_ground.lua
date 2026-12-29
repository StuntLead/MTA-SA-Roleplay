--[[
	The ground of the island for the ball: how high it is and what grows there. The file course.bin has the heights every
	two metres and one letter for every square metre.
]]

local FILE = "golf/course.bin"
local STEP = 2
local KINDS = { "tee", "pave", "path", "fair", "sand", "rough", "wild" }
local FRINGE = 1.5 -- metres around a green
local UNDER_WATER = -5

local heights, kinds
local map = Golf.MAP
local columns, rows = map.width / STEP + 1, map.height / STEP + 1
local byte, floor, sqrt = string.byte, math.floor, math.sqrt

function Golf.loadGround()
	local file = fileExists(FILE) and fileOpen(FILE, true)
	if not file then
		outputDebugString("[Golf] The file " .. FILE .. " is missing.", 1)
		return false
	end
	heights = fileRead(file, columns * rows * 2)
	kinds = fileRead(file, map.width * map.height)
	fileClose(file)
	return #heights == columns * rows * 2 and #kinds == map.width * map.height
end

-- Returns the height of a point, and which way the square behind it is cut into two triangles
local function getPoint(column, row)
	local high, low = byte(heights, (row * columns + column) * 2 + 1, (row * columns + column) * 2 + 2)
	local value = high * 256 + low
	return (floor(value / 2) - 16384) / 500, value % 2 == 1
end

function Golf.getHeight(x, y)
	local u, v = (x - map.x) / STEP, (y - map.y) / STEP
	local column, row = floor(u), floor(v)
	if column < 0 or row < 0 or column >= columns - 1 or row >= rows - 1 then
		return UNDER_WATER
	end
	u, v = u - column, v - row
	local a, isOtherWay = getPoint(column, row)
	local b, c, d = getPoint(column + 1, row), getPoint(column + 1, row + 1), getPoint(column, row + 1)
	if isOtherWay then
		if u + v <= 1 then
			return a + (b - a) * u + (d - a) * v
		end
		return c + (d - c) * (1 - u) + (b - c) * (1 - v)
	elseif u >= v then
		return a + (b - a) * u + (c - b) * v
	end
	return a + (c - d) * u + (d - a) * v
end

-- How steep it is: metres up for each metre east and north, over a small distance so that the edges of the triangles don't matter
function Golf.getSlope(x, y)
	local getHeight = Golf.getHeight
	return (getHeight(x + 0.7, y) - getHeight(x - 0.7, y)) / 1.4, (getHeight(x, y + 0.7) - getHeight(x, y - 0.7)) / 1.4
end

-- Metres to the edge of a green or bunker, negative inside
local function getDistanceToShape(shape, x, y)
	local dx, dy = x - shape.x, y - shape.y
	local u, v = (dx * shape.cos + dy * shape.sin) / shape.a, (-dx * shape.sin + dy * shape.cos) / shape.b
	local angle, edge = math.atan2(v, u), 1
	for _, wave in ipairs(shape.waves) do
		edge = edge + wave[2] * math.cos(wave[1] * angle + wave[3])
	end
	return (sqrt(u * u + v * v) - edge) * sqrt(shape.a * shape.b)
end

local function isNear(shape, x, y)
	local reach = (shape.a > shape.b and shape.a or shape.b) * 1.35 + FRINGE
	local dx, dy = x - shape.x, y - shape.y
	return dx < reach and dx > -reach and dy < reach and dy > -reach
end

function Golf.getSurface(x, y)
	for _, bunker in ipairs(Golf.BUNKERS) do
		if isNear(bunker, x, y) and getDistanceToShape(bunker, x, y) <= 0 then
			return "bunker"
		end
	end
	for _, green in ipairs(Golf.GREENS) do
		if isNear(green, x, y) then
			local distance = getDistanceToShape(green, x, y)
			if distance <= FRINGE then
				return distance <= 0 and "green" or "fringe"
			end
		end
	end
	local column, row = floor(x - map.x), floor(y - map.y)
	if column < 0 or row < 0 or column >= map.width or row >= map.height then
		return "sand"
	end
	return KINDS[byte(kinds, row * map.width + column + 1) - 64]
end

---- Trees

-- [model] = radius of the trunk, height of the trunk, middle and radius of the leaves
local KINDS_OF_TREES = {
	[621] = { 0.6, 22, 25.5, 6 }, [645] = { 0.6, 11, 13.5, 6.5 }, [652] = { 0.35, 12, 14.5, 2.4 }, [634] = { 0.15, 5, 6.8, 2 },
	[641] = { 0.15, 6, 7.2, 2.2 },
}
local CELL = 16
local cells = {}

for _, tree in ipairs(Golf.TREES) do
	local kind = KINDS_OF_TREES[tree[1]]
	if kind then
		local scale = tree[6]
		local entry = { x = tree[2], y = tree[3], z = tree[4], radius = kind[1] * scale, height = kind[2] * scale, middle = tree[4] + kind[3] * scale, leaves = kind[4] * scale }
		for column = floor((entry.x - entry.leaves) / CELL), floor((entry.x + entry.leaves) / CELL) do
			for row = floor((entry.y - entry.leaves) / CELL), floor((entry.y + entry.leaves) / CELL) do
				local key = column * 10000 + row
				cells[key] = cells[key] or {}
				table.insert(cells[key], entry)
			end
		end
	end
end

function Golf.getTreesNear(x, y)
	return cells[floor(x / CELL) * 10000 + floor(y / CELL)]
end
