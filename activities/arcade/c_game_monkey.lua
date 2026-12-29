--[[
	Go Go Space Monkey: fly through space, shoot what comes, collect bananas. A boss waits after every third level.

	A game is an object with update(input) for a step of 1/60 second, draw(), think() for the machine that plays by itself,
	score, isOver, and sounds = names that are played after the step. See c_arcade.lua.
]]

local SIZE = Pixel.SIZE
local TOP = 18 -- the line with the score
local LEVEL_STEPS = 1300
local BOSS_EVERY = 3
local SHOT_PAUSE, SHOT_SPEED = 9, 5.5
local SHIP_SPEED = 2.1
local SAFE_STEPS = 130 -- nothing can hit the ship after a crash
local EXTRA_LIFE = 40000
local MAX_LIVES, MAX_WEAPON = 5, 3

-- radius: for hits. drop: the chance that something falls out
local KINDS = {
	saucer = { sprite = "saucer", radius = 9, health = 1, points = 100, drop = 0.10 },
	dart = { sprite = "dart", radius = 7, health = 1, points = 150, drop = 0.08 },
	gunner = { sprite = "gunner", radius = 9, health = 4, points = 300, drop = 0.35 },
	rock = { sprite = "rock1", radius = 11, health = 3, points = 80, drop = 0 },
	pebble = { sprite = "pebble", radius = 6, health = 1, points = 40, drop = 0.03 },
	boss = { sprite = "boss", radius = 28, health = 130, points = 3000, drop = 0 },
}

local random, sin, floor = math.random, math.sin, math.floor

local Game = {}
Game.__index = Game

local function isHit(a, b, distance)
	local x, y = a.x - b.x, a.y - b.y
	return x * x + y * y < distance * distance
end

local function addEnemy(self, kind, x, y, speedX, speedY)
	local enemy = { kind = KINDS[kind], name = kind, x = x, y = y, speedX = speedX, speedY = speedY or 0, health = KINDS[kind].health, age = 0 }
	table.insert(self.enemies, enemy)
	return enemy
end

local function addBlast(self, x, y, size)
	table.insert(self.blasts, { x = x, y = y, age = 0, size = size or 1 })
end

local function getSpeed(self)
	return 1 + math.min(self.level - 1, 14) * 0.09
end

---- What comes from the right

local WAVES = {
	{ from = 1, start = function(self, y, speed) -- a row of saucers that swings
		local swing = random(14, 34)
		y = math.max(TOP + 20 + swing, math.min(SIZE - 20 - swing, y))
		for index = 0, 3 + math.min(3, floor(self.level / 2)) do
			local enemy = addEnemy(self, "saucer", SIZE + 20 + index * 28, y, -1.3 * speed)
			enemy.middle, enemy.swing = y, swing
		end
	end },
	{ from = 1, start = function(self, _, speed)
		for _ = 1, 2 + math.min(4, floor(self.level / 2)) do
			local enemy = addEnemy(self, "rock", SIZE + random(20, 110), random(TOP + 14, SIZE - 14), -(0.7 + random() * 0.7) * speed, (random() - 0.5) * 0.5)
			enemy.sprite = "rock" .. random(2)
		end
	end },
	{ from = 2, start = function(self, _, speed)
		for index = 0, 1 + math.min(3, floor(self.level / 3)) do
			addEnemy(self, "dart", SIZE + 20 + index * 60, random(TOP + 14, SIZE - 14), -2.7 * speed).isHunting = true
		end
	end },
	{ from = 3, start = function(self, y, speed)
		local enemy = addEnemy(self, "gunner", SIZE + 20, y, -1.4 * speed)
		enemy.stopX = random(170, 226)
	end },
}

local function addBoss(self)
	local boss = addEnemy(self, "boss", SIZE + 50, SIZE / 2 + 8, -0.8)
	boss.health = KINDS.boss.health + 60 * floor(self.level / BOSS_EVERY - 1)
	boss.full = boss.health
	self.boss = boss
	table.insert(self.sounds, "alarm")
