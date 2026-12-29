--[[
	What is in the sky, and where. Every place is a right ascension in hours and a declination in degrees, as on a real star
	map. The sky turns once in a day, and it's always the sky of a winter night, so that everything rises at some time.

	Vectors in the sky point to the right ascension 0 (x), 6 hours (y) and the pole (z). The local ones are east, north, up.
]]

Sky = {}

local LATITUDE = math.rad(34)
local START_HOUR = 6 -- the right ascension that is in the south at midnight
local cos, sin = math.cos, math.sin

--[[
	size: degrees, larger than in reality so that there is something to see
	map: a ball with this picture, picture: a flat one. isStar: only a point
	isFaint: only the big telescope shows it
]]
Sky.OBJECTS = {
	{ id = "moon", name = "The Moon", kind = "Moon", map = "moon", size = 1.6,
		fact = "It takes about three days to fly there. The dark areas are old seas of lava, and the footprints of 1969 are still in the dust." },
	{ id = "venus", name = "Venus", kind = "Planet", ra = 22.6, dec = -9, map = "venus", size = 0.5, phase = 120,
		fact = "The hottest planet, 465 degrees at any time of the day. A day there is longer than its year." },
	{ id = "mars", name = "Mars", kind = "Planet", ra = 8.3, dec = 21, map = "mars", size = 0.5, phase = 165,
		fact = "The red colour is rust. It has the highest mountain of all planets, almost three times as high as Mount Everest." },
	{ id = "jupiter", name = "Jupiter", kind = "Planet", ra = 5.05, dec = 22, map = "jupiter", size = 0.8, phase = 176,
		fact = "All other planets would fit into it. The red spot is a storm that has been blowing for hundreds of years." },
	{ id = "saturn", name = "Saturn", kind = "Planet", ra = 23.5, dec = -5, map = "saturn", size = 0.42, phase = 172, hasRing = true,
		fact = "The rings are pieces of ice and rock. Saturn is so light that it would float on water." },
	{ id = "uranus", name = "Uranus", kind = "Planet", ra = 3.55, dec = 18.8, map = "uranus", size = 0.2, phase = 178, isFaint = true,
		fact = "It lies on its side and rolls around the Sun. One year there takes 84 of ours." },
	{ id = "neptune", name = "Neptune", kind = "Planet", ra = 0.3, dec = 2, map = "neptune", size = 0.18, phase = 178, isFaint = true,
		fact = "The wind there is faster than sound. Somebody found it with a calculation before anybody had seen it." },
	{ id = "sirius", name = "Sirius", kind = "Star", ra = 6.752, dec = -16.7, isStar = true,
		fact = "The brightest star in the night sky. Its light has travelled for almost nine years to reach your eye." },
	{ id = "polaris", name = "The North Star", kind = "Star", ra = 2.53, dec = 89.26, isStar = true,
		fact = "It never moves, everything else turns around it. Sailors have used it for centuries to find the north." },
	{ id = "pleiades", name = "The Seven Sisters", kind = "Star cluster", ra = 3.79, dec = 24.1, picture = "pleiades", size = 2.6,
		fact = "Young blue stars that were born together. There are about a thousand of them, but most people only see six." },
	{ id = "orion", name = "The Orion Nebula", kind = "Nebula", ra = 5.588, dec = -5.4, picture = "orion", size = 2.2,
		fact = "A cloud of gas where new stars are born. You can see it without a telescope, in the sword of Orion." },
	{ id = "crab", name = "The Crab Nebula", kind = "Nebula", ra = 5.575, dec = 27.5, picture = "crab", size = 0.7, isFaint = true,
		fact = "What is left of a star that exploded. In the year 1054 people saw it even in the daytime." },
	{ id = "andromeda", name = "The Andromeda Galaxy", kind = "Galaxy", ra = 0.712, dec = 41.3, picture = "andromeda", size = 3.2,
		fact = "A trillion suns, and the furthest thing you can see with your own eyes. It flies towards us." },
	{ id = "whirlpool", name = "The Whirlpool Galaxy", kind = "Galaxy", ra = 13.5, dec = 47.2, picture = "whirlpool", size = 0.8, isFaint = true,
		fact = "It pulls a smaller galaxy apart, just beside it. The pink dots are clouds where stars are born." },
	{ id = "comet", name = "Comet Zancudo", kind = "Comet", ra = 2.35, dec = 53, picture = "comet", size = 3.6,
		fact = "A dirty ball of ice. Close to the Sun it melts, and its tail becomes longer than a million kilometres." },
	{ id = "station", name = "The Space Station", kind = "Made by people", picture = "station", size = 0.9, isMoving = true,
		fact = "People live up there. It flies around the Earth in 90 minutes, so they see 16 sunrises every day." },
	-- nobody needs this one for the book
	{ id = "visitor", name = "???", kind = "Unknown", size = 0.5, isMoving = true, isSecret = true,
		fact = "That was not a plane. You decide to tell nobody about it." },
}

