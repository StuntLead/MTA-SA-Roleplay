--[[
	Verdant Isle: the golf course on its own island beside Verdant Bluffs, with a driving range. The island is a model of our
	own and appears by itself when this resource starts.

	g_golf_data.lua and course.bin come from the tool that made the models: the holes, the trees and the ground.
]]

Golf.NAME = "Verdant Isle Golf Club"
Golf.GOVERNMENT = 3 -- the money goes to this faction

Golf.ROUND_PRICE = 150 -- for each player
Golf.MAX_PLAYERS = 4
Golf.BETS = { 0, 100, 500, 1000, 5000 } -- for each player, the best one gets everything
Golf.EXTRA_STROKES = 5 -- so many over par, then the ball is picked up

Golf.BUCKET_PRICE, Golf.BUCKET_BALLS = 15, 20

Golf.CART_MODEL = 457
Golf.CART_PRICE, Golf.CART_MINUTES = 40, 30
Golf.CART_PLACES = { x = 898.9, y = -2300.4, z = 6.0, step = 3, count = 6, rotation = 0 }

Golf.DESK = { name = "Marisol Vega", skin = 211, x = 922.6, y = -2318, z = 6.75, rotation = 90, reach = 3.4 }
Golf.MACHINE = { x = 888.2, y = -2246, z = 6.9 } -- sells the balls for the driving range
Golf.BAYS = {} -- x, y, z of the ball
for number = 1, 8 do
	Golf.BAYS[number] = { 881.3, -2219 - 6 * number, 5.636 }
end
Golf.BAY_ANGLE = math.pi
Golf.PRACTICE_CUPS = { { 870.6, -2338.2 }, { 875.2, -2333.2 }, { 878.6, -2337.4 } } -- on the green beside the club house, for free
Golf.HIT_TIME = 620 -- milliseconds from the start of the swing to the hit

-- distance: metres through the air with full power. the speeds in g_golf_physics.lua belong to it,
-- spin: how much the ball stays where it lands
Golf.CLUBS = {
	{ name = "Driver", short = "DR", distance = 205, loft = 13, spin = 0.05, isWood = true },
	{ name = "3 Wood", short = "3W", distance = 180, loft = 16, spin = 0.1, isWood = true },
	{ name = "5 Iron", short = "5I", distance = 155, loft = 21, spin = 0.2 },
	{ name = "7 Iron", short = "7I", distance = 130, loft = 27, spin = 0.32 },
	{ name = "9 Iron", short = "9I", distance = 105, loft = 36, spin = 0.45 },
	{ name = "Pitching Wedge", short = "PW", distance = 80, loft = 44, spin = 0.55 },
	{ name = "Sand Wedge", short = "SW", distance = 50, loft = 54, spin = 0.62, isWedge = true },
	{ name = "Putter", short = "PT", distance = 20, loft = 0, spin = 0, isPutter = true },
}
Golf.PUTTER = 8

--[[
	What the ball lies on.
	power: how much of the shot is left there; wild: how much worse a bad hit gets
	bounce, slide: what is left of the speed after touching the ground, up and forward; roll: how fast it slows down
]]
Golf.SURFACES = {
	tee = { name = "Tee", power = 1, wild = 1, bounce = 0.3, slide = 0.6, roll = 0.17 },
	fair = { name = "Fairway", power = 1, wild = 1, bounce = 0.32, slide = 0.62, roll = 0.19 },
	green = { name = "Green", power = 1, wild = 1, bounce = 0.26, slide = 0.56, roll = 0.06 },
	fringe = { name = "Fringe", power = 1, wild = 1, bounce = 0.28, slide = 0.58, roll = 0.11 },
	rough = { name = "Rough", power = 0.82, wild = 1.4, bounce = 0.24, slide = 0.56, roll = 0.36 },
	wild = { name = "Tall grass", power = 0.62, wild = 1.8, bounce = 0.14, slide = 0.4, roll = 0.62 },
	bunker = { name = "Bunker", power = 0.6, wild = 1.5, bounce = 0.05, slide = 0.22, roll = 0.95 },
	sand = { name = "Beach", power = 0.66, wild = 1.5, bounce = 0.08, slide = 0.3, roll = 0.7 },
	path = { name = "Path", power = 0.95, wild = 1.2, bounce = 0.6, slide = 0.86, roll = 0.07 },
	pave = { name = "Out of bounds", power = 1, wild = 1, bounce = 0.6, slide = 0.86, roll = 0.07 },
}

Golf.MAX_WIND = 8 -- metres per second

-- Names for the result of a hole: strokes minus par
Golf.RESULTS = { [-3] = "Albatross", [-2] = "Eagle", [-1] = "Birdie", [0] = "Par", [1] = "Bogey", [2] = "Double bogey", [3] = "Triple bogey" }

function Golf.getResultName(strokes, par)
	if strokes == 1 then
		return "Hole in one"
	end
	return Golf.RESULTS[strokes - par] or "+" .. strokes - par
end

-- "E", "+3" or "-1"
function Golf.formatScore(score)
	return score == 0 and "E" or score > 0 and "+" .. score or tostring(score)
end

function Golf.isOnIsland(x, y, margin)
	margin = margin or 0
	local map = Golf.MAP
	return x >= map.x - margin and x <= map.x + map.width + margin and y >= map.y - margin and y <= map.y + map.height + margin
end

function Golf.getDistance(x1, y1, x2, y2)
	return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

-- What the club can do with a ball that lies there: 1 is everything
function Golf.getPower(club, surface)
	local power = Golf.SURFACES[surface].power
	if club.isPutter then
		return power < 1 and power * 0.6 or 1
	elseif club.isWedge and (surface == "bunker" or surface == "sand") then
		return 0.92
	elseif club.isWood and power < 1 then
		return power * 0.85
	end
	return power
end

-- The club that fits to the distance
function Golf.chooseClub(distance, surface)
	if surface == "green" or surface == "fringe" and distance < 15 then
		return Golf.PUTTER
	end
	for index = Golf.PUTTER - 1, 1, -1 do
		local club = Golf.CLUBS[index]
		if club.distance * Golf.getPower(club, surface) >= distance * 0.97 and not (club.isWood and surface ~= "tee" and surface ~= "fair") then
			return index
		end
	end
	return (surface == "tee" and 1) or (surface == "fair" and 2) or 3
end
