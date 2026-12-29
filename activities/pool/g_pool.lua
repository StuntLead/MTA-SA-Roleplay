--[[
	Pool on the tables of the game (models 2964 and 3094), in the pool hall and anywhere else on the map.

	A place on a table is { x, y } in metres from the middle of the cloth, x along the table. The balls of a game are
	{ [number] = { x, y } }: 0 is the cue ball, 1 to 7 the solids, 8 the black one, 9 to 15 the stripes. A ball that was
	potted isn't in it. Whole numbers go over the network (Pool.pack), so every game calculates with exactly the same.
]]

Pool = {
	GOVERNMENT = 3,
	TABLES = { [2964] = true, [3094] = true },
	HALF_LENGTH = 0.9685, HALF_WIDTH = 0.5185, -- of the cloth, to the cushions
	EDGE_LENGTH = 1.13, EDGE_WIDTH = 0.68, -- to the outside of the wood
	OFFSET_X = 0.0085, OFFSET_Y = { [3094] = 0.0155, [2964] = 0.011 }, -- the middle of the cloth in the model
	CLOTH = 0.898, -- height above the floor
	RADIUS = 0.037,
	POCKET_RADIUS = 0.066,
	HEAD_LINE = -0.484, -- the first shot comes from behind this line
	SPOT = 0.484, -- the front ball of the triangle
	MAX_SPEED = 7.4,

	KINDS = {
		eight = { name = "8-ball", text = "Pot all your solids or stripes, then the black 8.", isMatch = true },
		nine = { name = "9-ball", text = "Always hit the lowest ball first. Whoever pots the 9 wins.", isMatch = true },
		practice = { name = "Practice", text = "Alone, without rules. You can move the cue ball and start again." },
	},
	KIND_ORDER = { "eight", "nine", "practice" },
	MAX_BET = 50000,
	SHOT_TIME = 60, -- seconds for a shot
	MAX_TIMEOUTS = 3, -- in a row, then the game is lost
	REACH = 2.6, -- metres from the middle of the table to use it
	LEAVE_DISTANCE = 25, LEAVE_TIME = 30, -- whoever is further away for so many seconds loses

	POCKETS = {
		{ -0.946, -0.497 }, { 0, -0.556 }, { 0.946, -0.497 },
		{ -0.946, 0.497 }, { 0, 0.556 }, { 0.946, 0.497 },
	},
	COLORS = {
		[0] = { 245, 243, 232 }, { 240, 190, 30 }, { 35, 75, 200 }, { 215, 40, 35 }, { 105, 50, 150 }, { 240, 115, 25 }, { 20, 125, 65 }, { 130, 30, 35 }, { 20, 20, 22 },
	},
}

local BALL_MODELS = { [0] = 3003, 3002, 3100, 3101, 3102, 3103, 3104, 3105, 3106, 2995, 2996, 2997, 2998, 2999, 3000, 3001 }
local GRID = 100000 -- steps in a metre
local TURN = 1000000 -- steps in a full turn

function Pool.getBallModel(number)
	return BALL_MODELS[number]
end

function Pool.getBallColor(number)
	return Pool.COLORS[number > 8 and number - 8 or number]
end

function Pool.getGroup(number)
	return number >= 1 and number <= 7 and "solids" or number >= 9 and "stripes" or nil
end

---- The table in the world: { x, y, z, rotation, model, interior, dimension }, the place of the object

-- The same for everyone, and it never changes while the table stands there
function Pool.getKey(place)
	return ("%d:%d:%.1f:%.1f:%.1f"):format(place.interior, place.dimension, place.x, place.y, place.z)
end

function Pool.toWorld(place, x, y, height)
	local angle = math.rad(place.rotation)
	x, y = x + Pool.OFFSET_X, y + (Pool.OFFSET_Y[place.model] or 0)
	return place.x + x * math.cos(angle) - y * math.sin(angle), place.y + x * math.sin(angle) + y * math.cos(angle), place.z + (height or Pool.CLOTH)
end

function Pool.toTable(place, worldX, worldY)
	local angle = math.rad(place.rotation)
	local x, y = worldX - place.x, worldY - place.y
	return x * math.cos(angle) + y * math.sin(angle) - Pool.OFFSET_X, -x * math.sin(angle) + y * math.cos(angle) - (Pool.OFFSET_Y[place.model] or 0)
end

---- Over the network

