--[[
	Finds the handling for the results the player asked for: it measures the car, changes several values at once, and
	repeats that until the results are close enough.

	How the game uses the values (from its own code, all of it is checked by measuring):
	- The top speed is 1.2 times the lower one of these two: Max Speed, and the speed where the drag is a sixth of the
	  acceleration. So on many cars a higher Max Speed alone does nothing, because the drag is in the way.
	- The tyres can only pass on so much force. More acceleration makes the wheels spin and more braking power makes
	  them lock, and then only more traction helps.
]]

HandlingTuner = {}

local MAX_ROUNDS = 8
local MAX_SPEED_LOSS = 1.8 -- the game always makes Max Speed this much lower
local DRAG_MARGIN = 1.04

-- The results that can be asked for. tolerance: how far off is still fine. values: what has an influence on it.
HandlingTuner.RESULTS = {
	{
		key = "time", name = "0 to 100 km/h", unit = "s", format = "%.1f", min = 1, max = 60, tolerance = 0.03,
		values = { "engineAcceleration", "engineInertia", "maxVelocity", "dragCoeff", "numberOfGears", "handlingFlags", "driveType", "mass", "tractionMultiplier", "tractionLoss",
			"tractionBias", "suspensionForceLevel", "suspensionFrontRearBias", "suspensionLowerLimit", "suspensionAntiDiveMultiplier",
			"centerOfMassX", "centerOfMassY", "centerOfMassZ" },
	},
	{
		key = "top", name = "Top speed", unit = "km/h", format = "%.0f", min = 30, max = 325, tolerance = 0.012,
		values = { "engineAcceleration", "engineInertia", "maxVelocity", "dragCoeff", "numberOfGears", "handlingFlags", "driveType", "mass" },
	},
	{
		key = "brake", name = "Braking from 100", unit = "m", format = "%.0f", min = 5, max = 200, tolerance = 0.04,
		values = { "brakeDeceleration", "brakeBias", "mass", "tractionMultiplier", "tractionLoss", "tractionBias", "suspensionForceLevel",
			"suspensionFrontRearBias", "suspensionLowerLimit", "suspensionAntiDiveMultiplier", "centerOfMassX", "centerOfMassY", "centerOfMassZ" },
	},
	{
		key = "grip", name = "Cornering grip", unit = "g", format = "%.2f", min = 0.2, max = 6, tolerance = 0.04,
		values = { "tractionMultiplier", "tractionLoss", "tractionBias", "steeringLock", "mass", "turnMass", "suspensionForceLevel", "suspensionDamping",
			"suspensionFrontRearBias", "suspensionLowerLimit", "centerOfMassX", "centerOfMassY", "centerOfMassZ" },
	},
}

local function copy(values)
	local result = {}
	for key, value in pairs(values) do
		result[key] = value
	end
	return result
end

local function round(value, step)
	return Handling.clean(math.floor(value / step + 0.5) * step)
end

-- The speed in km/h where the drag is a sixth of the acceleration.
local function getDragSpeed(values)
	return 180 * math.sqrt(values.engineAcceleration / 7.5 / math.max(0.01, values.dragCoeff))
end

-- The speed that the game multiplies by 1.2.
local function getBaseSpeed(values)
	return math.max(1, math.min(values.maxVelocity - MAX_SPEED_LOSS, getDragSpeed(values)))
end

function HandlingTuner.getExpectedTopSpeed(values)
	return getBaseSpeed(values) * 1.2
end

-- How far a result is off, where 1 is just close enough.
local function getError(result, measured, target)
	return math.abs(math.log(measured / target)) / result.tolerance
end