end

local function shootAt(self, enemy, speed, turn)
	local x, y = self.ship.x - enemy.x, self.ship.y - enemy.y
	local angle = math.atan2(y, x) + (turn or 0)
	table.insert(self.bullets, { x = enemy.x - 10, y = enemy.y, speedX = math.cos(angle) * speed, speedY = math.sin(angle) * speed })
end

local function moveEnemy(self, enemy)
	enemy.age = enemy.age + 1
	local ship = self.ship
	if enemy.name == "boss" then
		if enemy.x > 206 then
			enemy.x = enemy.x + enemy.speedX
		else
			enemy.y = SIZE / 2 + 8 + sin(enemy.age / 70) * 78
			local pause = math.max(42, 80 - self.level * 3)
			if enemy.age % pause == 0 then
				table.insert(self.sounds, "bullet")
				for turn = -1, 1 do
					shootAt(self, enemy, 1.7, turn * 0.3)
				end
			end
			if enemy.age % 300 == 0 then
				addEnemy(self, "dart", SIZE + 10, enemy.y > SIZE / 2 and 50 or SIZE - 40, -2.8).isHunting = true
			end
		end
		return
	end
	enemy.x, enemy.y = enemy.x + enemy.speedX, enemy.y + enemy.speedY
	if enemy.swing then
		enemy.y = enemy.middle + sin(enemy.x / 26) * enemy.swing
		if self.level > 1 and enemy.x > ship.x + 60 and random() < math.min(0.009, 0.001 * self.level) then
			table.insert(self.sounds, "bullet")
			shootAt(self, enemy, 1.5 + math.min(1, self.level * 0.08))
		end
	elseif enemy.isHunting and enemy.x > ship.x + 50 then
		enemy.y = enemy.y + math.max(-0.7, math.min(0.7, (ship.y - enemy.y) * 0.05))
	elseif enemy.stopX and enemy.x < enemy.stopX then
		if enemy.age < 480 then
			enemy.x, enemy.y = enemy.stopX, enemy.y + sin(enemy.age / 40) * 0.6
			if enemy.age % math.max(50, 95 - self.level * 4) == 0 then
				table.insert(self.sounds, "bullet")
				shootAt(self, enemy, 1.8)
			end
		else
			enemy.stopX = nil
		end
	end
	if enemy.name == "rock" or enemy.name == "pebble" then
		if enemy.y < TOP + 8 and enemy.speedY < 0 or enemy.y > SIZE - 8 and enemy.speedY > 0 then
			enemy.speedY = -enemy.speedY
		end
	end
end

---- Points and lives

local function addPoints(self, points)
	local before = floor(self.score / EXTRA_LIFE)
	self.score = self.score + points
	if floor(self.score / EXTRA_LIFE) > before and self.lives < MAX_LIVES then
		self.lives = self.lives + 1
		self.note, self.noteSteps = "Extra life!", 90
		table.insert(self.sounds, "life")
	end
end

local function drop(self, enemy)
	if random() < enemy.kind.drop then
		table.insert(self.items, { x = enemy.x, y = enemy.y, isShield = random() < 0.25 })
	end
end

local function destroy(self, enemy)
	enemy.isGone = true
	addPoints(self, enemy.kind.points + 10 * (self.level - 1))
	addBlast(self, enemy.x, enemy.y)
	table.insert(self.sounds, "blast")
	if enemy.name == "rock" then
		for direction = -1, 1, 2 do
			addEnemy(self, "pebble", enemy.x, enemy.y + direction * 6, enemy.speedX * 1.2, direction * (0.4 + random() * 0.5))
		end
	elseif enemy.name == "boss" then
		for _ = 1, 7 do
			addBlast(self, enemy.x + random(-30, 30), enemy.y + random(-24, 24), 1.5)
		end
		table.insert(self.items, { x = enemy.x, y = enemy.y - 12, isShield = false })
		table.insert(self.items, { x = enemy.x, y = enemy.y + 12, isShield = true })
		self.boss, self.levelSteps = nil, LEVEL_STEPS
		table.insert(self.sounds, "win")
	end
	drop(self, enemy)