Sky.COUNT = 0 -- to find for a full book
Sky.byID = {}
for _, object in ipairs(Sky.OBJECTS) do
	Sky.byID[object.id] = object
	Sky.COUNT = Sky.COUNT + (object.isSecret and 0 or 1)
end

-- Constellations: { right ascension, declination, brightness (0 is very bright) }, and which stars are connected
Sky.CONSTELLATIONS = {
	{ name = "Orion", stars = { { 5.92, 7.41, 0.5 }, { 5.42, 6.35, 1.6 }, { 5.53, -0.3, 2.2 }, { 5.6, -1.2, 1.7 }, { 5.68, -1.94, 1.8 }, { 5.24, -8.2, 0.1 }, { 5.8, -9.67, 2.1 }, { 5.59, 9.93, 3.4 } },
		lines = { 1, 2, 1, 5, 2, 3, 3, 4, 4, 5, 3, 6, 5, 7, 1, 8, 2, 8 } },
	{ name = "The Big Dipper", stars = { { 11.06, 61.75, 1.8 }, { 11.03, 56.38, 2.4 }, { 11.9, 53.69, 2.4 }, { 12.26, 57.03, 3.3 }, { 12.9, 55.96, 1.8 }, { 13.4, 54.93, 2.2 }, { 13.79, 49.31, 1.9 } },
		lines = { 1, 2, 2, 3, 3, 4, 4, 1, 4, 5, 5, 6, 6, 7 } },
	{ name = "The Little Dipper", stars = { { 2.53, 89.26, 2 }, { 17.54, 86.59, 4.3 }, { 16.77, 82.04, 4.2 }, { 15.73, 77.79, 4.3 }, { 14.85, 74.16, 2.1 }, { 15.35, 71.83, 3 }, { 16.29, 75.76, 4.9 } },
		lines = { 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 4 } },
	{ name = "Cassiopeia", stars = { { 0.15, 59.15, 2.3 }, { 0.675, 56.54, 2.2 }, { 0.945, 60.72, 2.2 }, { 1.43, 60.24, 2.7 }, { 1.91, 63.67, 3.4 } }, lines = { 1, 2, 2, 3, 3, 4, 4, 5 } },
	{ name = "Taurus", stars = { { 4.6, 16.51, 0.9 }, { 4.48, 15.87, 3.4 }, { 4.33, 15.63, 3.6 }, { 4.38, 17.54, 3.8 }, { 4.48, 19.18, 3.5 }, { 5.63, 21.14, 3 }, { 5.44, 28.61, 1.7 }, { 4.01, 12.49, 3.5 } },
		lines = { 1, 2, 2, 3, 3, 4, 4, 5, 1, 6, 5, 7, 3, 8 } },
	{ name = "Gemini", stars = { { 7.58, 31.89, 1.6 }, { 7.76, 28.03, 1.1 }, { 6.63, 16.4, 1.9 }, { 6.38, 22.51, 2.9 }, { 6.73, 25.13, 3 }, { 7.34, 21.98, 3.5 }, { 7.07, 20.57, 3.9 }, { 6.75, 12.9, 3.4 } },
		lines = { 1, 5, 5, 4, 2, 6, 6, 7, 7, 3, 1, 2, 6, 8 } },
	{ name = "Auriga", stars = { { 5.28, 46, 0.1 }, { 5.99, 44.95, 1.9 }, { 5.99, 37.21, 2.6 }, { 5.44, 28.61, 1.7 }, { 4.95, 33.17, 2.7 }, { 5.03, 43.82, 3 } }, lines = { 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 1 } },
	{ name = "The Great Dog", stars = { { 6.752, -16.7, -1.4 }, { 6.38, -17.96, 2 }, { 7.14, -26.39, 1.8 }, { 6.98, -28.97, 1.5 }, { 7.4, -29.3, 2.4 }, { 7.05, -23.83, 3 } }, lines = { 1, 2, 1, 6, 6, 3, 3, 4, 3, 5 } },
	{ name = "The Little Dog", stars = { { 7.655, 5.22, 0.4 }, { 7.45, 8.29, 2.9 } }, lines = { 1, 2 } },
	{ name = "Leo", stars = { { 10.14, 11.97, 1.4 }, { 10.12, 16.76, 3.5 }, { 10.33, 19.84, 2.1 }, { 10.28, 23.42, 3.4 }, { 9.88, 26, 3.9 }, { 9.76, 23.77, 3 }, { 11.24, 20.52, 2.6 }, { 11.82, 14.57, 2.1 }, { 11.24, 15.43, 3.3 } },
		lines = { 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 3, 7, 7, 8, 8, 9, 9, 1 } },
	{ name = "Perseus", stars = { { 3.4, 49.86, 1.8 }, { 3.08, 53.51, 2.9 }, { 2.84, 55.9, 3.8 }, { 3.72, 47.79, 3 }, { 3.96, 40.01, 2.9 }, { 3.9, 31.88, 2.8 }, { 3.14, 40.96, 2.1 } }, lines = { 3, 2, 2, 1, 1, 4, 4, 5, 5, 6, 1, 7 } },
	{ name = "Andromeda", stars = { { 0.14, 29.09, 2.1 }, { 0.655, 30.86, 3.3 }, { 1.16, 35.62, 2 }, { 2.065, 42.33, 2.1 } }, lines = { 1, 2, 2, 3, 3, 4 } },
	{ name = "Pegasus", stars = { { 0.14, 29.09, 2.1 }, { 23.06, 28.08, 2.4 }, { 23.08, 15.21, 2.5 }, { 0.22, 15.18, 2.8 } }, lines = { 1, 2, 2, 3, 3, 4, 4, 1 } },
	{ name = "Aries", stars = { { 2.12, 23.46, 2 }, { 1.91, 20.81, 2.6 }, { 1.89, 19.29, 3.9 } }, lines = { 1, 2, 2, 3 } },
	{ name = "The Hare", stars = { { 5.55, -17.82, 2.6 }, { 5.47, -20.76, 2.8 }, { 5.09, -22.37, 3.2 }, { 5.22, -16.21, 3.3 }, { 5.74, -22.45, 3.6 } }, lines = { 1, 2, 2, 3, 3, 4, 4, 1, 2, 5 } },
	{ name = "Bootes", stars = { { 14.26, 19.18, 0 }, { 14.75, 27.07, 2.4 }, { 15.26, 33.31, 3.5 }, { 15.03, 40.39, 3.5 }, { 14.53, 38.31, 3 }, { 14.53, 30.37, 3.6 } }, lines = { 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 1 } },
	{ name = "Virgo", stars = { { 13.42, -11.16, 1 }, { 13.17, -5.54, 4.4 }, { 12.69, -1.45, 2.7 }, { 12.33, -0.67, 3.9 }, { 12.93, 3.4, 3.4 }, { 13.04, 10.96, 2.8 } }, lines = { 1, 2, 2, 3, 3, 4, 3, 5, 5, 6 } },
	{ name = "Cepheus", stars = { { 21.31, 62.59, 2.4 }, { 21.48, 70.56, 3.2 }, { 23.66, 77.63, 3.2 }, { 22.83, 66.2, 3.5 }, { 22.18, 58.2, 3.4 } }, lines = { 1, 2, 2, 3, 3, 4, 4, 5, 5, 1 } },
}

