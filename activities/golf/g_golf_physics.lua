--[[
	How the ball flies, bounces and rolls. The server and every player calculate the same shot and get the same result, so only
	the shot itself is sent.
	A shot: { club = number, angle = , power = 0 to 1, side = -1 (left) to 1 (right), 0 is a perfect hit }
	The wind: { angle = the way it blows, speed = metres per second }
]]

local STEP = 0.01 -- seconds
local MAX_TIME = 45
local GRAVITY = 9.81
local DRAG, LIFT = 0.0045, 0.0016
local SIDE_ANGLE, SIDE_CURVE = math.rad(5), 0.0011 -- of a hit that is completely wrong
local BALL = 0.05
local CUP = 0.115
local CUP_SPEED = 1.9 -- faster balls jump over the hole
local FLAG_HEIGHT, FLAG_RADIUS = 2.3, 0.08
local ROLL_SPEED = 0.45 -- slower balls don't bounce any more
local STOP_SPEED = 0.05
local LEAVES = 3.2
local MIN_LAND = 0.35 -- a new ball isn't placed closer to the water, in metres of height

-- [club] = speed of the full shot, how much less power needs less speed. g_golf.lua has the distances that belong to it
local SPEEDS = {
	{ 74.5, 0.614 }, { 64.5, 0.608 }, { 54.25, 0.611 }, { 45.35, 0.607 }, { 37.55, 0.601 }, { 31.5, 0.587 }, { 24.8, 0.565 }, { 4.85, 0.5 },
}

local sin, cos, sqrt, abs = math.sin, math.cos, math.sqrt, math.abs

