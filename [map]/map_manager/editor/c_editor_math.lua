--[[
	The maths of the map editor.

	The axes of an object are its right, front and up directions, each a list of x, y and z. A box is a list of the
	lowest x, y and z of a model and then the highest ones, seen from its own position.
]]

EditorMath = {}

function EditorMath.round(value, step)
	return math.floor(value / step + 0.5) * step
end

-- The same angle between -180 and 180 degrees.
function EditorMath.getShortAngle(angle)
	angle = (angle + 180) % 360 - 180
	return angle == -180 and 180 or angle
end

function EditorMath.dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

function EditorMath.getAxes(rx, ry, rz)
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

-- The rotation that gives an object these axes.
function EditorMath.getAngles(axes)
	local right, front, up = axes[1], axes[2], axes[3]
	local rx = math.asin(math.max(-1, math.min(1, front[3])))
	local ry, rz
	if math.abs(front[3]) > 0.99999 then
		-- It points straight up or down, where two of the angles do the same thing.
		ry, rz = 0, math.atan2(right[2], right[1])
	else
		ry, rz = math.atan2(-right[3], up[3]), math.atan2(-front[1], front[2])
	end
	return math.deg(rx), math.deg(ry), math.deg(rz)
end

-- A direction or offset after turning it around a line through the middle.
function EditorMath.turn(vector, line, angle)
	local sin, cos = math.sin(math.rad(angle)), math.cos(math.rad(angle))
	local x, y, z = vector[1], vector[2], vector[3]
	local along = EditorMath.dot(vector, line) * (1 - cos)
	return {
		x * cos + (line[2] * z - line[3] * y) * sin + line[1] * along,
		y * cos + (line[3] * x - line[1] * z) * sin + line[2] * along,
		z * cos + (line[1] * y - line[2] * x) * sin + line[3] * along,
	}
end

-- An entry after turning it around a line through a point.
function EditorMath.turnEntry(entry, point, line, angle)
	local offset = EditorMath.turn({ entry.x - point[1], entry.y - point[2], entry.z - point[3] }, line, angle)
	local axes = EditorMath.getAxes(entry.rx, entry.ry, entry.rz)
	for index = 1, 3 do
		axes[index] = EditorMath.turn(axes[index], line, angle)
	end
	local rx, ry, rz = EditorMath.getAngles(axes)
	return EditorMath.change(entry, {
		x = point[1] + offset[1], y = point[2] + offset[2], z = point[3] + offset[3],
		rx = rx, ry = ry, rz = rz,
	})
end

-- A copy of an entry with other values. Entries themselves never change, so that undo can go back to them.
function EditorMath.change(entry, values)
	local copy = {}
	for field, value in pairs(entry) do
		copy[field] = value
	end
	for field, value in pairs(values) do
		copy[field] = value
	end
	return copy
end

-- The corners of a box in the world, numbered from 0 to 7: 1 is added for the right side, 2 for the front and 4 for
-- the top.
function EditorMath.getCorners(entry, box)
	local axes = EditorMath.getAxes(entry.rx, entry.ry, entry.rz)
	local right, front, up = axes[1], axes[2], axes[3]
	local scale = entry.scale or 1
	local corners = {}
	for corner = 0, 7 do
		local x = box[corner % 2 == 0 and 1 or 4] * scale
		local y = box[math.floor(corner / 2) % 2 == 0 and 2 or 5] * scale
		local z = box[corner < 4 and 3 or 6] * scale
		corners[corner] = {
			entry.x + right[1] * x + front[1] * y + up[1] * z,
			entry.y + right[2] * x + front[2] * y + up[2] * z,
			entry.z + right[3] * x + front[3] * y + up[3] * z,
		}
	end
	return corners
end

-- How far a list of corners reaches along a direction: the lowest and the highest value.
function EditorMath.getReach(cornerLists, direction)
	local lowest, highest = math.huge, -math.huge
	for _, corners in ipairs(cornerLists) do
		for corner = 0, 7 do
			local value = EditorMath.dot(corners[corner], direction)
			lowest, highest = math.min(lowest, value), math.max(highest, value)
		end
	end
	return lowest, highest
end

-- LINING UP: one group of objects moves, and its sides should meet the sides of an object next to it.

