--[[
	The ball on the lane, and the pins that knock each other over.

	Seen from above, a pin is a round thing while it stands and gets longer the more it leans. Its weight, turning and falling
	are real, so a ball between the first and the second row does what it does on a real lane.

	The first 12 metres of the lane are oiled: a ball with a curve only turns after them.
]]

local STEP = 1 / 400 -- seconds
local STEPS_PER_FRAME = 4 -- the frames for showing it are 1/100 seconds
local OIL_END = 12
local OIL_CURVE, DRY_CURVE = 0.1, 1.15 -- metres per second in a second
local OIL_BRAKE, DRY_BRAKE = 0.12, 0.45
local MISS_ANGLE = math.rad(1.7) -- how far a bad third click turns the ball
local MISS_CURVE = 0.25
local BALL_MASS, PIN_MASS = 6.4, 1.55
local BALL_BOUNCE, PIN_BOUNCE, WALL_BOUNCE = 0.6, 0.5, 0.3
local GRAVITY = 9.81
local TIP = 0.176 -- radians a pin can lean without falling
local PIN_LENGTH_DOWN, PIN_LENGTH_UP = 0.085, 0.16 -- from the middle of its weight to both ends
local BELLY, HEAD = 0.0605, 0.034 -- radius
local TIPPING = 0.5 -- how much a hit below the middle turns a pin over
local LEAN_INERTIA, ROUND_INERTIA = 0.0095, 0.0014 -- for one kilogram
local SLIDE, ROLL = 0.35, 0.2 -- friction
local LONGEST = 3.6 -- seconds after the first hit
local CLOSE = 0.52 -- pins further apart can't touch
local R = Bowling.BALL_RADIUS
local HALF_PI = math.pi / 2

local sin, cos, sqrt, abs, max, min = math.sin, math.cos, math.sqrt, math.abs, math.max, math.min

-- pin: x, y = middle of its weight, vx, vy, leanX, leanY = how far and where to it leans (radians), wx, wy = how fast,
-- spin = turning on the floor, z, vz = hopping, isDown, isAwake, isInPit

local function getEnds(pin)
	local lean = sqrt(pin.leanX * pin.leanX + pin.leanY * pin.leanY)
	if lean < 0.12 then
		pin.isLong = false
		return
	end
	local reach = sin(min(lean, HALF_PI)) / lean
	local dx, dy = pin.leanX * reach, pin.leanY * reach
	pin.isLong = true
	pin.ax, pin.ay = pin.x - dx * PIN_LENGTH_DOWN, pin.y - dy * PIN_LENGTH_DOWN
	pin.dx, pin.dy = dx * (PIN_LENGTH_DOWN + PIN_LENGTH_UP), dy * (PIN_LENGTH_DOWN + PIN_LENGTH_UP)
	pin.size = pin.dx * pin.dx + pin.dy * pin.dy
	pin.lean = lean
end

-- The place of a pin that is nearest to a point: x, y, radius there, part (0 = foot, 1 = head)
local function getNearest(pin, x, y)
	if not pin.isLong then
		return pin.x, pin.y, BELLY, 0.344
	end
	local part = ((x - pin.ax) * pin.dx + (y - pin.ay) * pin.dy) / pin.size
	part = part < 0 and 0 or part > 1 and 1 or part
	return pin.ax + pin.dx * part, pin.ay + pin.dy * part, part < 0.45 and BELLY or BELLY + (HEAD - BELLY) * (part - 0.45) / 0.55, part
end

-- How high the middle of a pin is, and a part of it
local function getHeights(pin, part)
	if not pin.isLong then
		return Bowling.PIN_CENTER, 0.114
	end
	local lean = min(pin.lean, HALF_PI)
	local center = Bowling.PIN_CENTER * cos(lean) + 0.055 * sin(lean)
	return center, center + (part * (PIN_LENGTH_DOWN + PIN_LENGTH_UP) - PIN_LENGTH_DOWN) * cos(lean)
end

