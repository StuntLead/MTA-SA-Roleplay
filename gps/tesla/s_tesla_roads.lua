-- Self-driving taxi: the roads. roads.txt holds the lanes, one-way streets and traffic lights of the game's own traffic,
-- and the speed limits of c_speedLimit.lua. Only roads that a car can get to and away from without turning around are in it.

TeslaRoads = {}

local LANE = 5.4 -- metres
local CELL = 100
local PULL_OVER = 1.2 -- metres that it stops closer to the side of the road
local SEARCH_DISTANCE = 150 -- how far a road can be from the place

local nodes, links = {}, {} -- a link has two directions: number * 2 - 1 goes from a to b, number * 2 from b to a
local exits, cells = {}, {}

local function load()
	local file = fileOpen("tesla/roads.txt", true)
	if not file then
		return
	end
	local content = fileRead(file, fileGetSize(file))
	fileClose(file)

	local nodeCount
	for line in content:gmatch("[^\r\n]+") do
		local values = {}
		for value in line:gmatch("%S+") do
			values[#values + 1] = tonumber(value)
		end
		if not nodeCount then
			nodeCount = values[1]
		elseif #nodes < nodeCount then
			nodes[#nodes + 1] = { x = values[1], y = values[2], z = values[3], limit = values[4] }
			exits[#nodes] = {}
		else
			local a, b = nodes[values[1]], nodes[values[2]]
			local link = { a = values[1], b = values[2], x = values[3], y = values[4], dirX = values[5], dirY = values[6],
				lanes = { values[7], values[8] }, bothWays = values[9] == 1, median = values[10], lights = { values[11], values[12] } }
			link.length = math.max(0.1, getDistanceBetweenPoints2D(a.x, a.y, b.x, b.y))
			local along = ((link.x - a.x) * (b.x - a.x) + (link.y - a.y) * (b.y - a.y)) / (link.length * link.length)
			link.along = math.max(0, math.min(1, along)) -- where between a and b the point with the lanes and the light is
			link.z = a.z + (b.z - a.z) * link.along
			links[#links + 1] = link
			if link.lanes[1] > 0 then
				table.insert(exits[link.a], #links * 2 - 1)
			end
			if link.lanes[2] > 0 then
				table.insert(exits[link.b], #links * 2)
			end
			for cellX = math.floor(math.min(a.x, b.x) / CELL), math.floor(math.max(a.x, b.x) / CELL) do
				for cellY = math.floor(math.min(a.y, b.y) / CELL), math.floor(math.max(a.y, b.y) / CELL) do
					local key = cellX * 1000 + cellY
					cells[key] = cells[key] or {}
					table.insert(cells[key], #links)
				end
			end
		end
	end
end
load()

-- The link of a direction, with its nodes in driving order
local function getDirection(id)
	local link = links[math.floor((id + 1) / 2)]
	if id % 2 == 1 then
		return link, link.a, link.b, 1, 1
	end
	return link, link.b, link.a, 2, -1
end

-- The closest road to a place. Bridges above or roads below count as further away.
-- z can be nil if it's not known, for a place on the map
function TeslaRoads.getNearest(x, y, z)
	local best, bestDistance, bestAlong
	for cellX = math.floor((x - SEARCH_DISTANCE) / CELL), math.floor((x + SEARCH_DISTANCE) / CELL) do
		for cellY = math.floor((y - SEARCH_DISTANCE) / CELL), math.floor((y + SEARCH_DISTANCE) / CELL) do
			for _, index in ipairs(cells[cellX * 1000 + cellY] or {}) do
				local link = links[index]
				local a, b = nodes[link.a], nodes[link.b]
				local along = ((x - a.x) * (b.x - a.x) + (y - a.y) * (b.y - a.y)) / (link.length * link.length)
				along = math.max(0, math.min(1, along))
				local distance = getDistanceBetweenPoints2D(x, y, a.x + (b.x - a.x) * along, a.y + (b.y - a.y) * along)
				local height = z and math.abs(z - (a.z + (b.z - a.z) * along)) or 0
				distance = distance + math.max(0, height - 4) * 3
				if distance < (bestDistance or SEARCH_DISTANCE) then
					best, bestDistance, bestAlong = index, distance, along
				end
			end
		end
	end
	return best, bestDistance, bestAlong
end

-- The middle of a lane: how far to the right of the road's middle line. Lane 1 is the one furthest to the left.
-- The middle of the road there
function TeslaRoads.getPlace(index, along)
	local link = links[index]
	local a, b = nodes[link.a], nodes[link.b]
	return a.x + (b.x - a.x) * along, a.y + (b.y - a.y) * along, a.z + (b.z - a.z) * along
end

local function getLaneOffset(link, side, lane)
	if link.bothWays then
		return link.median / 2 + (lane - 0.5) * LANE
	end
	return (lane - 0.5 - link.lanes[side] / 2) * LANE
end

local function getLanePlace(id, along, lane, extra)
	local link, from, to, side, sign = getDirection(id)
	local a, b = nodes[from], nodes[to]
	local dirX, dirY = link.dirX * sign, link.dirY * sign
	local offset = getLaneOffset(link, side, lane or link.lanes[side]) + (extra or 0)
	return a.x + (b.x - a.x) * along + dirY * offset, a.y + (b.y - a.y) * along - dirX * offset, a.z + (b.z - a.z) * along, dirX, dirY
end

-- Where on a link the car can stop near a place: not in a junction and not between a traffic light and its junction
local function getStopAlong(id, along)
	local link, _, _, side = getDirection(id)
	local first, last = 9, link.length - 9
	if link.lights[side] > 0 then
		local lightAt = link.length * (side == 1 and link.along or 1 - link.along)
		last = math.min(last, lightAt - 7)
	end
	if first > last then
		return 0.5
	end
	return math.max(first, math.min(last, along * link.length)) / link.length
end

local function getAngle(id, nextId)
	local link, _, _, _, sign = getDirection(id)
	local nextLink, _, _, _, nextSign = getDirection(nextId)
	return TeslaRoute.getAngleBetween(link.dirX * sign, link.dirY * sign, nextLink.dirX * nextSign, nextLink.dirY * nextSign)
end

local function getSeconds(id, part)
	local link, from, to = getDirection(id)
	return link.length * part * 3.6 / ((nodes[from].limit + nodes[to].limit) / 2)
end

-- Where a car can go at the end of a link: { the next one, seconds for the turn, seconds for the next one }.
-- It's the same for every ride, so it's only worked out once.
local moves = {}

local function getMoves(id)
	if not moves[id] then
		local list = {}
		local link, _, to, side = getDirection(id)
		for _, nextId in ipairs(exits[to]) do
			if math.floor((nextId + 1) / 2) ~= math.floor((id + 1) / 2) then
				local turn = getAngle(id, nextId)
				if math.abs(turn) < 150 then
					local cost = (link.lights[side] > 0 and 5 or 0) + (turn > 40 and 5 or turn < -40 and 2 or 0)
					list[#list + 1] = { nextId, cost, getSeconds(nextId, 1) }
				end
			end
		end
		moves[id] = list
		list.isShort = link.length < 16
	end
	return moves[id]
end

-- The fastest way over the roads. starts and goals: { [direction] = { along = , cost = } }
-- pause is optional, it's called again and again so that a long search can be done in parts.
local function findPath(starts, goals, goalX, goalY, pause)
	local costs, previous, done = {}, {}, {}
	local heap, size = {}, 0

	local function push(cost, id, estimate)
		size = size + 1
		local place = size
		while place > 1 do
			local parent = math.floor(place / 2)
			if heap[parent][1] <= estimate then
				break
			end
			heap[place] = heap[parent]
			place = parent
		end
		heap[place] = { estimate, id, cost }
	end

	local function pop()
		local top, last = heap[1], heap[size]
		heap[size] = nil
		size = size - 1
		if size > 0 then
			local place = 1
			while true do
				local child = place * 2
				if child > size then
					break
				end
				if child < size and heap[child + 1][1] < heap[child][1] then
					child = child + 1
				end
				if heap[child][1] >= last[1] then
					break
				end
				heap[place] = heap[child]
				place = child
			end
			heap[place] = last
		end
		return top
	end

	-- costs are seconds at the end of a link. The goal's own link is a separate state, because it doesn't end there.
	local estimates = {}
	local function reach(id, cost, from)
		local known = costs[id]
		if not known or cost < known then
			costs[id], previous[id] = cost, from
			local estimate = id > 0 and estimates[id] or 0
			if id > 0 and not estimates[id] then
				local _, _, to = getDirection(id)
				local x, y = nodes[to].x - goalX, nodes[to].y - goalY
				estimate = math.sqrt(x * x + y * y) / 31
				estimates[id] = estimate
			end
			push(cost, id, cost + estimate)
		end
	end

	for id, start in pairs(starts) do
		reach(id, start.cost + getSeconds(id, 1 - start.along), nil)
		if goals[id] and goals[id].along > start.along + 0.01 then
			reach(-id, start.cost + goals[id].cost + getSeconds(id, goals[id].along - start.along), nil)
		end
	end
	local steps = 0
	while size > 0 do
		steps = steps + 1
		if pause and steps % 1500 == 0 then
			pause()
		end
		local entry = pop()
		local id = entry[2]
		if id < 0 then
			local path = { -id }
			local from = previous[id]
			while from do
				table.insert(path, 1, from)
				from = previous[from]
			end
			return path
		elseif not done[id] then
			done[id] = true
			local list = getMoves(id)
			for number = 1, #list do
				local move = list[number]
				local nextId = move[1]
				local cost = entry[3] + move[2]
				if list.isShort and previous[id] and math.abs(getAngle(previous[id], nextId)) > 140 then
					cost = cost + 60 -- turning around in a junction
				end
				reach(nextId, cost + move[3], id)
				if goals[nextId] then
					reach(-nextId, cost + goals[nextId].cost + getSeconds(nextId, goals[nextId].along), id)
				end
			end
		end
	end
	return nil
end

-- Which lane to be in: the right one, and the left one before turning left
local function getLanes(path)
	local lanes, untilTurn = {}, math.huge
	for index = #path, 1, -1 do
		local link, _, _, side = getDirection(path[index])
		if path[index + 1] then
			local turn = getAngle(path[index], path[index + 1])
			if turn > 40 then
				untilTurn = 0
			elseif turn < -40 then
				untilTurn = math.huge
			end
		end
		lanes[index] = untilTurn < 60 and 1 or link.lanes[side]
		untilTurn = untilTurn + link.length
	end
	return lanes
end

-- Big junctions consist of several short links. The ones across the driving direction would make the car swerve.
local function removeSwerves(knots)
	local index = 2
	while index < #knots do
		local before, knot, after = knots[index - 1], knots[index], knots[index + 1]
		if knot[7] == 0 and getDistanceBetweenPoints2D(before[1], before[2], after[1], after[2]) < 32
			and math.abs(TeslaRoute.getAngleBetween(before[4], before[5], after[4], after[5])) < 40
			and math.abs(TeslaRoute.getAngleBetween(before[4], before[5], knot[4], knot[5])) > 40 then
			before[6] = math.min(before[6], knot[6])
			table.remove(knots, index)
		else
			index = index + 1
		end
	end
end

-- The directions of a road in which it can stop at a place
local function getGoals(index, along, to)
	local goals = {}
	for id = index * 2 - 1, index * 2 do
		local link, _, _, side = getDirection(id)
		if link.lanes[side] > 0 then
			local part = getStopAlong(id, side == 1 and along or 1 - along)
			local x, y = getLanePlace(id, part)
			local other = getDirection(id)
			local farSide = other.bothWays and getDistanceBetweenPoints2D(x, y, to.x, to.y) > getDistanceBetweenPoints2D(to.x, to.y,
				getLanePlace(id, part, 1, -2 * getLaneOffset(other, side, 1)))
			goals[id] = { along = part, cost = farSide and (to.nearSide and 90 or 12) or 0 }
		end
	end
	return goals
end

-- How many metres a ride is, or nil. It doesn't matter in which direction it starts. pause: see findPath
function TeslaRoads.getDistance(from, to, pause)
	local fromIndex, _, fromAlong = TeslaRoads.getNearest(from.x, from.y, from.z)
	local toIndex, _, toAlong = TeslaRoads.getNearest(to.x, to.y, to.z)
	if not fromIndex or not toIndex then
		return nil
	end
	local starts, goals = {}, getGoals(toIndex, toAlong, to)
	for id = fromIndex * 2 - 1, fromIndex * 2 do
		local link, _, _, side = getDirection(id)
		if link.lanes[side] > 0 then
			starts[id] = { along = side == 1 and fromAlong or 1 - fromAlong, cost = 0 }
		end
	end
	local path = findPath(starts, goals, to.x, to.y, pause)
	if not path then
		return nil
	end

	local first, last = path[1], path[#path]
	local metres = goals[last].along * getDirection(last).length - starts[first].along * getDirection(first).length
	for number = 1, #path - 1 do
		metres = metres + getDirection(path[number]).length
	end
	return math.max(0, metres)
end

-- Plans a drive. from: x, y, z, heading and, if known, the direction it's on. to: x, y, z, and either
-- nearSide = true to only stop on that side of the road, or heading to end exactly there.
-- Returns the knots for TeslaRoute.build, and the direction it ends on.
function TeslaRoads.plan(from, to)
	local headingX, headingY = -math.sin(math.rad(from.heading)), math.cos(math.rad(from.heading))

	-- where it gets on the road
	local starts, onRoad = {}, false
	local function tryStart(index, along, distance)
		for id = index * 2 - 1, index * 2 do
			local link, _, _, side, sign = getDirection(id)
			if link.lanes[side] > 0 then
				local part = side == 1 and along or 1 - along
				local x, y, _, dirX, dirY = getLanePlace(id, part)
				local turn = math.abs(TeslaRoute.getAngleBetween(headingX, headingY, dirX, dirY))
				if turn < 50 and distance < 14 and getDistanceBetweenPoints2D(x, y, from.x, from.y) < 9 then
					starts, onRoad = { [id] = { along = part, cost = 0 } }, true
					return
				end
				starts[id] = { along = part, cost = turn / 15 }
			end
		end
	end
	if from.link then
		local index = math.floor((from.link + 1) / 2)
		local link = links[index]
		local a, b = nodes[link.a], nodes[link.b]
		local along = ((from.x - a.x) * (b.x - a.x) + (from.y - a.y) * (b.y - a.y)) / (link.length * link.length)
		if along > -0.2 and along < 1.2 then
			along = math.max(0, math.min(1, along))
			tryStart(index, along, getDistanceBetweenPoints2D(from.x, from.y, a.x + (b.x - a.x) * along, a.y + (b.y - a.y) * along))
		end
		if not onRoad then
			starts = {}
		end
	end
	if not onRoad then
		local index, distance, along = TeslaRoads.getNearest(from.x, from.y, from.z)
		if not index then
			return nil
		end
		tryStart(index, along, distance)
	end

	-- where it stops
	local index, _, along = TeslaRoads.getNearest(to.x, to.y, to.z)
	if not index then
		return nil
	end
	local goals = getGoals(index, along, to)

	local path = findPath(starts, goals, to.x, to.y)
	if not path then
		return nil
	end

	local lanes = getLanes(path)
	local knots = { { from.x, from.y, from.z, headingX, headingY, 48, 0 } }
	local function add(x, y, z, dirX, dirY, limit, light)
		local last = knots[#knots]
		local ahead = (x - last[1]) * last[4] + (y - last[2]) * last[5]
		if ahead < 4 and light == 0 and #knots > 1 then
			last[6] = math.min(last[6], limit)
			return
		end
		knots[#knots + 1] = { x, y, z, dirX, dirY, limit, light }
	end

	local start = starts[path[1]]
	if not onRoad then
		-- a slow curve from where it's parked to the lane
		local link, _, to = getDirection(path[1])
		local entry = math.min(1, start.along + 9 / link.length)
		local x, y, z, dirX, dirY = getLanePlace(path[1], entry, lanes[1])
		knots[1][6] = 15
		knots[2] = { x, y, z, dirX, dirY, nodes[to].limit, 0 }
		start = { along = entry }
	end
	local goal = goals[path[#path]]
	for number, id in ipairs(path) do
		local link, fromNode, toNode, side = getDirection(id)
		local part = side == 1 and link.along or 1 - link.along
		local isPassed = number == 1 and part * link.length < start.along * link.length + (onRoad and 5 or 4)
		local isBehindGoal = number == #path and part * link.length > goal.along * link.length - 6
		if number == 1 then
			knots[#knots][6] = isPassed and nodes[toNode].limit or math.min(nodes[fromNode].limit, nodes[toNode].limit)
			if not onRoad then
				knots[1][6] = 15
			end
		end
		if not isPassed and not isBehindGoal then
			local offset = getLaneOffset(link, side, lanes[number])
			local _, _, _, dirX, dirY = getLanePlace(id, part, lanes[number])
			add(link.x + dirY * offset, link.y - dirX * offset, link.z, dirX, dirY, nodes[toNode].limit, link.lights[side])
		end
	end

	removeSwerves(knots)

	local x, y, z, dirX, dirY = getLanePlace(path[#path], goal.along, nil, PULL_OVER)
	local last = knots[#knots]
	if (x - last[1]) * dirX + (y - last[2]) * dirY > 14 then
		-- stays in its lane until shortly before it stops
		local link = getDirection(path[#path])
		local laneX, laneY, laneZ = getLanePlace(path[#path], math.max(0, goal.along - 12 / link.length))
		if (laneX - last[1]) * dirX + (laneY - last[2]) * dirY > 4 then
			knots[#knots + 1] = { laneX, laneY, laneZ, dirX, dirY, last[6], 0 }
		end
	end
	knots[#knots + 1] = { x, y, z, dirX, dirY, 48, 0 }
	if to.heading then
		knots[#knots][6] = 15
		knots[#knots + 1] = { to.x, to.y, to.z, -math.sin(math.rad(to.heading)), math.cos(math.rad(to.heading)), 15, 0 }
	end
	return knots, path[#path]
end