function Sky.toVector(ra, dec)
	ra, dec = math.rad(ra * 15), math.rad(dec)
	return cos(dec) * cos(ra), cos(dec) * sin(ra), sin(dec)
end

-- Returns east, north and up as vectors in the sky. hour can have a fraction
function Sky.getAxes(hour)
	local angle = math.rad((hour + START_HOUR) * 15)
	local latitudeCos, latitudeSin, angleCos, angleSin = cos(LATITUDE), sin(LATITUDE), cos(angle), sin(angle)
	return { -angleSin, angleCos, 0 }, { -latitudeSin * angleCos, -latitudeSin * angleSin, latitudeCos }, { latitudeCos * angleCos, latitudeCos * angleSin, latitudeSin }
end

-- heading and height in degrees -> vector in the sky
function Sky.fromLocal(axes, heading, height)
	heading, height = math.rad(heading), math.rad(height)
	local east, north, up = cos(height) * sin(heading), cos(height) * cos(heading), sin(height)
	local e, n, u = axes[1], axes[2], axes[3]
	return e[1] * east + n[1] * north + u[1] * up, e[2] * east + n[2] * north + u[2] * up, e[3] * east + n[3] * north + u[3] * up
end

function Sky.toLocal(axes, x, y, z)
	local e, n, u = axes[1], axes[2], axes[3]
	local up = x * u[1] + y * u[2] + z * u[3]
	return math.deg(math.atan2(x * e[1] + y * e[2] + z * e[3], x * n[1] + y * n[2] + z * n[3])) % 360, math.deg(math.asin(math.max(-1, math.min(1, up))))