-- Pushes a pin at a point with an impulse, at this height
local function push(pin, impulseX, impulseY, atX, atY, height, center)
	pin.isAwake = true
	pin.vx, pin.vy = pin.vx + impulseX / PIN_MASS, pin.vy + impulseY / PIN_MASS
	local along = pin.isLong and min(1, sin(min(pin.lean, HALF_PI))) or 0
	local turn = ((atX - pin.x) * impulseY - (atY - pin.y) * impulseX) / (PIN_MASS * (ROUND_INERTIA + LEAN_INERTIA * along * along))
	pin.spin = pin.spin + turn * along
	if not pin.isDown then
		local tip = (height - center) / (PIN_MASS * LEAN_INERTIA) * TIPPING
		pin.wx, pin.wy = pin.wx + impulseX * tip, pin.wy + impulseY * tip
		local speed = sqrt(impulseX * impulseX + impulseY * impulseY) / PIN_MASS
		if speed > 1.5 and pin.z <= 0 then
			pin.vz = min(1.5, speed * 0.11)
		end
	end
end

local function getTurnShare(pin, atX, atY, normalX, normalY)
	if not pin.isLong then
		return 0
	end
	local along = sin(min(pin.lean, HALF_PI))
	local arm = (atX - pin.x) * normalY - (atY - pin.y) * normalX
	return arm * arm * along * along / (PIN_MASS * (ROUND_INERTIA + LEAN_INERTIA * along * along))
end

-- How long ago two round things that overlap now have touched. dx, dy: from one to the other, vx, vy: their speed to each other
local function getTouch(dx, dy, vx, vy, reach)
	local a = vx * vx + vy * vy
	if a < 0.01 then
		return 0
	end
	local b = dx * vx + dy * vy
	local c = dx * dx + dy * dy - reach * reach
	local root = b * b - a * c
	if root <= 0 then
		return 0
	end
	return max(0, min(STEP * 1.5, (b + sqrt(root)) / a))
end

local function hitBall(ball, pin)
	local px, py, radius, part = getNearest(pin, ball.x, ball.y)
	local dx, dy = px - ball.x, py - ball.y
	local reach = R + radius
	if dx * dx + dy * dy >= reach * reach then
		return false
	end
	local pvx, pvy = pin.vx - pin.spin * (py - pin.y), pin.vy + pin.spin * (px - pin.x)
	local vx, vy = pvx - ball.vx, pvy - ball.vy
	local ago = getTouch(dx, dy, vx, vy, reach)
	local nx, ny = dx - vx * ago, dy - vy * ago
	local length = sqrt(nx * nx + ny * ny)
	if length < 1e-6 then
		return false
	end
	nx, ny = nx / length, ny / length
	local apart = reach - sqrt(dx * dx + dy * dy)
	pin.x, pin.y = pin.x + nx * apart, pin.y + ny * apart
	local closing = vx * nx + vy * ny
	if closing >= 0 then
		return false
	end
	local impulse = -(1 + BALL_BOUNCE) * closing / (1 / BALL_MASS + 1 / PIN_MASS + getTurnShare(pin, px, py, nx, ny))
	ball.vx, ball.vy = ball.vx - nx * impulse / BALL_MASS, ball.vy - ny * impulse / BALL_MASS
	local center, height = getHeights(pin, part)
	push(pin, nx * impulse, ny * impulse, px, py, pin.isLong and (height + R) / 2 or 0.111, center)
	return true, impulse
end

local function hitPins(a, b)
	-- the nearest points: from the middle of the shorter one to the other and back
	local bx, by, bRadius, bPart = getNearest(b, a.x, a.y)
	local ax, ay, aRadius, aPart = getNearest(a, bx, by)
	if b.isLong then
		bx, by, bRadius, bPart = getNearest(b, ax, ay)
		if a.isLong then
			ax, ay, aRadius, aPart = getNearest(a, bx, by)
		end
	end
	local dx, dy = bx - ax, by - ay
	local reach = aRadius + bRadius
	if dx * dx + dy * dy >= reach * reach then
		return false
	end
	local vx = b.vx - b.spin * (by - b.y) - a.vx + a.spin * (ay - a.y)
	local vy = b.vy + b.spin * (bx - b.x) - a.vy - a.spin * (ax - a.x)
	local ago = getTouch(dx, dy, vx, vy, reach)
	local nx, ny = dx - vx * ago, dy - vy * ago
	local length = sqrt(nx * nx + ny * ny)
	if length < 1e-6 then
		return false
	end
	nx, ny = nx / length, ny / length
	local apart = (reach - sqrt(dx * dx + dy * dy)) * 0.5
	a.x, a.y, b.x, b.y = a.x - nx * apart, a.y - ny * apart, b.x + nx * apart, b.y + ny * apart
	local closing = vx * nx + vy * ny
	if closing >= 0 then
		return false
	end
	local impulse = -(1 + PIN_BOUNCE) * closing / (2 / PIN_MASS + getTurnShare(a, ax, ay, nx, ny) + getTurnShare(b, bx, by, nx, ny))
	local aCenter, aHeight = getHeights(a, aPart)
	local bCenter, bHeight = getHeights(b, bPart)
	local height = (a.isLong or b.isLong) and (a.isLong and b.isLong and (aHeight + bHeight) / 2 or a.isLong and aHeight or bHeight) or 0.114
	push(a, -nx * impulse, -ny * impulse, ax, ay, height, aCenter)
	push(b, nx * impulse, ny * impulse, bx, by, height, bCenter)
	return true, impulse
