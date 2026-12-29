--[[
	Duality: a race against the clock through a city with two colours. Space changes the colour of the own car. Cars with the
	same colour can be smashed for points, all others cost time, and nothing goes through a truck. Every gate gives more time.

	See c_game_monkey.lua for what a game has to have.
]]

local SIZE = Pixel.SIZE
local HORIZON = 106
local DEPTH = 640 -- a line of the road is DEPTH / (line - HORIZON) metres away
local ROAD = 0.92 -- half of the road, in pixels for each line under the horizon
local NEAR, FAR = DEPTH / (SIZE - HORIZON), 170
local CAR_AT = 5.2 -- metres in front of the camera
local MAX_SPEED = 62 -- metres in a second
local START_TIME, GATE_WAY = 42, 1150 -- seconds, metres
local STEP = 1 / 60
local LANES = { -0.62, 0, 0.62 }
local SWITCH_PAUSE = 8
local PULL = 0.0125 -- how much a curve pushes the car outwards
local COLORS = { "blue", "red" }

local random, floor, sin = math.random, math.floor, math.sin
local color = Pixel.color

local LOOKS = {
	blue = {
		sky = { color(18, 14, 60), color(34, 22, 92), color(62, 34, 128), color(110, 52, 160), color(176, 84, 184) },
		ground = { color(26, 30, 74), color(32, 38, 90) }, edge = { color(95, 215, 255), color(240, 240, 255) }, road = { color(44, 46, 66), color(48, 50, 72) }, line = color(150, 210, 255),
	},
	red = {
		sky = { color(74, 18, 56), color(128, 28, 62), color(190, 52, 58), color(236, 96, 60), color(255, 160, 86) },
		ground = { color(84, 36, 44), color(98, 44, 50) }, edge = { color(255, 95, 80), color(255, 236, 210) }, road = { color(58, 42, 50), color(64, 46, 54) }, line = color(255, 200, 150),
	},
}
local SHADOW = color(0, 0, 0, 110)

local Game = {}
Game.__index = Game

---- The road: curves follow each other

