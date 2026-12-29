--[[
	Bee Bee Gone!: a bee collects flowers, and every flower brings another bee that flies behind it. Hedges and the own swarm
	are dangerous. When enough flowers are collected the hive opens and leads to the next garden. Wasps come from level 3 on.

	See c_game_monkey.lua for what a game has to have.
]]

local SIZE = Pixel.SIZE
local CELL, COLUMNS, ROWS = 16, 16, 15
local TOP = 16
local START_BEES = 3
local GOLD_EVERY, GOLD_STEPS = 620, 380 -- a golden flower comes and goes
local WASP_LEVEL, MAX_WASPS = 3, 4
local STUN_STEPS = 80 -- after a crash

local random, floor, sin = math.random, math.floor, math.sin

-- # is a hedge. Where nothing is in the way at the edge, the bees come in again on the other side.
local GARDENS = {
	{
		"................", "................", "................", "...##......##...", "...#........#...", "................", "................", "................",
		"................", "................", "...#........#...", "...##......##...", "................", "................", "................",
	},
	{
		"################", "#..............#", "#..............#", "#..............#", "#...########...#", "#..............#", "#..............#", "................",
		"#..............#", "#..............#", "#...########...#", "#..............#", "#..............#", "#..............#", "################",
	},
	{
		"####........####", "#..............#", "#..............#", "....#......#....", "....#......#....", "....#......#....", "................", "................",
		"................", "....#......#....", "....#......#....", "....#......#....", "#..............#", "#..............#", "####........####",
	},
	{
		"................", ".######..######.", ".#............#.", ".#............#.", ".#...##..##...#.", ".....#....#.....", "................", "................",
		"................", ".....#....#.....", ".#...##..##...#.", ".#............#.", ".#............#.", ".######..######.", "................",
	},
	{
		"#######..#######", "#..............#", "#..............#", "#..####..####..#", "#..#........#..#", "#..............#", "................", "................",
		"................", "#..............#", "#..#........#..#", "#..####..####..#", "#..............#", "#..............#", "#######..#######",
	},
}
local FLOWERS = { "flower1", "flower2", "flower3" }
local DIRECTIONS = { right = { 1, 0 }, left = { -1, 0 }, up = { 0, -1 }, down = { 0, 1 } }
local OPPOSITE = { right = "left", left = "right", up = "down", down = "up" }

local Game = {}
Game.__index = Game

local function getKey(x, y)
	return y * COLUMNS + x
end

local function getNext(x, y, direction)
	local move = DIRECTIONS[direction]
	return (x + move[1]) % COLUMNS, (y + move[2]) % ROWS
end

local function isInSwarm(self, x, y, last)
	for index = 1, last or #self.swarm do
		if self.swarm[index].x == x and self.swarm[index].y == y then
			return true
		end
	end
	return false
end

-- A place without anything on it
local function findFree(self, distance)
	for _ = 1, 400 do
		local x, y = random(0, COLUMNS - 1), random(0, ROWS - 1)
		local isFree = not self.hedges[getKey(x, y)] and not isInSwarm(self, x, y) and math.abs(x - self.swarm[1].x) + math.abs(y - self.swarm[1].y) >= (distance or 0)
		for _, other in ipairs({ self.flower or false, self.gold or false, self.hive or false }) do
			isFree = isFree and not (other and math.abs(other.x - x) <= (other == self.hive and 1 or 0) and math.abs(other.y - y) <= (other == self.hive and 1 or 0))
		end
		if isFree then
			return x, y
		end
	end
	return nil
end