end

local function hitWall(pin)
	for index = 1, pin.isLong and 2 or 1 do
		local x, y = pin.x, pin.y
		if pin.isLong then
			x, y = pin.ax + pin.dx * (index - 1), pin.ay + pin.dy * (index - 1)
		end
		local side = x > 0 and 1 or -1
		local over = x * side + (index == 2 and HEAD or BELLY) - Bowling.SIDE
		if over > 0 then
			pin.x = pin.x - side * over
			local speed = (pin.vx - pin.spin * (y - pin.y)) * side
			if speed > 0 then
				local impulse = (1 + WALL_BOUNCE) * speed / (1 / PIN_MASS + getTurnShare(pin, x, y, side, 0))
				local center = getHeights(pin, 0)
				push(pin, -side * impulse, 0, x, y, center, center)
			end
			getEnds(pin)
		end
	end
end

-- One step of a pin that moves
local function move(pin)
	pin.x, pin.y = pin.x + pin.vx * STEP, pin.y + pin.vy * STEP
	if pin.isInPit then
		pin.vz = pin.vz - GRAVITY * STEP
		pin.z = max(-0.35, pin.z + pin.vz * STEP)
		if pin.y > Bowling.PIT_END then
			pin.y, pin.vy, pin.vx = Bowling.PIT_END, 0, pin.vx * 0.5
		end
		if pin.z <= -0.35 then
			pin.vx, pin.vy, pin.spin = pin.vx * 0.96, pin.vy * 0.96, pin.spin * 0.96
			if pin.vx * pin.vx + pin.vy * pin.vy < 0.03 then
				pin.isAwake = false
				return
			end
		end
	elseif pin.y > Bowling.DECK_END then
		pin.isInPit, pin.vz = true, min(pin.vz, 0)
	end
	local isInAir = pin.z > 0 or pin.vz > 0
	if isInAir and not pin.isInPit then
		pin.vz = pin.vz - GRAVITY * STEP
		pin.z = pin.z + pin.vz * STEP
		if pin.z <= 0 then
			pin.z, pin.vz = 0, pin.vz < -0.6 and pin.vz * -0.3 or 0
		end
	end

	local speed = sqrt(pin.vx * pin.vx + pin.vy * pin.vy)
	local lean = sqrt(pin.leanX * pin.leanX + pin.leanY * pin.leanY)
	if pin.isDown then
		local angle = pin.spin * STEP
		if angle ~= 0 then
			local c, s = cos(angle), sin(angle)
			pin.leanX, pin.leanY = pin.leanX * c - pin.leanY * s, pin.leanX * s + pin.leanY * c
		end
		local alongX, alongY = pin.leanX / HALF_PI, pin.leanY / HALF_PI
		pin.roll = pin.roll + (pin.vy * alongX - pin.vx * alongY) * STEP / 0.055
		if not isInAir and not pin.isInPit then
			-- it slides along its axis, and rolls much easier across it
			local along, across = pin.vx * alongX + pin.vy * alongY, pin.vy * alongX - pin.vx * alongY
			local brakeAlong, brakeAcross = SLIDE * GRAVITY * STEP, ROLL * GRAVITY * STEP
			along = along > 0 and max(0, along - brakeAlong) or min(0, along + brakeAlong)
			across = across > 0 and max(0, across - brakeAcross) or min(0, across + brakeAcross)
			pin.vx, pin.vy = alongX * along - alongY * across, alongY * along + alongX * across
			local brake = 22 * STEP
			pin.spin = pin.spin > 0 and max(0, pin.spin - brake) or min(0, pin.spin + brake)
			if speed < 0.02 and pin.spin == 0 then
				pin.isAwake, pin.vx, pin.vy = false, 0, 0
			end
		end
		return
	end

	if not isInAir then
		if speed > 0.02 then
			-- the floor holds the foot back, so the head goes on
			local brake = min(speed, SLIDE * GRAVITY * STEP)
			local x, y = pin.vx / speed, pin.vy / speed
			pin.vx, pin.vy = pin.vx - x * brake, pin.vy - y * brake
			local tip = brake * Bowling.PIN_CENTER / LEAN_INERTIA
			pin.wx, pin.wy = pin.wx + x * tip, pin.wy + y * tip
		else
			pin.vx, pin.vy = 0, 0
		end
		if lean > 1e-5 then
			local pull = 46 * sin(lean - TIP) * STEP / lean
			pin.wx, pin.wy = pin.wx + pin.leanX * pull, pin.wy + pin.leanY * pull
		end
	end
	if lean > 0.12 and pin.spin ~= 0 then
		pin.wx, pin.wy = pin.wx - pin.leanY * pin.spin * 0.02, pin.wy + pin.leanX * pin.spin * 0.02
	end
	local leanX, leanY = pin.leanX + pin.wx * STEP, pin.leanY + pin.wy * STEP
	if not isInAir and lean < TIP and leanX * pin.leanX + leanY * pin.leanY < 0 then -- back on its foot, and over to the other side
		pin.wx, pin.wy = pin.wx * 0.6, pin.wy * 0.6
	end
	pin.leanX, pin.leanY = leanX, leanY
	lean = sqrt(leanX * leanX + leanY * leanY)
	if lean >= HALF_PI then
		pin.isDown = true
		pin.leanX, pin.leanY = leanX / lean * HALF_PI, leanY / lean * HALF_PI
		pin.wx, pin.wy = 0, 0
	elseif speed <= 0.02 and lean < 0.03 and pin.wx * pin.wx + pin.wy * pin.wy < 0.16 and not isInAir then
		pin.isAwake, pin.leanX, pin.leanY, pin.wx, pin.wy, pin.spin = false, 0, 0, 0, 0, 0
	end