local function getCurve(self, way)
	while self.curves[#self.curves].to < way do
		local last = self.curves[#self.curves]
		local bend = 0
		if last.bend == 0 or random() < 0.35 then
			bend = (random() < 0.5 and -1 or 1) * (0.35 + random() * math.min(0.75, 0.3 + self.gate * 0.06))
		end
		table.insert(self.curves, { from = last.to, to = last.to + random(140, 320), bend = bend })
	end
	while self.curves[2] and self.curves[1].to < self.way - 20 do
		table.remove(self.curves, 1)
	end
	for index, curve in ipairs(self.curves) do
		if way < curve.to then
			local ease = math.min(1, (way - curve.from) / 40, (curve.to - way) / 40) -- softly in and out
			return curve.bend * math.max(0, ease), index
		end
	end
	return 0
end

-- The middle of the road on the screen for every line from the bottom to the horizon
local function traceRoad(self)
	local middle, slope = SIZE / 2 - self.x * ROAD * (SIZE - HORIZON) * 0.86, 0
	local target = SIZE / 2
	local lines = self.lines
	local lastDepth = NEAR
	for line = SIZE, HORIZON + 2, -2 do
		local depth = DEPTH / (line - HORIZON)
		slope = slope + getCurve(self, self.way + depth) * math.min(6, depth - lastDepth) * 0.09
		lastDepth = depth
		-- straight ahead the road runs to the middle of the horizon
		local part = (line - HORIZON) / (SIZE - HORIZON)
		lines[line] = target + (middle - target) * part + slope * (1 - part) * 26
	end
end

-- Returns x, y and the size of something on the road, or nothing if it can't be seen
local function project(self, depth, side)
	if depth < NEAR or depth > FAR then
		return nil
	end
	local line = HORIZON + DEPTH / depth
	local even = math.min(SIZE, math.max(HORIZON + 2, floor(line / 2 + 0.5) * 2))
	local half = (line - HORIZON) * ROAD
	return self.lines[even] + side * half, line, half / ((SIZE - HORIZON) * ROAD)
end

---- What is on the road

local function addThings(self)
	while self.nextWay < self.way + FAR + 60 do
		local way = self.nextWay
		local first = random(3)
		local isHard = random() < math.min(0.75, 0.15 + self.gate * 0.08)
		local kind = random()
		if kind < 0.24 then -- a row of lights, all in one colour
			local lane, name = LANES[first], COLORS[random(2)]
			for index = 0, 5 do
				table.insert(self.things, { way = way + index * 9, side = lane, orb = name })
			end
			self.nextWay = way + 95
		elseif kind < 0.38 and self.gate >= 1 then
			table.insert(self.things, { way = way, side = LANES[first], isTruck = true, speed = 17 })
			if isHard then
				table.insert(self.things, { way = way + 14, side = LANES[first % 3 + 1], car = COLORS[random(2)], speed = 18 })
			end
			self.nextWay = way + 85
		else
			local name = COLORS[random(2)]
			table.insert(self.things, { way = way, side = LANES[first], car = name, speed = 20 })
			if isHard then
				table.insert(self.things, { way = way + random(0, 10), side = LANES[first % 3 + 1], car = name == "red" and "blue" or "red", speed = 20 })
			end
			self.nextWay = way + math.max(34, 74 - self.gate * 4) + random(0, 22)
		end
	end
end

local function addNote(self, text, rgb)
	self.note, self.noteSteps, self.noteColor = text, 60, rgb or Pixel.YELLOW
end

local function smash(self, thing)
	thing.isGone = true
	self.combo = self.combo + 1
	local points = 100 * math.min(8, self.combo)
	self.score = self.score + points
	addNote(self, "+" .. points)
	table.insert(self.sounds, "smash")
	for _ = 1, 9 do
		table.insert(self.sparks, { x = SIZE / 2 + random(-18, 18), y = 206, speedX = (random() - 0.5) * 7, speedY = -random() * 6 - 1, age = 0, name = thing.car })
	end
end

local function crash(self, thing)
	self.combo, self.safe, self.shake = 0, 75, 24
	self.speed = self.speed * 0.25
	self.time = self.time - 3
	addNote(self, "-3 seconds", Pixel.RED)
	table.insert(self.sounds, "crash")
	if thing.isTruck then
		self.side = thing.side > 0.3 and -1 or thing.side < -0.3 and 1 or (self.x > thing.side and 1 or -1)
	else
		thing.isGone = true
	end
end

function Game:update(input)
	self.steps = self.steps + 1
	self.noteSteps = self.noteSteps - 1
	self.safe, self.shake, self.pause = math.max(0, self.safe - 1), math.max(0, self.shake - 1), math.max(0, self.pause - 1)
	self.flash = math.max(0, self.flash - 1)
	for _, name in ipairs(input.pressed) do
		if name == "fire" and self.pause == 0 then
			self.car = self.car == "blue" and "red" or "blue"
			self.pause, self.flash = SWITCH_PAUSE, 6
			table.insert(self.sounds, "switch")
		end
	end

	-- driving
	local isOffRoad = math.abs(self.x) > 1.02
	local wanted = input.y > 0 and 18 or isOffRoad and 24 or MAX_SPEED
	if self.speed < wanted then
		self.speed = math.min(wanted, self.speed + (self.speed < 25 and 0.34 or 0.16))
	else
		self.speed = math.max(wanted, self.speed - (input.y > 0 and 0.7 or 0.5))
	end
	local curve = getCurve(self, self.way + CAR_AT)
	self.turn = self.turn + (input.x - self.turn) * 0.2
	self.x = self.x + self.turn * 0.028 * math.min(1, self.speed / 30) - curve * PULL * (self.speed / MAX_SPEED) ^ 2
	if self.side then -- pushed away by a truck
		self.x = self.x + self.side * 0.02
		if self.safe < 40 then
			self.side = nil
		end
	end
	self.x = math.max(-1.35, math.min(1.35, self.x))
	self.sky = self.sky + curve * self.speed * 0.01
	local lastWay = self.way
	self.way = self.way + self.speed * STEP
	self.score = self.score + (self.way - lastWay) * 0.5

	-- the clock and the gates
	self.time = self.time - STEP
	local gates = floor(self.way / GATE_WAY)
	if gates > self.gate then
		self.gate = gates
		local more = math.max(13, 23 - gates)
		self.time = self.time + more
		self.score = self.score + 500
		addNote(self, "+" .. more .. " seconds", Pixel.GREEN)
		self.noteSteps = 100
		table.insert(self.sounds, "level")
	end
	if self.time <= 0 then
		self.time, self.isOver = 0, true
		table.insert(self.sounds, "crash")
	end

	addThings(self)
	local own = self.way + CAR_AT
	local things, count = self.things, 0
	for index = 1, #things do
		local thing = things[index]
		things[index] = nil
		thing.way = thing.way + (thing.speed or 0) * STEP
		local distance = thing.way - own
		if not thing.isGone and math.abs(distance) < (thing.isTruck and 3 or 2.4) then
			local side = math.abs(thing.side - self.x)
			if thing.orb then
				if side < 0.34 and thing.orb == self.car then
					thing.isGone = true
					self.score = self.score + 25
					table.insert(self.sounds, "pick")
				end
			elseif side < 0.4 and self.safe == 0 then
				if thing.car == self.car then
					smash(self, thing)
				else
					crash(self, thing)
				end
			end
		end
		if not thing.isGone and distance > -6 then
			count = count + 1
			things[count] = thing
		end
	end
	for index = #self.sparks, 1, -1 do
		local spark = self.sparks[index]
		spark.x, spark.y, spark.speedY, spark.age = spark.x + spark.speedX, spark.y + spark.speedY, spark.speedY + 0.3, spark.age + 1
		if spark.age > 36 then
			table.remove(self.sparks, index)
		end
	end
end

---- Drawing

local function drawSky(name, shift)
	local look = LOOKS[name]
	for index, rgb in ipairs(look.sky) do
		Pixel.rect(0, (index - 1) * 21, SIZE, index == 5 and HORIZON - 84 or 21, rgb)
	end
	Pixel.sprite(name == "red" and "sun" or "moon", (170 - shift * 0.4) % (SIZE + 60) - 30, name == "red" and 78 or 40, 1)
	local x = -(shift % SIZE)
	Pixel.sprite("city_" .. name, x + 128, HORIZON - 21)
	Pixel.sprite("city_" .. name, x + 128 + SIZE, HORIZON - 21)
end

local function drawRoad(self)
	local look = LOOKS[self.car]
	local lines = self.lines
	for line = HORIZON + 2, SIZE, 2 do
		local way = self.way + DEPTH / (line - HORIZON)
		local half = (line - HORIZON) * ROAD
		local middle, top = lines[line], line - 2
		local band = floor(way / 7) % 2 + 1
		Pixel.rect(0, top, SIZE, 2, look.ground[band])
		local edge = math.max(1, half * 0.09)
		Pixel.rect(middle - half - edge, top, half * 2 + edge * 2 + 1, 2, look.edge[band])
		Pixel.rect(middle - half, top, half * 2, 2, look.road[band])
		if floor(way / 5) % 2 == 0 then
			local width = math.max(1, half * 0.03)
			Pixel.rect(middle - half * 0.32, top, width, 2, look.line)
			Pixel.rect(middle + half * 0.32, top, width, 2, look.line)
		end
	end
end

local function drawGate(self, depth)
	local left, line, size = project(self, depth, -1.15)
	local right = project(self, depth, 1.15)
	if not left then
		return
	end
	local height, width = 150 * size, math.max(1, 8 * size)
	Pixel.rect(left - width, line - height, width, height, Pixel.WHITE)
	Pixel.rect(right, line - height, width, height, Pixel.WHITE)
	Pixel.rect(left - width, line - height, right - left + width * 2, math.max(2, 26 * size), LOOKS[self.car].edge[1])
	if size > 0.3 then
		Pixel.text("Time", (left + right) / 2, line - height + 13 * size - 4, Pixel.BLACK, size > 0.7 and 2 or 1, "center")
	end
end

function Game:draw()
	traceRoad(self)
	drawSky(self.car, self.sky)
	drawRoad(self)

	-- everything beside and on the road, from the back to the front
	local list = {}
	local first = floor(self.way / 22)
	for index = first, first + floor(FAR / 22) do
		local depth = index * 22 - self.way
		table.insert(list, { depth = depth, palm = index % 3 ~= 0, side = 1 })
	end
	for _, thing in ipairs(self.things) do
		table.insert(list, { depth = thing.way - self.way, thing = thing })
	end
	table.insert(list, { depth = (self.gate + 1) * GATE_WAY - self.way, isGate = true })
	table.insert(list, { depth = CAR_AT, isOwn = true })
	table.sort(list, function(a, b)
		return a.depth > b.depth
	end)
	for _, entry in ipairs(list) do
		local thing = entry.thing
		if entry.isOwn then
			local x, line = project(self, CAR_AT, self.x)
			x, line = x + (self.shake > 0 and random(-3, 3) or 0), line + (self.speed > 30 and self.steps % 6 < 3 and 1 or 0)
			if self.safe == 0 or self.safe % 8 < 5 then
				Pixel.rect(x - 28, line - 3, 56, 5, SHADOW)
				Pixel.stand("own_" .. self.car, x + self.turn * 3, line, 1.05)
				if self.flash > 0 then
					local ring = color(255, 255, 255, self.flash * 24)
					dxDrawCircle(floor(x), floor(line - 16), 34 - self.flash, 0, 360, ring, ring, 20)
				end
			end
		elseif entry.isGate then
			drawGate(self, entry.depth)
		elseif thing then
			local x, line, size = project(self, entry.depth, thing.side)
			if x then
				if thing.orb then
					Pixel.stand("orb_" .. thing.orb, x, line - 6 * size, size * 1.7, thing.orb == self.car and Pixel.WHITE or color(255, 255, 255, 110))
				else
					Pixel.rect(x - 26 * size, line - 2 * size, 52 * size, math.max(1, 4 * size), SHADOW)
					Pixel.stand(thing.isTruck and "truck" or "car_" .. thing.car, x, line, size * (thing.isTruck and 1.35 or 1.2))
				end
			end
		else
			for side = -1, 1, 2 do
				local x, line, size = project(self, entry.depth, side * 1.5)
				if x and x > -80 and x < SIZE + 80 then
					Pixel.stand(entry.palm and "palm" or "lamp", x, line, size * 2)
				end
			end
		end
	end
	for _, spark in ipairs(self.sparks) do
		Pixel.rect(spark.x, spark.y, 3, 3, spark.age % 6 < 3 and Pixel.WHITE or LOOKS[spark.name].edge[1])
	end

	Pixel.rect(0, 0, SIZE, 16, Pixel.BLACK)
	Pixel.text(Pixel.formatScore(self.score), 5, 4, Pixel.YELLOW, 1)
	Pixel.text(floor(self.speed * 3.6) .. " km/h", SIZE - 5, 4, Pixel.WHITE, 1, "right")
	local isLate = self.time < 8 and self.steps % 30 < 15
	Pixel.title(math.ceil(self.time), SIZE / 2, 20, isLate and Pixel.RED or Pixel.WHITE, 3)
	if self.combo > 1 then
		Pixel.text("Combo x" .. math.min(8, self.combo), 5, 22, LOOKS[self.car].edge[1], 1)
	end
	if self.noteSteps > 0 then
		Pixel.title(self.note, SIZE / 2, 56, self.noteColor, 2)
	end
end

---- The machine plays by itself: it goes to the best lane and takes the colour of the next car there

function Game:think()
	local own = self.way + CAR_AT
	local bestLane, bestValue, bestThing
	for index, lane in ipairs(LANES) do
		local value, nextThing = -math.abs(lane - self.x) * 14, nil
		for _, thing in ipairs(self.things) do
			local distance = thing.way - own
			if distance > -2 and distance < 80 and math.abs(thing.side - lane) < 0.4 then
				if thing.isTruck then
					value = value - 300 / math.max(4, distance / 6)
				elseif not nextThing then
					nextThing = thing
					value = value + (thing.car and 14 or 9)
				end
			end
		end
		value = value + (index == self.lane and 6 or 0)
		if not bestValue or value > bestValue then
			bestLane, bestValue, bestThing = index, value, nextThing
		end
	end
	self.lane = bestLane
	local pressed = {}
	if bestThing and (bestThing.car or bestThing.orb) ~= self.car and bestThing.way - own < 30 and random() < 0.12 then
		pressed[1] = "fire"
	end
	local gap = LANES[bestLane] - self.x
	return { x = math.abs(gap) > 0.06 and (gap > 0 and 1 or -1) or 0, y = 0, pressed = pressed }
end

---- Starting

Arcade.GAMES.duality.create = function()
	return setmetatable({
		score = 0, isOver = false, sounds = {}, steps = 0, car = "blue", x = 0, turn = 0, speed = 0, way = 0, time = START_TIME, gate = 0, combo = 0, safe = 0, shake = 0,
		pause = 0, flash = 0, sky = 0, note = "Go!", noteSteps = 60, noteColor = Pixel.YELLOW, nextWay = 170, things = {}, sparks = {}, lines = {},
		curves = { { from = 0, to = 220, bend = 0 } },
	}, Game)
end

Arcade.GAMES.duality.drawTitle = function(steps)
	local name = COLORS[floor(steps / 110) % 2 + 1]
	drawSky(name, steps * 0.4)
	local look = LOOKS[name]
	for line = HORIZON + 2, SIZE, 2 do
		local way = steps * 0.5 + DEPTH / (line - HORIZON)
		local band, half = floor(way / 7) % 2 + 1, (line - HORIZON) * ROAD
		Pixel.rect(0, line - 2, SIZE, 2, look.ground[band])
		Pixel.rect(SIZE / 2 - half * 1.09, line - 2, half * 2.18, 2, look.edge[band])
		Pixel.rect(SIZE / 2 - half, line - 2, half * 2, 2, look.road[band])
	end
	Pixel.title("Duality", SIZE / 2, 34, look.edge[2], 3, look.sky[1])
	Pixel.stand("own_" .. name, SIZE / 2, 214, 1.7)
	Pixel.stand("car_blue", 62, 166, 0.8)
	Pixel.stand("car_red", 194, 166, 0.8)
end

-- For the sound of the engine: 0 is standing, 1 the highest speed
Arcade.GAMES.duality.getEngine = function(game)
	return game.speed / MAX_SPEED
end

Arcade.GAMES.duality.keys = { { "Left Right", "steer" }, { "Down", "brake" }, { "Space", "change colour" } }