function Pool.pack(balls)
	local packed = {}
	for number = 0, 15 do
		local ball = balls[number]
		if ball then
			packed[#packed + 1] = number
			packed[#packed + 1] = math.floor(ball[1] * GRID + 0.5)
			packed[#packed + 1] = math.floor(ball[2] * GRID + 0.5)
		end
	end
	return packed
end

function Pool.unpack(packed)
	local balls = {}
	for index = 1, #packed, 3 do
		balls[packed[index]] = { packed[index + 1] / GRID, packed[index + 2] / GRID }
	end
	return balls
end

-- shot: { angle in radians, power 0-1, side and height -1 to 1 where the cue hits the ball }
function Pool.packShot(angle, power, side, height)
	return { math.floor(angle / (2 * math.pi) * TURN + 0.5) % TURN, math.floor(power * 1000 + 0.5), math.floor(side * 100 + 0.5), math.floor(height * 100 + 0.5) }
end

function Pool.unpackShot(packed)
	return packed[1] / TURN * 2 * math.pi, packed[2] / 1000, packed[3] / 100, packed[4] / 100
end

---- The balls before the first shot

-- random: a function like math.random, for the order of the balls
function Pool.rack(kind, random)
	local rows = kind == "nine" and { 1, 2, 3, 2, 1 } or { 1, 2, 3, 4, 5 }
	local rest = {}
	for number = 1, kind == "nine" and 8 or 15 do
		if kind == "nine" and number ~= 1 or kind ~= "nine" and number ~= 8 then
			table.insert(rest, number)
		end
	end
	for index = #rest, 2, -1 do
		local other = random(index)
		rest[index], rest[other] = rest[other], rest[index]
	end
	local places = {}
	local gap = Pool.RADIUS + 0.0004
	for row, count in ipairs(rows) do
		for column = 1, count do
			table.insert(places, { Pool.SPOT + (row - 1) * gap * math.sqrt(3), (column - (count + 1) / 2) * gap * 2, row = row, column = column })
		end
	end
	local balls = { [0] = { Pool.HEAD_LINE, 0 } }
	for index, place in ipairs(places) do
		local number
		if kind == "nine" then
			number = index == 1 and 1 or place.row == 3 and place.column == 2 and 9
		elseif place.row == 3 and place.column == 2 then
			number = 8
		end
		number = number or table.remove(rest)
		-- never exactly the same, otherwise every first shot would end the same way
		balls[number] = { place[1] + (random(100) - 50) / 400000, place[2] + (random(100) - 50) / 400000 }
	end
	if kind ~= "nine" then -- one of each group in the corners at the back
		local corners, group = {}, nil
		for number, ball in pairs(balls) do
			if ball[1] > Pool.SPOT + 3.5 * gap * math.sqrt(3) and math.abs(ball[2]) > gap * 3.5 then
				table.insert(corners, number)
			end
		end
		table.sort(corners)
		group = Pool.getGroup(corners[1])
		if group == Pool.getGroup(corners[2]) then
			for number = 1, 15 do
				if number ~= 8 and Pool.getGroup(number) ~= group then
					balls[number], balls[corners[1]] = balls[corners[1]], balls[number]
					break
				end
			end
		end
	end
	return balls
end

-- Whether the cue ball can be put down here
function Pool.canPlace(balls, x, y, isBehindLine)
	if math.abs(x) > Pool.HALF_LENGTH - Pool.RADIUS or math.abs(y) > Pool.HALF_WIDTH - Pool.RADIUS or isBehindLine and x > Pool.HEAD_LINE then
		return false
	end
	for number, ball in pairs(balls) do
		if number ~= 0 and (ball[1] - x) ^ 2 + (ball[2] - y) ^ 2 < (2 * Pool.RADIUS + 0.001) ^ 2 then
			return false
		end
	end
	return true
end

-- The nearest free place to (x, y), for the cue ball or a ball that comes back
function Pool.findPlace(balls, x, y, number)
	local others = {}
	for other, ball in pairs(balls) do
		if other ~= number then
			others[other == 0 and 99 or other] = ball
		end
	end
	for step = 0, 60 do
		for _, side in ipairs(step == 0 and { 0 } or { 1, -1 }) do
			local newX = x + side * step * Pool.RADIUS / 2
			if Pool.canPlace(others, newX, y) then
				return newX, y
			end
		end
	end
	return x, y
end