end

local function savePins(record, pins)
	for number = 1, 10 do
		local pin = pins[number]
		if pin and (pin.isAwake or pin.wasAwake) then
			local list = record.pins[number]
			if not list then
				list = { first = #record.ball / 3 }
				record.pins[number] = list
			end
			local drop = abs(pin.x) > 0.56 and pin.isDown and 0.07 * min(1, (abs(pin.x) - 0.56) / 0.06) or 0
			local count = #list
			list[count + 1], list[count + 2], list[count + 3], list[count + 4], list[count + 5], list[count + 6] =
				pin.x, pin.y, pin.z - drop, pin.leanX, pin.leanY, pin.roll
			pin.wasAwake = pin.isAwake
		end
	end
end

--[[
	packed: the pins that stand, shot: from Bowling.packShot
	record: a table that gets everything for showing it, in frames of 1/100 seconds:
		ball = { x, y, z, x, y, z, ... }
		pins[number] = { first = its first frame, x, y, z, leanX, leanY, roll, ... }
		sounds = { { time, "pins" or "gutter" or "pit", strength }, ... }
	Returns { pins = packed, those that still stand, down = how many fell, time = seconds until all is still, hitTime, isGutter }
]]
function Bowling.simulate(packed, shot, record)
	local pins, count = {}, 0
	for number, place in pairs(Bowling.unpackPins(packed)) do
		pins[number] = { number = number, x = place[1], y = place[2], vx = 0, vy = 0, leanX = 0, leanY = 0, wx = 0, wy = 0, spin = 0, z = 0, vz = 0, roll = 0 }
		count = count + 1
	end
	local miss = shot[5] / 100
	local angle = shot[2] / 100000 + miss * MISS_ANGLE
	local curve = shot[4] / 100 * (1 - MISS_CURVE * abs(miss))
	local speed = Bowling.MIN_SPEED + (Bowling.MAX_SPEED - Bowling.MIN_SPEED) * shot[3] / 1000
	local ball = { x = shot[1] / 1000, y = 0.1, vx = sin(angle) * speed, vy = cos(angle) * speed }
	local sounds = record and record.sounds or {}
	local time, steps = 0, 0
	local isGutter, isInPit = false, false
	local ballHeight = 0
	local hitTime, lastHit
	local pinFront = Bowling.FIRST_PIN - 0.25
	if record then
		record.ball, record.pins, record.sounds = {}, {}, sounds
	end

	while true do
		-- the ball
		if not isInPit then
			local isDry = ball.y > OIL_END
			local brake = (isDry and DRY_BRAKE or OIL_BRAKE) * STEP
			if not isGutter then
				if ball.y < Bowling.FIRST_PIN - 0.3 then
					ball.vx = ball.vx + curve * (isDry and DRY_CURVE or OIL_CURVE) * STEP
				end
				ball.vy = max(1.2, ball.vy - brake)
			end
			ball.x, ball.y = ball.x + ball.vx * STEP, ball.y + ball.vy * STEP
			if not isGutter and abs(ball.x) > Bowling.HALF_WIDTH then
				isGutter = true
				table.insert(sounds, { time, "gutter", 1 })
			end
			if isGutter then
				local wanted = ball.x > 0 and Bowling.GUTTER or -Bowling.GUTTER
				ball.x = ball.x + (wanted - ball.x) * 0.03
				ball.vx = ball.vx * 0.94
				ballHeight = ballHeight + (-0.06 - ballHeight) * 0.05
			end
			if ball.y > Bowling.DECK_END then
				isInPit = true
				table.insert(sounds, { time, "pit", ball.vy / 9 })
			end
		else
			ballHeight = max(-0.3, ballHeight - 2 * STEP)
			ball.vx, ball.vy = ball.vx * 0.99, ball.vy * 0.985
			ball.x, ball.y = ball.x + ball.vx * STEP, min(Bowling.PIT_END - 0.05, ball.y + ball.vy * STEP)
			ball.x = max(R - Bowling.SIDE, min(Bowling.SIDE - R, ball.x))
		end

		-- the pins
		local isMoving = false
		if ball.y > pinFront then
			for number = 1, 10 do
				local pin = pins[number]
				if pin and not pin.isInPit and not isGutter and not isInPit then
					local dx, dy = pin.x - ball.x, pin.y - ball.y
					if dx * dx + dy * dy < 0.15 then
						local isHit, impulse = hitBall(ball, pin)
						if isHit then
							hitTime = hitTime or time
							if impulse > 1.2 then
								table.insert(sounds, { time, "pins", min(1, impulse / 12) })
							end
						end
					end
				end
			end
			for number = 1, 10 do
				local pin = pins[number]
				if pin and pin.isAwake then
					isMoving = true
					move(pin)
					getEnds(pin)
					if not pin.isInPit then
						hitWall(pin)
						for other = 1, 10 do
							local neighbour = pins[other]
							if neighbour and other ~= number and not neighbour.isInPit and (other > number or not neighbour.isAwake) then
								local dx, dy = neighbour.x - pin.x, neighbour.y - pin.y
								if dx < CLOSE and dx > -CLOSE and dy < CLOSE and dy > -CLOSE then
									local isHit, impulse = hitPins(pin, neighbour)
									if isHit then
										getEnds(pin)
										getEnds(neighbour)
										if impulse > 1.2 then
											table.insert(sounds, { time, "pins", min(1, impulse / 14) })
										end
									end
								end
							end
						end
					end
				end
			end
		end

		if record and steps % STEPS_PER_FRAME == 0 then
			local list = record.ball
			local size = #list
			list[size + 1], list[size + 2], list[size + 3] = ball.x, ball.y, ballHeight
			savePins(record, pins)
		end
		time, steps = time + STEP, steps + 1
		if isInPit then
			lastHit = lastHit or time
			if not isMoving and time > lastHit + 0.3 or time > (hitTime or lastHit) + LONGEST then
				break
			end
		end
	end

	local standing, left = {}, 0
	for number, pin in pairs(pins) do
		if not pin.isDown and not pin.isInPit and pin.leanX * pin.leanX + pin.leanY * pin.leanY < TIP * TIP and abs(pin.x) < Bowling.HALF_WIDTH then
			standing[number] = { pin.x, pin.y }
			left = left + 1
		end
	end
	return { pins = Bowling.packPins(standing), down = count - left, time = time, hitTime = hitTime, isGutter = isGutter }
end
