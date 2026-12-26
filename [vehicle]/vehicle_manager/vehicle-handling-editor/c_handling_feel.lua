--[[
	The buttons for how the car feels. Each one changes a few values that belong together by a small step, so clicking
	twice does twice as much.

	factor multiplies a value and add adds to it. limit is where the button stops, because the car gets strange beyond it.
]]

HandlingFeel = {}

HandlingFeel.BUTTONS = {
	{ "Slides too much", {
		{ "tractionMultiplier", factor = 1.06, limit = 4 },
		{ "tractionLoss", add = 0.02, limit = 0.98 },
	} },
	{ "Has too much grip", {
		{ "tractionMultiplier", factor = 0.94, limit = 0.3 },
		{ "tractionLoss", add = -0.02, limit = 0.6 },
	} },
	{ "Back slides out", {
		{ "tractionBias", add = -0.01, limit = 0.4 },
		{ "brakeBias", add = 0.02, limit = 0.8 },
	} },
	{ "Front pushes wide", {
		{ "tractionBias", add = 0.01, limit = 0.6 },
		{ "brakeBias", add = -0.02, limit = 0.35 },
	} },
	{ "Turns too slowly", {
		{ "steeringLock", add = 3, limit = 50 },
		{ "tractionMultiplier", factor = 1.02, limit = 4 },
	} },
	{ "Steering too twitchy", {
		{ "steeringLock", add = -3, limit = 15 },
		{ "tractionBias", add = -0.005, limit = 0.4 },
	} },
	{ "Too soft", {
		{ "suspensionForceLevel", factor = 1.12, limit = 3 },
		{ "suspensionDamping", factor = 1.1, limit = 0.2 },
	} },
	{ "Too stiff", {
		{ "suspensionForceLevel", factor = 0.89, limit = 0.4 },
		{ "suspensionDamping", factor = 0.91, limit = 0.03 },
	} },
	{ "Keeps bouncing", {
		{ "suspensionDamping", factor = 1.25, limit = 0.2 },
	} },
	{ "Nose dives when braking", {
		{ "suspensionAntiDiveMultiplier", add = 0.1, limit = 0.8 },
	} },
	{ "Rolls over", {
		{ "centerOfMassZ", add = -0.05, limit = -0.6 },
		{ "suspensionForceLevel", factor = 1.05, limit = 3 },
	} },
	{ "Stays too flat in corners", {
		{ "centerOfMassZ", add = 0.04, limit = 0.3 },
		{ "suspensionForceLevel", factor = 0.95, limit = 0.4 },
	} },
	{ "Sits too high", {
		{ "suspensionLowerLimit", add = 0.02, limit = -0.04 },
	} },
	{ "Sits too low", {
		{ "suspensionLowerLimit", add = -0.02, limit = -0.375 },
	} },
	{ "Wheels spin when leaving", {
		{ "engineAcceleration", factor = 0.94, limit = 1 },
		{ "tractionMultiplier", factor = 1.03, limit = 4 },
	} },
	{ "Brakes too weak", {
		{ "brakeDeceleration", factor = 1.1, limit = 30 },
		{ "tractionMultiplier", factor = 1.02, limit = 4 },
	} },
}

-- The values that a button changes. It is empty if they are all at their limit already.
function HandlingFeel.getChanges(button, values)
	local changes = {}
	for _, step in ipairs(button[2]) do
		local ref, limit = step[1], step.limit
		local value = values[ref]
		local new = step.factor and value * step.factor or value + step.add
		if new > value then
			new = math.max(value, math.min(limit, new))
		else
			new = math.min(value, math.max(limit, new))
		end
		new = Handling.clean(math.floor(new * 1000 + 0.5) / 1000)
		if new ~= value then
			changes[ref] = new
		end
	end
	return changes
end
