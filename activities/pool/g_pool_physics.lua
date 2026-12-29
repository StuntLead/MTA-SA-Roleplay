--[[
	How the balls move. The server uses it to know how a shot ends, and every game near the table to show it. It's only
	made of plus, minus, times and roots, and starts from the same numbers, so it comes out the same everywhere.

	A ball: x, y, speed vx, vy, and spin wx, wy (rolling) and wz (to the side). The units are metres and seconds.
]]

local GRAVITY = 9.81
local SLIDING = 0.2 -- friction of a ball that slides over the cloth
local ROLLING = 0.30 -- how much a rolling ball slows down, m/s2
local SPIN_LOSS = 14 -- of the spin to the side, rad/s2
local BALL_BOUNCE = 0.95
local CUSHION_BOUNCE = 0.78
local CUSHION_GRIP = 0.16
local STOP_SPEED = 0.012
local STEP_LENGTH = 0.011 -- the fastest ball moves this far in one step
local LONGEST_STEP = 0.012
local MAX_TIME = 20

local R = Pool.RADIUS
local HALF_LENGTH, HALF_WIDTH = Pool.HALF_LENGTH, Pool.HALF_WIDTH
local MIDDLE_GAP = 0.080 -- half of the opening of the pockets in the middle
local LONG_END, SHORT_END = 0.8795, 0.4305 -- where the cushions end at the corners

-- The ends of the cushions, a ball can hit them
local CORNERS = {}
for _, x in ipairs({ -1, 1 }) do
	for _, y in ipairs({ -1, 1 }) do
		table.insert(CORNERS, { x * MIDDLE_GAP, y * HALF_WIDTH })
		table.insert(CORNERS, { x * LONG_END, y * HALF_WIDTH })
		table.insert(CORNERS, { x * HALF_LENGTH, y * SHORT_END })
	end
end

local abs, sqrt, min, max = math.abs, math.sqrt, math.min, math.max

-- One step of a ball on the cloth
local function move(ball, time)
	local slipX, slipY = ball.vx - R * ball.wy, ball.vy + R * ball.wx
	local slip = sqrt(slipX * slipX + slipY * slipY)
	local change = 3.5 * SLIDING * GRAVITY * time
	local x, y = ball.vx, ball.vy
	if slip > change then
		local forceX, forceY = -SLIDING * GRAVITY * slipX / slip * time, -SLIDING * GRAVITY * slipY / slip * time
		ball.vx, ball.vy = ball.vx + forceX, ball.vy + forceY
		ball.wx, ball.wy = ball.wx + 2.5 / R * forceY, ball.wy - 2.5 / R * forceX
	else
		ball.vx, ball.vy = ball.vx - slipX * 2 / 7, ball.vy - slipY * 2 / 7
		local speed = sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
		local new = speed - ROLLING * time
		if new < STOP_SPEED then
			ball.vx, ball.vy, ball.wx, ball.wy, ball.wz = 0, 0, 0, 0, 0
			ball.isMoving = false
		else
			ball.vx, ball.vy = ball.vx * new / speed, ball.vy * new / speed
			ball.wx, ball.wy = -ball.vy / R, ball.vx / R
		end
	end
	ball.x, ball.y = ball.x + (x + ball.vx) / 2 * time, ball.y + (y + ball.vy) / 2 * time
	if ball.wz ~= 0 then
		local loss = SPIN_LOSS * time
		ball.wz = abs(ball.wz) <= loss and 0 or ball.wz - (ball.wz > 0 and loss or -loss)
	end
end

