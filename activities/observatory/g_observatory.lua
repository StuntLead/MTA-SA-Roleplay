--[[
	The Los Santos Observatory on Verdant Bluffs, in the building of the game. Outside there are telescopes for the city and
	the night sky, the Planet Walk, and light on the walls at night.

	What somebody finds in the sky goes into their star book. With a full book they get REWARD once and may name a star.
]]

Observatory = {}

Observatory.NAME = "Los Santos Observatory"
Observatory.GOVERNMENT = 3 -- the money goes to this faction
Observatory.X, Observatory.Y, Observatory.Z = 1146, -2037, 68.01 -- the middle, and the ground in front of the house
Observatory.TELESCOPE_PRICE = 2 -- each time somebody sits down at one
Observatory.REWARD = 10000

Observatory.OPENS, Observatory.CLOSES = 20, 6 -- hours: in between it's dark enough for the sky
Observatory.CLOUDS = { [4] = true, [7] = true, [8] = true, [9] = true, [12] = true, [15] = true, [16] = true, [19] = true, [20] = true, [28] = true, [32] = true }

Observatory.TELESCOPE_MODEL = 951
Observatory.EYE = 0.72 -- metres above the middle of a telescope
Observatory.REACH = 1.9
-- x, y, z, rotation. The game has the first six, the others are ours
Observatory.TELESCOPES = {
	{ 1104.164, -2060.766, 68.648, 270 }, { 1082.797, -2034.766, 68.695, 270 }, { 1103.883, -2011.969, 68.695, 270 },
	{ 1175.07, -1993.953, 68.719, 180 }, { 1209.914, -2065.578, 68.695, 90 }, { 1209.633, -2008.547, 68.648, 90 },
	{ 1175.4, -2029.9, 68.76, 180, isOwn = true }, { 1175.4, -2044.1, 68.76, 0, isOwn = true },
}

-- The sign on the wall above the door: x, y of the middle, z of the upper edge, width, height
Observatory.SIGN = { 1122.43, -2037, 75.45, 8.3, 0.78 }

-- The Planet Walk: a ball over a stone bowl. The Sun is above the obelisk
Observatory.BOWL_MODEL, Observatory.BOWL_HEIGHT = 3515, 1.8
Observatory.SUN = { x = 1175.46, y = -2036.97, z = 78.7, radius = 1.9 }
Observatory.PLANETS = {
	{ name = "Mercury", x = 1158, y = -2030.4, radius = 0.6, map = "mercury", turn = 40, tilt = 0,
		text = "The smallest planet. By day it's 430 degrees hot, and at night 180 below zero.", detail = "Year: 88 days   |   No moon" },
	{ name = "Venus", x = 1158, y = -2043.6, radius = 0.95, map = "venus", turn = -60, tilt = 3, rim = { 1, 0.86, 0.6, 1.4 },
		text = "Always hidden under thick clouds of acid. The Sun rises in the west there.", detail = "Year: 225 days   |   No moon" },
	{ name = "Earth", x = 1147, y = -2030.4, radius = 1, map = "earth", turn = 30, tilt = 23, rim = { 0.35, 0.6, 1, 2 },
		text = "You are here. The only place with life that anybody knows, and with Los Santos.", detail = "Year: 365 days   |   1 moon" },
	{ name = "Mars", x = 1147, y = -2043.6, radius = 0.8, map = "mars", turn = 31, tilt = 25, rim = { 1, 0.6, 0.4, 0.8 },
		text = "The red planet. There are more robots on it than people have ever been on the Moon.", detail = "Year: 687 days   |   2 moons" },
	{ name = "Jupiter", x = 1192, y = -2030.4, radius = 1.9, map = "jupiter", turn = 16, tilt = 3,
		text = "The giant. 1,300 Earths would fit into it, and it turns around in only ten hours.", detail = "Year: 12 years   |   almost 100 moons" },
	{ name = "Saturn", x = 1192, y = -2043.6, radius = 1.35, map = "saturn", turn = 18, tilt = 24, hasRing = true,
		text = "Its rings are wider than twenty Earths, but only as thick as a house.", detail = "Year: 29 years   |   more than 140 moons" },
	{ name = "Uranus", x = 1202.5, y = -2030.4, radius = 1.15, map = "uranus", turn = -22, tilt = 82, rim = { 0.6, 1, 1, 0.9 },
		text = "It lies on its side. The summer at its pole is as long as 21 years on Earth.", detail = "Year: 84 years   |   28 moons" },
	{ name = "Neptune", x = 1202.5, y = -2043.6, radius = 1.1, map = "neptune", turn = 22, tilt = 28, rim = { 0.4, 0.6, 1, 1.2 },
		text = "Cold, blue and far away. Sunlight needs four hours to get there.", detail = "Year: 165 years   |   16 moons" },
}

Observatory.LAMP_MODEL = 1231
Observatory.LAMPS = { 1141.6, 1152.5, 1186.8, 1197.2, 1207 } -- x, on both sides of the main path
Observatory.LAMP_SIDES = { -2032.9, -2041.1 }

Observatory.NAME_MIN, Observatory.NAME_MAX = 3, 22

function Observatory.isDark(hour)
	return hour >= Observatory.OPENS or hour < Observatory.CLOSES
end

-- The way a telescope looks, 0 is north and 90 is east
function Observatory.getHeading(telescope)
	return (180 - telescope[4]) % 360
end

-- Letters, numbers and single spaces. Returns the name, or nothing
function Observatory.checkStarName(name)
	if type(name) ~= "string" then
		return nil
	end
	name = name:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if #name < Observatory.NAME_MIN or #name > Observatory.NAME_MAX or name:find("[^%w '%-]") or not name:find("%a") then
		return nil
	end
	return name
end