-- The next values to try. memory holds what happened in the rounds before.
function HandlingTuner.improve(values, measured, targets, memory)
	local new = copy(values)
	local wantedGrip = 1

	local function isOff(key)
		if not targets[key] then
			return false
		end
		for _, result in ipairs(HandlingTuner.RESULTS) do
			if result.key == key then
				return getError(result, measured[key], targets[key]) > 1
			end
		end
	end

	-- Changes one value by a factor. If the last change in this direction hardly helped, the tyres are the limit: then it
	-- goes back to the value before, and more grip is needed.
	local function adjust(ref, key, factor)
		local last = memory[key]
		-- The highest value that was too low, and the lowest one that was too high. The right one is between them.
		local tried = memory.tried[key] or {}
		memory.tried[key] = tried
		if factor > 1 then
			tried.low = math.max(tried.low or 0, values[ref])
		else
			tried.high = math.min(tried.high or math.huge, values[ref])
		end
		if last and last.factor > 1.05 and factor > 1 and math.log(last.measured / measured[key]) < 0.3 * math.log(last.factor) then
			new[ref] = last.value
			wantedGrip = math.max(wantedGrip, math.min(1.5, factor))
			memory[key] = nil
			memory.isGripLimited = memory.isGripLimited or {}
			memory.isGripLimited[key] = true
			return
		end
		local value = values[ref] * math.max(0.5, math.min(2, factor))
		if tried.low and tried.high and tried.low < tried.high and (value <= tried.low or value >= tried.high) then
			value = (tried.low + tried.high) / 2
		end
		new[ref] = Handling.clamp(ref, round(value, 0.01))
		memory[key] = { factor = new[ref] / values[ref], value = values[ref], measured = measured[key] }
	end

	if isOff("grip") then
		new.tractionMultiplier = Handling.clamp("tractionMultiplier", round(values.tractionMultiplier * targets.grip / measured.grip, 0.001))
		memory.time, memory.brake = nil, nil -- other tyres, so what was learned about them doesn't count anymore
		memory.isGripLimited = nil
	end
	local gripLimited = memory.isGripLimited or {}
	if isOff("time") and not (targets.grip and gripLimited.time) then
		adjust("engineAcceleration", "time", measured.time / targets.time)
	end
	if isOff("brake") and not (targets.grip and gripLimited.brake) then
		adjust("brakeDeceleration", "brake", measured.brake / targets.brake)
	end
	if wantedGrip > 1 and not targets.grip then
		new.tractionMultiplier = Handling.clamp("tractionMultiplier", round(values.tractionMultiplier * wantedGrip, 0.001))
		memory.isGripLimited = nil
	end
	if new.tractionMultiplier ~= values.tractionMultiplier then
		memory.tried = {}
	end

	-- The top speed. Without a target it stays the same, also when the acceleration changes.
	if isOff("top") then
		memory.baseSpeed = getBaseSpeed(values) * targets.top / measured.top
	end
	local baseSpeed = memory.baseSpeed
	if math.abs(getBaseSpeed(new) / baseSpeed - 1) > 0.003 then
		new.maxVelocity = Handling.clamp("maxVelocity", round(baseSpeed + MAX_SPEED_LOSS, 0.1))
		local highestDrag = new.engineAcceleration / 7.5 * (180 / (baseSpeed * DRAG_MARGIN)) ^ 2
		if memory.drag <= highestDrag then
			new.dragCoeff = memory.drag
		else
			new.dragCoeff = Handling.clamp("dragCoeff", round(highestDrag - 0.0005, 0.001))
		end
	end
	return new
end

---- Measuring

-- Everything that was measured since the editor was opened, so that nothing has to be measured twice.
local measurements = {}

function HandlingTuner.forgetMeasurements()
	measurements = {}
end

local function remember(key, values, value, isEstimate)
	table.insert(measurements, 1, { key = key, values = copy(values), value = value, isEstimate = isEstimate })
end

-- The measured result for these values, if none of the values that matter for it have changed since.
function HandlingTuner.getMeasured(key, values)
	for _, result in ipairs(HandlingTuner.RESULTS) do
		if result.key == key then
			for _, measurement in ipairs(measurements) do
				local isSame = measurement.key == key
				for _, ref in ipairs(result.values) do
					isSame = isSame and measurement.values[ref] == values[ref]
				end
				if isSame then
					return measurement.value, measurement.isEstimate
				end
			end
		end
	end
end