local function addFlower(self)
	local x, y = findFree(self, 3)
	self.flower = x and { x = x, y = y, sprite = FLOWERS[random(#FLOWERS)] } or nil
end

-- The swarm starts in the middle of the left side and flies to the right
local function placeSwarm(self, count)
	self.swarm = {}
	for index = 1, count do
		self.swarm[index] = { x = 5, y = 7, lastX = 5, lastY = 7 }
	end
	self.direction, self.wanted = "right", {}
	self.way = 0
end

local function startLevel(self)
	local garden = GARDENS[(self.level - 1) % #GARDENS + 1]
	self.hedges = {}
	for row, line in ipairs(garden) do
		for column = 1, COLUMNS do
			if line:sub(column, column) == "#" then
				self.hedges[getKey(column - 1, row - 1)] = true
			end
		end
	end
	placeSwarm(self, START_BEES)
	self.flower, self.gold, self.hive, self.wasps = nil, nil, nil, {}
	self.left = math.min(14, 6 + self.level)
	self.goldSteps = GOLD_EVERY
	addFlower(self)
	for _ = 1, math.min(MAX_WASPS, floor((self.level - WASP_LEVEL) / 2) + 1) do
		local x, y = findFree(self, 6)
		if x then
			table.insert(self.wasps, { x = x, y = y, lastX = x, lastY = y, direction = "left" })
		end
	end
	self.pauseSteps = 60
	self.note, self.noteSteps = "Garden " .. self.level, 100
end

local function crash(self)
	self.lives = self.lives - 1
	self.stunSteps = STUN_STEPS
	table.insert(self.sounds, "crash")
	if self.lives <= 0 then
		self.isOver = true
	end
end

local function moveWasps(self)
	local head = self.swarm[1]
	for _, wasp in ipairs(self.wasps) do
		local choices = {}
		for direction in pairs(DIRECTIONS) do
			local x, y = getNext(wasp.x, wasp.y, direction)
			if not self.hedges[getKey(x, y)] and direction ~= OPPOSITE[wasp.direction] then
				table.insert(choices, direction)
				if direction == wasp.direction then -- mostly straight on
					table.insert(choices, direction)
					table.insert(choices, direction)
				end
				if math.abs(head.x - x) + math.abs(head.y - y) < math.abs(head.x - wasp.x) + math.abs(head.y - wasp.y) then
					table.insert(choices, direction)
				end
			end
		end
		wasp.direction = choices[1] and choices[random(#choices)] or OPPOSITE[wasp.direction]
		wasp.lastX, wasp.lastY = wasp.x, wasp.y
		if choices[1] then
			wasp.x, wasp.y = getNext(wasp.x, wasp.y, wasp.direction)
		end
		if wasp.direction == "left" or wasp.direction == "right" then
			wasp.side = wasp.direction
		end
	end
end

-- A wasp catches the first bee: a life. Further back: it scares away all bees behind it
local function checkWasps(self)
	for _, wasp in ipairs(self.wasps) do
		for index, bee in ipairs(self.swarm) do
			if bee.x == wasp.x and bee.y == wasp.y then
				if index == 1 then
					crash(self)
					return
				end
				for other = #self.swarm, math.max(index, 2), -1 do
					table.insert(self.lost, { x = self.swarm[other].x, y = self.swarm[other].y, age = 0 })
					self.swarm[other] = nil
				end
				table.insert(self.sounds, "hit")
				break
			end
		end
	end
end

local function getPause(self)
	return math.max(6, 13 - floor(self.level / 2) - (self.level > 1 and 1 or 0))
end

local function moveSwarm(self)
	local wanted = table.remove(self.wanted, 1)
	if wanted and wanted ~= OPPOSITE[self.direction] and wanted ~= self.direction then
		self.direction = wanted
	end
	local swarm, head = self.swarm, self.swarm[1]
	local x, y = getNext(head.x, head.y, self.direction)
	if self.hedges[getKey(x, y)] or isInSwarm(self, x, y, #swarm - 1) and #swarm > 3 then
		crash(self)
		return
	end
	local tail = swarm[#swarm]
	local tailX, tailY = tail.x, tail.y
	for index = #swarm, 2, -1 do
		local bee, before = swarm[index], swarm[index - 1]
		bee.lastX, bee.lastY, bee.x, bee.y = bee.x, bee.y, before.x, before.y
	end
	head.lastX, head.lastY, head.x, head.y = head.x, head.y, x, y

	if self.flower and x == self.flower.x and y == self.flower.y then
		self.score = self.score + 10 * self.level + 2 * #swarm
		self.left = self.left - 1
		table.insert(swarm, { x = tailX, y = tailY, lastX = tailX, lastY = tailY })
		table.insert(self.sounds, "pick")
		self.flower = nil
		if self.left > 0 then
			addFlower(self)
		else
			local hiveX, hiveY = findFree(self, 5)
			self.hive = { x = hiveX or 0, y = hiveY or 0 }
			self.note, self.noteSteps = "To the hive!", 90
			table.insert(self.sounds, "life")
		end
	elseif self.gold and x == self.gold.x and y == self.gold.y then
		self.score = self.score + 100 * self.level
		self.gold, self.goldSteps = nil, GOLD_EVERY
		table.insert(self.sounds, "win")
	elseif self.hive and x == self.hive.x and y == self.hive.y then
		self.score = self.score + 100 * self.level + 10 * #swarm
		self.level = self.level + 1
		table.insert(self.sounds, "level")
		startLevel(self)
		return
	end
	self.ticks = self.ticks + 1
	if self.ticks % 2 == 0 then
		moveWasps(self)
	end
	checkWasps(self)
end

function Game:update(input)
	self.steps = self.steps + 1
	self.noteSteps = self.noteSteps - 1
	for index = #self.lost, 1, -1 do
		self.lost[index].age = self.lost[index].age + 1
		if self.lost[index].age > 40 then
			table.remove(self.lost, index)
		end
	end
	for _, direction in ipairs(input.pressed) do
		if DIRECTIONS[direction] and #self.wanted < 2 then
			table.insert(self.wanted, direction)
		end
	end
	if self.stunSteps > 0 then
		self.stunSteps = self.stunSteps - 1
		if self.stunSteps == 0 then
			placeSwarm(self, math.max(START_BEES, floor(#self.swarm / 2)))
			self.pauseSteps = 40
			for _, wasp in ipairs(self.wasps) do -- not right in front of the bees
				if math.abs(wasp.y - 7) < 3 then
					local x, y = findFree(self, 6)
					wasp.x, wasp.y = x or wasp.x, y or wasp.y
					wasp.lastX, wasp.lastY = wasp.x, wasp.y
				end
			end
		end
		return
	elseif self.pauseSteps > 0 then
		self.pauseSteps = self.pauseSteps - 1
		return
	end

	self.goldSteps = self.goldSteps - 1
	if self.goldSteps <= 0 then
		if self.gold then
			self.gold, self.goldSteps = nil, GOLD_EVERY
		else
			local x, y = findFree(self, 4)
			if x then
				self.gold, self.goldSteps = { x = x, y = y }, GOLD_STEPS
			end
		end
	end

	self.way = self.way + 1 / getPause(self)
	if self.way >= 1 then
		self.way = self.way - 1
		moveSwarm(self)
	end
end

---- Drawing

local SHADOW = Pixel.color(20, 60, 20, 70)

local function drawGarden(hedges)
	for row = 0, ROWS - 1 do
		for column = 0, COLUMNS - 1 do
			local x, y = column * CELL + 8, TOP + row * CELL + 8
			if hedges[getKey(column, row)] then
				Pixel.sprite("hedge", x, y)
			else
				Pixel.sprite((column * 7 + row * 3) % 5 == 0 and "grass2" or "grass1", x, y)
			end
		end
	end
end

-- Between the last cell and the new one. Over the edge there's nothing in between
local function getPlace(thing, way)
	local x, y = thing.x, thing.y
	if math.abs(x - thing.lastX) <= 1 and math.abs(y - thing.lastY) <= 1 then
		x, y = thing.lastX + (x - thing.lastX) * way, thing.lastY + (y - thing.lastY) * way
	end
	return x * CELL + 8, TOP + y * CELL + 8
end

function Game:draw()
	drawGarden(self.hedges)
	local steps = self.steps
	if self.flower then
		Pixel.sprite(self.flower.sprite, self.flower.x * CELL + 8, TOP + self.flower.y * CELL + 7 + floor(sin(steps / 14) * 1.4))
	end
	if self.gold and (self.goldSteps > 100 or steps % 16 < 10) then
		Pixel.sprite("gold", self.gold.x * CELL + 8, TOP + self.gold.y * CELL + 7, steps % 40 < 20 and 1 or 1.2)
	end
	if self.hive then
		Pixel.sprite("hive", self.hive.x * CELL + 8, TOP + self.hive.y * CELL + 6 + floor(sin(steps / 8) * 2))
	end
	local wing = steps % 6 < 3 and "a" or "b"
	if self.stunSteps == 0 or steps % 10 < 6 then
		for index = #self.swarm, 1, -1 do
			local bee = self.swarm[index]
			local x, y = getPlace(bee, self.way)
			if index > 1 then
				y = y + floor(sin(steps / 7 + index) * 2)
			end
			if bee.x ~= bee.lastX then
				bee.side = (bee.x > bee.lastX) == (math.abs(bee.x - bee.lastX) == 1) and "right" or "left"
			end
			Pixel.rect(x - 4, y + 7, 9, 2, SHADOW)
			Pixel.sprite(index == 1 and "bee_" .. self.direction .. "_" .. wing or "small_" .. (bee.side or "right") .. "_" .. wing, x, y - 2)
		end
	end
	for _, bee in ipairs(self.lost) do
		Pixel.sprite("small_right_" .. wing, bee.x * CELL + 8 + bee.age, TOP + bee.y * CELL + 6 - bee.age * 1.5, 1, Pixel.color(255, 255, 255, 255 - bee.age * 6))
	end
	for _, wasp in ipairs(self.wasps) do
		local x, y = getPlace(wasp, (self.ticks % 2 + self.way) / 2)
		Pixel.rect(x - 5, y + 8, 11, 2, SHADOW)
		Pixel.sprite("wasp_" .. (wasp.side or "left") .. "_" .. wing, x, y - 2)
	end

	Pixel.rect(0, 0, SIZE, TOP, Pixel.BLACK)
	Pixel.text(Pixel.formatScore(self.score), 5, 4, Pixel.YELLOW, 1)
	Pixel.text(self.hive and "Go home!" or self.left .. (self.left == 1 and " flower" or " flowers"), SIZE / 2, 4, Pixel.WHITE, 1, "center")
	for index = 1, self.lives do
		Pixel.sprite("heart", SIZE - 4 - index * 11 + 5, 8)
	end
	if self.noteSteps > 0 then
		Pixel.title(self.note, SIZE / 2, 70, Pixel.YELLOW, 2)
	end
end

---- The machine plays by itself: the shortest way to the next thing

local ORDER = { "right", "left", "up", "down" }

local function isBlocked(self, x, y)
	if self.hedges[getKey(x, y)] or isInSwarm(self, x, y, #self.swarm - 1) then
		return true
	end
	for _, wasp in ipairs(self.wasps) do
		if math.abs(wasp.x - x) + math.abs(wasp.y - y) <= 1 then
			return true
		end
	end
	return false
end

function Game:think()
	if self.way > 0.5 or self.stunSteps > 0 or self.thought == self.ticks then
		return { x = 0, y = 0, pressed = {} }
	end
	self.thought = self.ticks
	local head = self.swarm[1]
	local target = self.gold or self.hive or self.flower
	local seen, list = { [getKey(head.x, head.y)] = true }, { { head.x, head.y } }
	local found, safe
	local index = 1
	while list[index] and not found and target do
		local place = list[index]
		index = index + 1
		for _, direction in ipairs(ORDER) do
			local x, y = getNext(place[1], place[2], direction)
			if not seen[getKey(x, y)] and not isBlocked(self, x, y) and not (index == 2 and direction == OPPOSITE[self.direction]) then
				seen[getKey(x, y)] = true
				local first = place[3] or direction
				safe = first -- the way that goes on for the longest time
				table.insert(list, { x, y, first })
				if x == target.x and y == target.y then
					found = first
					break
				end
			end
		end
	end
	return { x = 0, y = 0, pressed = { found or safe } }
end

---- Starting

Arcade.GAMES.bees.create = function()
	local self = setmetatable({ score = 0, isOver = false, sounds = {}, steps = 0, ticks = 0, level = 1, lives = 3, stunSteps = 0, lost = {}, wasps = {}, swarm = {} }, Game)
	startLevel(self)
	return self
end

local titleHedges = {}
for column = 0, COLUMNS - 1 do
	titleHedges[getKey(column, 0)], titleHedges[getKey(column, ROWS - 1)] = true, true
end

Arcade.GAMES.bees.drawTitle = function(steps)
	drawGarden(titleHedges)
	Pixel.rect(0, 0, SIZE, TOP, Pixel.color(44, 106, 42))
	Pixel.title("Bee Bee", SIZE / 2, 44, Pixel.YELLOW, 3, Pixel.color(110, 60, 10))
	Pixel.title("Gone!", SIZE / 2, 72, Pixel.WHITE, 3, Pixel.color(110, 60, 10))
	local wing = steps % 6 < 3 and "a" or "b"
	Pixel.sprite("hive", 214, 138, 2)
	for index = 5, 1, -1 do
		local x = (steps * 0.8 - index * 26) % (SIZE + 140) - 40
		Pixel.sprite(index == 1 and "bee_right_" .. wing or "small_right_" .. wing, x, 142 + sin(steps / 12 + index) * 6, 2)
	end
	for index = 0, 5 do
		Pixel.sprite(FLOWERS[index % 3 + 1], 24 + index * 42, 186 + index % 2 * 8)
	end
end

Arcade.GAMES.bees.keys = { { "Arrows", "fly" } }