--[[
	from: { x, y, z } of the ball, cup: { x, y, z } or nothing for the driving range
	Returns { x, y, z, time =, isIn =, isWater =, isOut =, carry =, dropX =, dropY = } and, with a table as path, fills it with
	x, y, z for each 0.02 seconds.
]]
function Golf.simulate(from, shot, wind, cup, path, sounds)
	local club, speed = Golf.CLUBS[shot.club], SPEEDS[shot.club]
	local getHeight, getSurface = Golf.getHeight, Golf.getSurface
	local x, y, z = from[1], from[2], getHeight(from[1], from[2])
	if from[3] and from[3] > z then
		z = from[3] -- the mats of the driving range
	end
	local surface = from.surface or getSurface(x, y)
	local side = shot.side * Golf.SURFACES[surface].wild
	local angle = shot.angle - side * (club.isPutter and 0.35 or 1) * SIDE_ANGLE
	local loft = math.rad(club.loft)
	local start = speed[1] * shot.power ^ speed[2] * Golf.getPower(club, surface) ^ 0.6
	local vx, vy, vz = cos(angle) * cos(loft) * start, sin(angle) * cos(loft) * start, sin(loft) * start
	local windX, windY = cos(wind.angle) * wind.speed, sin(wind.angle) * wind.speed
	local curveX, curveY = sin(shot.angle) * side * SIDE_CURVE, -cos(shot.angle) * side * SIDE_CURVE -- to the right
	local isRolling = club.isPutter or false
	local startX, startY = x, y
	local dropX, dropY = x, y
	local result = {}
	local time, count = 0, 0
	z = z + BALL

	while time < MAX_TIME do
		time, count = time + STEP, count + 1
		local ground
		if isRolling then
			surface = getSurface(x, y)
			local slopeX, slopeY = Golf.getSlope(x, y)
			local pace = sqrt(vx * vx + vy * vy)
			local friction = Golf.SURFACES[surface].roll * GRAVITY
			if pace < STOP_SPEED and sqrt(slopeX * slopeX + slopeY * slopeY) * GRAVITY < friction * 1.6 then
				break
			end
			local slower = pace > 0 and math.min(1, friction * STEP / pace) or 0
			vx = vx - slopeX * GRAVITY * STEP - vx * slower
			vy = vy - slopeY * GRAVITY * STEP - vy * slower
			x, y = x + vx * STEP, y + vy * STEP
			ground = getHeight(x, y)
			z = ground + BALL
		else
			local height = z - getHeight(x, y)
			local blow = math.max(0, math.min(1, 0.35 + height / 12))
			local ax, ay = vx - windX * blow, vy - windY * blow
			local pace = sqrt(ax * ax + ay * ay + vz * vz)
			local flat = sqrt(vx * vx + vy * vy)
			vx = vx + (-DRAG * pace * ax + curveX * pace * pace) * STEP
			vy = vy + (-DRAG * pace * ay + curveY * pace * pace) * STEP
			vz = vz + (-GRAVITY - DRAG * pace * vz + LIFT * pace * flat) * STEP
			x, y, z = x + vx * STEP, y + vy * STEP, z + vz * STEP
			ground = getHeight(x, y)
			if z <= ground + BALL and ground > -0.2 then
				surface = getSurface(x, y)
				local values = Golf.SURFACES[surface]
				if not result.carry then
					result.carry = Golf.getDistance(startX, startY, x, y)
				end
				local slopeX, slopeY = Golf.getSlope(x, y)
				local length = sqrt(slopeX * slopeX + slopeY * slopeY + 1)
				local nx, ny, nz = -slopeX / length, -slopeY / length, 1 / length
				local into = vx * nx + vy * ny + vz * nz
				z = ground + BALL
				if into < 0 then
					if sounds then
						table.insert(sounds, { time, "ground", surface, -into })
					end
					local slide = math.max(0.08, values.slide - club.spin * (surface == "green" and 0.75 or 0.45) * math.min(1, -into / 9))
					local up = -into * values.bounce
					vx, vy, vz = (vx - into * nx) * slide + up * nx, (vy - into * ny) * slide + up * ny, (vz - into * nz) * slide + up * nz
					if up < ROLL_SPEED then
						isRolling = true
					end
				end
			end
		end

		if ground < 0 and z <= BALL then
			result.isWater = true
			z = 0
			break
		elseif ground > MIN_LAND then
			dropX, dropY = x, y
		end

		local trees = Golf.getTreesNear(x, y)
		if trees then
			for _, tree in ipairs(trees) do
				local dx, dy = x - tree.x, y - tree.y
				local distance = sqrt(dx * dx + dy * dy)
				if distance < tree.radius + BALL and z < tree.z + tree.height and distance > 0.001 then
					local nx, ny = dx / distance, dy / distance
					local into = vx * nx + vy * ny
					if into < 0 then
						vx, vy, vz = (vx - 1.4 * into * nx) * 0.7, (vy - 1.4 * into * ny) * 0.7, vz * 0.7
						x, y = tree.x + nx * (tree.radius + BALL), tree.y + ny * (tree.radius + BALL)
						if sounds then
							table.insert(sounds, { time, "tree", surface, -into })
						end
					end
				elseif distance < tree.leaves and abs(z - tree.middle) < tree.leaves * 0.75 then
					local left = 1 - LEAVES * STEP
					vx, vy, vz = vx * left, vy * left, vz * left
				end
			end
		end

		if cup then
			local dx, dy = x - cup[1], y - cup[2]
			local distance = sqrt(dx * dx + dy * dy)
			if distance < CUP and z < ground + 0.12 then
				local pace = sqrt(vx * vx + vy * vy)
				if pace < CUP_SPEED then
					result.isIn = true
					x, y, z = cup[1], cup[2], ground - 0.06
					break
				elseif isRolling then -- over the edge of the hole
					vx, vy = vx * 0.93, vy * 0.93
				end
			elseif distance < FLAG_RADIUS + BALL and not isRolling and z < ground + FLAG_HEIGHT and not result.hitFlag then
				result.hitFlag = true
				vx, vy, vz = -vx * 0.08, -vy * 0.08, vz * 0.3
				if sounds then
					table.insert(sounds, { time, "flag", surface, 5 })
				end
			end
		end

		if path and count % 2 == 0 then
			local index = #path
			path[index + 1], path[index + 2], path[index + 3] = x, y, z
		end
	end

	result.x, result.y, result.z, result.time = x, y, z, time
	result.surface = result.isWater and "water" or getSurface(x, y)
	result.isOut = result.surface == "pave" or not Golf.isOnIsland(x, y)
	result.dropX, result.dropY = dropX, dropY
	result.carry = result.carry or 0
	if path then
		local index = #path
		path[index + 1], path[index + 2], path[index + 3] = x, y, z
	end
	return result
end

-- For the tests: other speeds for the clubs
function Golf.setSpeeds(club, speed, curve)
	SPEEDS[club] = { speed, curve }
end