-- Whether two objects are turned the same way, or a quarter, a half or three quarters further.
local function areAxesInLine(axes, otherAxes)
	for _, axis in ipairs(axes) do
		for _, other in ipairs(otherAxes) do
			local alignment = math.abs(EditorMath.dot(axis, other))
			if alignment > 0.001 and alignment < 0.9999 then
				return false
			end
		end
	end
	return true
end

-- What is needed to line up with one object, or nil if it is turned differently. The corners of the moving group are
-- the ones from before it moved.
function EditorMath.getNeighbour(axes, corners, movingAxes, movingCorners)
	if not areAxesInLine(axes, movingAxes) then
		return nil
	end
	local neighbour = { axes = axes, low = {}, high = {}, movingLow = {}, movingHigh = {} }
	for index = 1, 3 do
		neighbour.low[index], neighbour.high[index] = EditorMath.getReach({ corners }, axes[index])
		neighbour.movingLow[index], neighbour.movingHigh[index] = EditorMath.getReach(movingCorners, axes[index])
	end
	return neighbour
end

local function getNearest(first, second, reach)
	local nearest = math.abs(first) <= math.abs(second) and first or second
	return math.abs(nearest) <= reach and nearest or nil
end

-- Compares the group with a neighbour along each of its directions: how far apart they are, which is negative when
-- they overlap, how far to go until two sides touch, and how far until two sides are level. Nil if the group isn't next
-- to the neighbour at all.
local function compare(neighbour, moved, reach)
	local gaps, touches, levels = {}, {}, {}
	for index = 1, 3 do
		local distance = EditorMath.dot(moved, neighbour.axes[index])
		local low, high = neighbour.movingLow[index] + distance, neighbour.movingHigh[index] + distance
		local otherLow, otherHigh = neighbour.low[index], neighbour.high[index]
		gaps[index] = math.max(otherLow - high, low - otherHigh)
		if gaps[index] > reach then
			return nil
		end
		touches[index] = getNearest(otherHigh - low, otherLow - high, reach)
		levels[index] = getNearest(otherLow - low, otherHigh - high, reach)
	end
	return gaps, touches, levels
end

-- For moving along one line: how much further, or nil if nothing is close enough.
function EditorMath.fitAlongLine(neighbours, direction, distance, reach)
	local moved = { direction[1] * distance, direction[2] * distance, direction[3] * distance }
	local best
	for _, neighbour in ipairs(neighbours) do
		local gaps, touches, levels = compare(neighbour, moved, reach)
		for index = 1, gaps and 3 or 0 do
			local alignment = EditorMath.dot(neighbour.axes[index], direction)
			if math.abs(alignment) > 0.9999 then
				local fit = getNearest(touches[index] or math.huge, levels[index] or math.huge, reach)
				if fit and (not best or math.abs(fit) < math.abs(best)) then
					best = fit * (alignment > 0 and 1 or -1)
				end
			end
		end
	end
	return best
end

-- For moving freely: the new place of the group, and whether it lines up with something. It touches one side of a
-- neighbour and is level with the others, like the next piece of a wall, or it is only level, like a crate on a crate.
function EditorMath.fitFreely(neighbours, moved, reach)
	local best, bestScore, bestNeighbour
	local function try(neighbour, fits, score)
		if not bestScore or score < bestScore then
			best, bestScore, bestNeighbour = fits, score, neighbour
		end
	end

	for _, neighbour in ipairs(neighbours) do
		local gaps, touches, levels = compare(neighbour, moved, reach)
		for index = 1, gaps and 3 or 0 do
			if math.abs(neighbour.axes[index][3]) < 0.01 then
				if touches[index] then
					local fits, canTouch = {}, true
					for other = 1, 3 do
						fits[other] = other == index and touches[index] or levels[other]
						canTouch = canTouch and (fits[other] ~= nil or gaps[other] < -reach) -- else it would only be a corner
					end
					if canTouch then
						try(neighbour, fits, math.abs(touches[index]))
					end
				end
				if levels[index] then
					try(neighbour, levels, reach + math.abs(levels[index]))
				end
			end
		end
	end
	if not best then
		return moved, false
	end
	for index = 1, 3 do
		local axis, fit = bestNeighbour.axes[index], best[index] or 0
		moved = { moved[1] + axis[1] * fit, moved[2] + axis[2] * fit, moved[3] + axis[3] * fit }
	end
	return moved, true
end