end

local function crash(self)
	local ship = self.ship
	if ship.safe > 0 then
		return
	end
	table.insert(self.sounds, "crash")
	addBlast(self, ship.x, ship.y, 1.4)
	ship.safe = SAFE_STEPS
	if ship.hasShield then
		ship.hasShield = false
		ship.safe = 60
		return
	end
	self.lives = self.lives - 1
	self.weapon = math.max(1, self.weapon - 1)
	if self.lives <= 0 then
		self.isOver = true
	else
		ship.x, ship.y = 40, SIZE / 2
	end
end

---- One step

local function keep(list)
	local count = 0
	for index = 1, #list do
		local entry = list[index]
		list[index] = nil
		if not entry.isGone then
			count = count + 1
			list[count] = entry
		end
	end
end

function Game:update(input)
	self.steps = self.steps + 1
	self.noteSteps = self.noteSteps - 1
	local ship = self.ship
	local speed = input.x ~= 0 and input.y ~= 0 and SHIP_SPEED * 0.75 or SHIP_SPEED
	ship.x = math.max(18, math.min(SIZE - 40, ship.x + input.x * speed))
	ship.y = math.max(TOP + 12, math.min(SIZE - 12, ship.y + input.y * speed))
	ship.safe = math.max(0, ship.safe - 1)
	ship.pause = math.max(0, ship.pause - 1)
	if input.isFiring and ship.pause == 0 then
		ship.pause = SHOT_PAUSE
		table.insert(self.sounds, "shot")
		if self.weapon ~= 2 then
			table.insert(self.shots, { x = ship.x + 20, y = ship.y + 2, speedY = 0 })
		end
		if self.weapon >= 2 then
			local turn = self.weapon == 3 and 0.7 or 0
			table.insert(self.shots, { x = ship.x + 14, y = ship.y - 5, speedY = -turn })
			table.insert(self.shots, { x = ship.x + 14, y = ship.y + 8, speedY = turn })
		end
	end

	-- the levels
	self.levelSteps = self.levelSteps + 1
	if self.levelSteps >= LEVEL_STEPS and not self.boss then
		if self.level % BOSS_EVERY == 0 and self.bossLevel ~= self.level then
			self.bossLevel = self.level
			addBoss(self)
		elseif self.level % BOSS_EVERY ~= 0 or self.bossLevel == self.level then
			self.level, self.levelSteps = self.level + 1, 0
			self.note, self.noteSteps = "Level " .. self.level, 100
			table.insert(self.sounds, "level")
		end
	end
	self.waveSteps = self.waveSteps - 1
	if self.waveSteps <= 0 and not self.boss then
		self.waveSteps = math.max(30, 128 - self.level * 11)
		local wave
		repeat
			wave = WAVES[random(#WAVES)]
		until wave.from <= self.level
		wave.start(self, random(TOP + 20, SIZE - 20), getSpeed(self))
	end

	for _, shot in ipairs(self.shots) do
		shot.x, shot.y = shot.x + SHOT_SPEED, shot.y + shot.speedY
		shot.isGone = shot.x > SIZE + 6
	end
	for _, bullet in ipairs(self.bullets) do
		bullet.x, bullet.y = bullet.x + bullet.speedX, bullet.y + bullet.speedY
		if bullet.x < -8 or bullet.x > SIZE + 8 or bullet.y < TOP or bullet.y > SIZE + 8 then
			bullet.isGone = true
		elseif isHit(bullet, ship, 8) and ship.safe == 0 then
			bullet.isGone = true
			crash(self)
		end
	end
	for index = 1, #self.enemies do -- pebbles that are added now move from the next step on
		local enemy = self.enemies[index]
		moveEnemy(self, enemy)
		if enemy.x < -30 then
			enemy.isGone = true
		end
		for _, shot in ipairs(self.shots) do
			if not shot.isGone and not enemy.isGone and isHit(shot, enemy, enemy.kind.radius + 3) then
				shot.isGone = true
				enemy.health, enemy.flash = enemy.health - 1, 3
				if enemy.health <= 0 then
					destroy(self, enemy)
				else
					table.insert(self.sounds, "hit")
				end
			end
		end
		if not enemy.isGone and ship.safe == 0 and isHit(enemy, ship, enemy.kind.radius + 7) then
			if enemy.name ~= "boss" then
				destroy(self, enemy)
			end
			crash(self)
		end
	end
	for _, item in ipairs(self.items) do
		item.x = item.x - 0.9
		item.isGone = item.x < -10
		if isHit(item, ship, 18) then
			item.isGone = true
			addPoints(self, 200)
			table.insert(self.sounds, "pick")
			if item.isShield then
				ship.hasShield = true
			elseif self.weapon < MAX_WEAPON then
				self.weapon = self.weapon + 1
				self.note, self.noteSteps = "Banana power!", 70
			else
				addPoints(self, 300)
			end
		end
	end
	for _, blast in ipairs(self.blasts) do
		blast.age = blast.age + 1
		blast.isGone = blast.age >= 20
	end
	keep(self.shots)
	keep(self.bullets)
	keep(self.enemies)
	keep(self.items)
	keep(self.blasts)
	for _, star in ipairs(self.stars) do
		star.x = star.x - star.speed
		if star.x < 0 then
			star.x, star.y = SIZE, random(TOP, SIZE)
		end
	end
end

---- Drawing

local STAR_COLORS = { Pixel.color(70, 74, 120), Pixel.color(130, 134, 180), Pixel.color(230, 232, 255) }
local SPACE, HAZE = Pixel.color(8, 8, 26), Pixel.color(20, 14, 48)
local FLASH = Pixel.color(255, 120, 120)

local function drawSpace(self)
	Pixel.rect(0, 0, SIZE, SIZE, SPACE)
	Pixel.rect(0, 150, SIZE, 60, HAZE)
	Pixel.rect(0, 162, SIZE, 34, Pixel.color(30, 18, 62))
	for _, star in ipairs(self.stars) do
		Pixel.rect(star.x, star.y, star.layer == 3 and 2 or 1, 1, STAR_COLORS[star.layer])
	end
	Pixel.sprite("planet", SIZE + 40 - self.steps * 0.12 % (SIZE + 80), 82)
	Pixel.sprite("moon", SIZE + 100 - self.steps * 0.2 % (SIZE + 200), 196)
end

function Game:draw()
	drawSpace(self)
	for _, item in ipairs(self.items) do
		Pixel.sprite(item.isShield and "shield" or "banana", item.x, item.y + sin(self.steps / 9) * 2)
	end
	for _, enemy in ipairs(self.enemies) do
		enemy.flash = enemy.flash and enemy.flash > 0 and enemy.flash - 1 or nil
		Pixel.sprite(enemy.sprite or enemy.kind.sprite, enemy.x, enemy.y, 1, enemy.flash and FLASH or nil)
	end
	for _, shot in ipairs(self.shots) do
		Pixel.sprite("shot", shot.x, shot.y)
	end
	for _, bullet in ipairs(self.bullets) do
		Pixel.sprite("bullet", bullet.x, bullet.y)
	end
	local ship = self.ship
	if not self.isOver and (ship.safe == 0 or ship.safe % 8 < 5) then
		Pixel.sprite(self.steps % 8 < 4 and "flame1" or "flame2", ship.x - 19, ship.y + 2)
		Pixel.sprite("ship", ship.x, ship.y)
		if ship.hasShield then
			dxDrawCircle(floor(ship.x), floor(ship.y), 20, 0, 360, Pixel.color(90, 200, 255, self.steps % 20 < 10 and 170 or 120), Pixel.color(90, 200, 255, 10), 24)
		end
	end
	for _, blast in ipairs(self.blasts) do
		Pixel.sprite("blast" .. math.min(4, floor(blast.age / 5) + 1), blast.x, blast.y, blast.size)
	end

	Pixel.rect(0, 0, SIZE, TOP - 2, Pixel.BLACK)
	Pixel.text(Pixel.formatScore(self.score), 5, 4, Pixel.YELLOW, 1)
	Pixel.text("Level " .. self.level, SIZE / 2, 4, Pixel.WHITE, 1, "center")
	for index = 1, self.lives do
		Pixel.sprite("heart", SIZE - 4 - index * 11 + 5, 8)
	end
	if self.boss then
		Pixel.rect(58, SIZE - 10, 140, 5, Pixel.color(60, 20, 30))
		Pixel.rect(58, SIZE - 10, 140 * math.max(0, self.boss.health) / self.boss.full, 5, Pixel.RED)
	end
	if self.noteSteps > 0 then
		Pixel.title(self.note, SIZE / 2, 60, Pixel.YELLOW, 2)
	end
end

---- The machine plays by itself

function Game:think()
	local ship = self.ship
	local best, bestValue = 0, nil
	local target
	for _, enemy in ipairs(self.enemies) do
		if enemy.x > ship.x + 20 and enemy.x < SIZE + 20 and (not target or enemy.x < target.x) then
			target = enemy
		end
	end
	for _, item in ipairs(self.items) do
		if item.x < 170 and item.x > ship.x - 10 then
			target = item
		end
	end
	for direction = -1, 1 do
		local value = target and -math.abs(target.y - (ship.y + direction * 12)) * 0.6 or -math.abs(SIZE / 2 - ship.y - direction * 12) * 0.3
		for _, list in ipairs({ self.enemies, self.bullets }) do
			for _, danger in ipairs(list) do
				for step = 4, 28, 8 do
					local x, y = danger.x + danger.speedX * step - ship.x, danger.y + (danger.speedY or 0) * step - (ship.y + direction * SHIP_SPEED * step)
					local reach = (danger.kind and danger.kind.radius or 3) + 15
					if x * x + y * y < reach * reach then
						value = value - 400 + step * 6
					end
				end
			end
		end
		if not bestValue or value > bestValue then
			best, bestValue = direction, value
		end
	end
	return { x = ship.x > 44 and -1 or 0, y = best, isFiring = true, pressed = {} }
end

---- Starting

local function createStars()
	local stars = {}
	for index = 1, 54 do
		local layer = index % 3 + 1
		stars[index] = { x = random(0, SIZE), y = random(TOP, SIZE), speed = layer * 0.5, layer = layer }
	end
	return stars
end

local titleStars = { steps = 0, stars = createStars() }

Arcade.GAMES.monkey.create = function()
	return setmetatable({
		score = 0, isOver = false, sounds = {}, steps = 0, level = 1, levelSteps = 0, waveSteps = 60, lives = 3, weapon = 1, note = "Level 1", noteSteps = 90,
		ship = { x = 40, y = SIZE / 2, safe = 60, pause = 0 }, enemies = {}, shots = {}, bullets = {}, items = {}, blasts = {}, stars = createStars(),
	}, Game)
end

Arcade.GAMES.monkey.drawTitle = function(steps)
	titleStars.steps = steps
	for _, star in ipairs(titleStars.stars) do
		star.x = (star.x - star.speed) % SIZE
	end
	drawSpace(titleStars)
	Pixel.title("Go Go", SIZE / 2, 34, Pixel.YELLOW, 3, Pixel.color(170, 40, 40))
	Pixel.title("Space Monkey", SIZE / 2, 62, Pixel.WHITE, 3, Pixel.color(170, 40, 40))
	Pixel.sprite("boss", 190, 134 + sin(steps / 30) * 6)
	Pixel.sprite(steps % 8 < 4 and "flame1" or "flame2", 31, 134 + sin(steps / 22) * 10, 2)
	Pixel.sprite("ship", 66, 132 + sin(steps / 22) * 10, 2)
end

Arcade.GAMES.monkey.keys = { { "Arrows", "fly" }, { "Space", "shoot" } }
