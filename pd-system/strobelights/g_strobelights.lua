-- Strobe lights: what a light looks like, and the rules both sides check it against.
--
-- A light is { x, y, z, r, g, b, brightness, size, period, delay, pattern }:
--	x, y, z		position on the vehicle in metres (right, front, up)
--	brightness	0 to 1
--	size		radius of the glow in metres
--	period		length of one blinking cycle in milliseconds
--	delay		0 to 1, how far into the cycle this light starts, so lights can take turns
--	pattern		one of StrobeLights.PATTERNS

StrobeLights = {
	MAX_LIGHTS = 24,

	LIMITS = {
		x = { -10, 10 },
		y = { -20, 20 },
		z = { -10, 10 },
		r = { 0, 255 },
		g = { 0, 255 },
		b = { 0, 255 },
		brightness = { 0, 1 },
		size = { 0.05, 2 },
		period = { 100, 2000 },
		delay = { 0, 1 },
	},

	PATTERNS = { "blink", "double", "triple", "strobe", "police", "fade", "steady" },
}

local isPattern = {}
for _, pattern in ipairs(StrobeLights.PATTERNS) do
	isPattern[pattern] = true
end

function StrobeLights.clamp(field, value)
	local limit = StrobeLights.LIMITS[field]
	return math.max(limit[1], math.min(limit[2], value))
end

function StrobeLights.copyLights(lights)
	local copy = {}
	for index, light in ipairs(lights) do
		copy[index] = {}
		for field, value in pairs(light) do
			copy[index][field] = value
		end
	end
	return copy
end

-- Returns a copy holding only valid lights within the limits, or nil if anything is not usable.
function StrobeLights.cleanLights(lights)
	if type(lights) ~= "table" or #lights > StrobeLights.MAX_LIGHTS then
		return nil
	end

	local clean = {}
	for index, light in ipairs(lights) do
		if type(light) ~= "table" or not isPattern[light.pattern] then
			return nil
		end

		clean[index] = { pattern = light.pattern }
		for field in pairs(StrobeLights.LIMITS) do
			local value = light[field]
			if type(value) ~= "number" or value ~= value then
				return nil
			end
			clean[index][field] = StrobeLights.clamp(field, value)
		end
	end
	return clean
end