-- Bounces off a cushion. (normalX, normalY) points away from it, depth is how far the ball is in it
local function bounce(ball, normalX, normalY, depth)
	local into = ball.vx * normalX + ball.vy * normalY
	ball.x, ball.y = ball.x + normalX * depth, ball.y + normalY * depth
	if into >= 0 then
		return 0
	end
	local alongX, alongY = -normalY, normalX
	local along = ball.vx * alongX + ball.vy * alongY
	local slip = along - R * ball.wz
	local grip = min(abs(slip) * 2 / 7, CUSHION_GRIP * (1 + CUSHION_BOUNCE) * -into) * (slip > 0 and 1 or -1)
	along = along - grip
	ball.wz = ball.wz + 2.5 / R * grip
	local out = -into * CUSHION_BOUNCE
	ball.vx, ball.vy = normalX * out + alongX * along, normalY * out + alongY * along
	-- the cushion takes most of the rolling away and turns it around
	ball.wx, ball.wy = ball.wx * 0.12 - ball.vy / R * 0.7, ball.wy * 0.12 + ball.vx / R * 0.7
	ball.isMoving = true
	return -into
end

local function hitCushions(ball)
	local x, y = ball.x, ball.y
	local sideX, sideY = x > 0 and 1 or -1, y > 0 and 1 or -1
	local strength = 0
	local deepX, deepY = abs(x) - (HALF_LENGTH - R), abs(y) - (HALF_WIDTH - R)
	if deepY > 0 and abs(x) > MIDDLE_GAP and abs(x) < LONG_END then
		strength = bounce(ball, 0, -sideY, deepY)
	end
	if deepX > 0 and abs(y) < SHORT_END then
		strength = max(strength, bounce(ball, -sideX, 0, deepX))
	end
	if deepX > 0 or deepY > 0 then
		for _, corner in ipairs(CORNERS) do
			local distanceX, distanceY = ball.x - corner[1], ball.y - corner[2]
			local distance = distanceX * distanceX + distanceY * distanceY
			if distance < R * R and distance > 0 then
				distance = sqrt(distance)
				strength = max(strength, bounce(ball, distanceX / distance, distanceY / distance, R - distance))
			end
		end
	end
	return strength
end

local function getPocket(ball)
	local isOut = abs(ball.x) > HALF_LENGTH + 0.03 or abs(ball.y) > HALF_WIDTH + 0.05
	local nearest, shortest
	for index, pocket in ipairs(Pool.POCKETS) do
		local distance = (ball.x - pocket[1]) ^ 2 + (ball.y - pocket[2]) ^ 2
		if distance < Pool.POCKET_RADIUS ^ 2 then
			return index
		elseif not shortest or distance < shortest then
			nearest, shortest = index, distance
		end
	end
	return isOut and nearest or nil
end

-- Two balls touch: goes back to the moment they met, so the direction is exact. Returns how hard it was.
local function collide(first, second, time)
	local x, y = second.x - first.x, second.y - first.y
	local square = x * x + y * y
	if square >= 4 * R * R then
		return 0
	end
	local speedX, speedY = second.vx - first.vx, second.vy - first.vy
	local closing = x * speedX + y * speedY
	if closing >= 0 then
		-- they already move apart, but still lie in each other
		local distance = sqrt(square)
		if distance > 0 and 2 * R - distance > 0.0001 then
			local push = (2 * R - distance) / 2 / distance
			first.x, first.y, second.x, second.y = first.x - x * push, first.y - y * push, second.x + x * push, second.y + y * push
		end
		return 0
	end
	local speed = speedX * speedX + speedY * speedY
	local root = closing * closing - speed * (square - 4 * R * R)
	local back = min(time, max(0, (closing + sqrt(max(0, root))) / speed))
	first.x, first.y, second.x, second.y = first.x - first.vx * back, first.y - first.vy * back, second.x - second.vx * back, second.y - second.vy * back
	x, y = second.x - first.x, second.y - first.y
	local distance = sqrt(x * x + y * y)
	x, y = x / distance, y / distance
	local impact = -(speedX * x + speedY * y)
	if impact > 0 then
		local half = impact * (1 + BALL_BOUNCE) / 2
		first.vx, first.vy, second.vx, second.vy = first.vx - half * x, first.vy - half * y, second.vx + half * x, second.vy + half * y
	end
	first.x, first.y, second.x, second.y = first.x + first.vx * back, first.y + first.vy * back, second.x + second.vx * back, second.y + second.vy * back
	first.isMoving, second.isMoving = true, true
	return max(0, impact)
end