end

-- How far the moon is behind the sun, in degrees. Never close to it, or nobody could see it in the evening
function Sky.getMoonAngle(timestamp)
	local age = (timestamp / 86400 - 20677.73) / 29.530589 % 1 -- 0 is a new moon, as in August 2026
	return 360 * (0.375 - 0.175 * cos(age * 2 * math.pi))
end

local PASS, PASS_EVERY = 300, 480 -- seconds: the space station flies over the city, and again after this time
local VISIT, VISIT_EVERY = 150, 1800

--[[
	Returns the vector of an object, or nothing while it isn't in the sky. seconds is the time in seconds, it can have a
	fraction.
]]
function Sky.getPlace(object, axes, seconds)
	if object.ra then
		return Sky.toVector(object.ra, object.dec)
	elseif object.id == "moon" then
		local angle = Sky.getMoonAngle(seconds)
		local ra = (18 + angle / 15) % 24
		return Sky.toVector(ra, 21 * sin(math.rad(ra * 15)))
	elseif object.id == "station" then
		local part = seconds % PASS_EVERY / PASS
		if part >= 1 then
			return nil
		end
		-- a half circle from the southwest to the northeast that leans to the south
		local angle = part * math.pi
		local along, side, up = cos(angle), sin(angle) * 0.5, sin(angle) * 0.866
		local heading, height = math.deg(math.atan2(-along * 0.766 + side * 0.643, -along * 0.643 - side * 0.766)), math.deg(math.asin(up))
		return Sky.fromLocal(axes, heading, height)
	end
	local part = seconds % VISIT_EVERY / VISIT
	if part >= 1 then
		return nil
	end
	return Sky.fromLocal(axes, 300 + part * 50 + 6 * sin(part * 40), 28 + 7 * sin(part * 23))
end

local DIRECTIONS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }

function Sky.getDirection(heading)
	return DIRECTIONS[math.floor((heading + 22.5) / 45) % 8 + 1]
end