local function measureAll(values, wanted, isAgain)
	local measured = {}
	local function isNeeded(key)
		measured[key] = not isAgain and wanted[key] and HandlingTuner.getMeasured(key, values)
		return wanted[key] and not measured[key]
	end

	if isNeeded("time") then
		local time, isEstimate = Track.measureAcceleration()
		remember("time", values, time, isEstimate)
		measured.time = time
	end
	if isNeeded("brake") then
		measured.brake = Track.measureBraking()
		remember("brake", values, measured.brake)
	end
	if isNeeded("grip") then
		measured.grip = Track.measureGrip()
		remember("grip", values, measured.grip)
	end
	if isNeeded("top") then
		measured.top = Track.measureTopSpeed(HandlingTuner.getExpectedTopSpeed(values))
		remember("top", values, measured.top)
	end
	return measured
end

function HandlingTuner.format(key, value, isEstimate)
	for _, result in ipairs(HandlingTuner.RESULTS) do
		if result.key == key then
			return value and (isEstimate and "over " or "") .. result.format:format(value) .. " " .. result.unit or "-"
		end
	end
end

-- Only measures the car, also if that was measured before: the weather may have changed. runs holds one or more
-- { title, values }, and the first values have to be what the car has now.
function HandlingTuner.measure(vehicle, runs, whenDone)
	HandlingTests.start(vehicle, runs[1].title, function()
		for index, run in ipairs(runs) do
			if index > 1 then
				Track.setTitle(run.title)
				Track.setHandling(run.values)
			end
			measureAll(run.values, { time = true, brake = true, grip = true, top = true }, true)
		end
	end, whenDone)
end

---- Tuning

local function getLines(measured, targets)
	local lines = {}
	for _, result in ipairs(HandlingTuner.RESULTS) do
		if targets[result.key] then
			table.insert(lines, ("%s: %s, wanted %s"):format(result.name,
				HandlingTuner.format(result.key, measured and measured[result.key]), HandlingTuner.format(result.key, targets[result.key])))
		end
	end
	return lines
end

-- Why it can't get closer, in words that say what to do about it.
local function getExplanation(values, targets, off, memory)
	local gripLimited = memory.isGripLimited or {}
	local reasons = {}
	if off.time then
		if gripLimited.time then
			table.insert(reasons, "It can't pull away quicker with this grip, because the wheels spin. Ask for more grip"
				.. (values.driveType == "awd" and "." or ", or choose awd as drive type."))
		elseif values.engineAcceleration >= Handling.getDefinition("engineAcceleration")[3] then
			table.insert(reasons, "Acceleration is at its highest value.")
		end
	end
	if off.brake and gripLimited.brake then
		table.insert(reasons, "It can't stop sooner with this grip, because the wheels lock. Ask for more grip.")
	end
	if off.top and values.maxVelocity >= Handling.getDefinition("maxVelocity")[3] then
		table.insert(reasons, "Max Speed is at its highest value.")
	end
	if #reasons == 0 then
		table.insert(reasons, "Press Find handling again to go on from here.")
	end
	return table.concat(reasons, " ")
end

--[[
	Looks for values that give the wanted results. targets: for example { time = 8, top = 210 }, the others may change.
	whenDone gets a reason if it was stopped, and else { values, measured, isClose, explanation }.
]]
function HandlingTuner.find(vehicle, startValues, targets, whenDone)
	HandlingTests.start(vehicle, "Looking for the handling", function()
		local values = copy(startValues)
		local memory = { baseSpeed = getBaseSpeed(values), drag = values.dragCoeff, tried = {} }
		local best
		for round = 1, MAX_ROUNDS do
			Track.setTitle(("Looking for the handling: round %d of up to %d"):format(round, MAX_ROUNDS))
			Track.setHandling(values)
			local measured = measureAll(values, targets)
			Track.setLines(getLines(measured, targets))

			local total, off = 0, {}
			for _, result in ipairs(HandlingTuner.RESULTS) do
				if targets[result.key] then
					local distance = getError(result, measured[result.key], targets[result.key])
					total = total + distance
					off[result.key] = distance > 1 or nil
				end
			end
			if not best or total < best.total then
				best = { total = total, values = values, measured = measured, off = off, isClose = next(off) == nil }
			end
			if best.isClose then
				break
			end

			local new = HandlingTuner.improve(values, measured, targets, memory)
			if next(Handling.getChanges(values, new)) == nil then
				break -- nothing left to try
			end
			values = new
		end
		Track.setHandling(best.values)
		best.explanation = getExplanation(best.values, targets, best.off, memory)
		return best
	end, whenDone)
end