--[[
	balls and shot: as they come over the network. With isView the way of every ball is kept too.
	Returns { time, balls (not packed), first = the ball that the cue ball hit first, hasCushion = a ball touched a cushion
	after that, potted = { { number, pocket, time }, ... } in order, frames, sounds = { { time, kind, strength, x, y } } }
]]
function Pool.simulate(packedBalls, packedShot, isView)
	local angle, power, side, height = Pool.unpackShot(packedShot)
	local balls, list = {}, {}
	for number, place in pairs(Pool.unpack(packedBalls)) do
		balls[number] = { number = number, x = place[1], y = place[2], vx = 0, vy = 0, wx = 0, wy = 0, wz = 0, isMoving = false }
	end
	for number = 0, 15 do -- always in the same order
		if balls[number] then
			list[#list + 1] = balls[number]
		end
	end

	-- the cue: spin is limited, or it would slip off
	local reach = sqrt(side * side + height * height)
	if reach > 1 then
		side, height = side / reach, height / reach
	end
	local speed = 0.18 + (Pool.MAX_SPEED - 0.18) * power ^ 1.6
	local directionX, directionY = math.cos(angle), math.sin(angle)
	local cue = balls[0]
	cue.vx, cue.vy, cue.isMoving = directionX * speed, directionY * speed, true
	local roll = 2.5 * height * 0.5 * speed / R
	cue.wx, cue.wy, cue.wz = -directionY * roll, directionX * roll, 2.5 * side * 0.5 * speed / R

	local result = { potted = {}, frames = {}, sounds = {}, hasCushion = false }
	local time = 0
	local function addFrame()
		local frame = { time }
		for _, ball in ipairs(list) do
			if not ball.isPotted then
				frame[#frame + 1] = ball.number
				frame[#frame + 1] = ball.x
				frame[#frame + 1] = ball.y
			end
		end
		result.frames[#result.frames + 1] = frame
	end
	local function addSound(kind, strength, ball)
		if isView and #result.sounds < 80 then
			result.sounds[#result.sounds + 1] = { time, kind, strength, ball.x, ball.y }
		end
	end
	if isView then
		addFrame()
	end

	while time < MAX_TIME do
		local fastest, isAnyMoving = 0, false
		for _, ball in ipairs(list) do
			if ball.isMoving and not ball.isPotted then
				isAnyMoving = true
				fastest = max(fastest, ball.vx * ball.vx + ball.vy * ball.vy)
			end
		end
		if not isAnyMoving then
			break
		end
		local step = min(LONGEST_STEP, STEP_LENGTH / max(0.001, sqrt(fastest)))
		time = time + step
		for _, ball in ipairs(list) do
			if ball.isMoving and not ball.isPotted then
				move(ball, step)
			end
		end
		for index = 1, #list do
			local ball = list[index]
			if not ball.isPotted then
				for other = index + 1, #list do
					local second = list[other]
					if not second.isPotted and (ball.isMoving or second.isMoving) then
						local x = second.x - ball.x
						if x < 2 * R and x > -2 * R then
							local strength = collide(ball, second, step)
							if strength > 0 then
								if ball.number == 0 and not result.first then
									result.first = second.number
								end
								if strength > 0.05 then
									addSound("ball", strength, ball)
								end
							end
						end
					end
				end
			end
		end
		for _, ball in ipairs(list) do
			if ball.isMoving and not ball.isPotted then
				local pocket = getPocket(ball)
				if pocket then
					ball.isPotted, ball.isMoving = true, false
					result.potted[#result.potted + 1] = { ball.number, pocket, time }
					addSound("pocket", 1, ball)
				else
					local strength = hitCushions(ball)
					if strength > 0 then
						result.hasCushion = result.hasCushion or result.first ~= nil
						if strength > 0.1 then
							addSound("cushion", strength, ball)
						end
					end
				end
			end
		end
		if isView then
			addFrame()
		end
	end

	result.time = time
	result.balls = {}
	for _, ball in ipairs(list) do
		if not ball.isPotted then
			result.balls[ball.number] = { ball.x, ball.y }
		end
	end
	return result
end
