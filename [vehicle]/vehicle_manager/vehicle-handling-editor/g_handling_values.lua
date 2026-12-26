-- What can be changed in the handling editor: the name, the lowest and the highest value, and the step of the - and + buttons.
handlingValues = {
	{"Max Speed (Km/h)", 0.1, 275, ref = 'maxVelocity', step = 1},
	{"Acceleration", 0.1, 75, ref = 'engineAcceleration', step = 0.1},
	{"Engine Inertia", 0.1, 30, ref = 'engineInertia', step = 0.5},
	
	{"Suspension Height", -0.375, 0.1, ref = 'suspensionLowerLimit', step = 0.005},
	{"Suspension Bias", 0.05, 0.95, ref = 'suspensionFrontRearBias', step = 0.01},
	{"Suspension Force", 0.01, 3, ref = 'suspensionForceLevel', step = 0.05},
	{"Suspension Damping", 0.01, 0.2, ref = 'suspensionDamping', step = 0.005},
	{"Suspension Anti-Dive", 0, 1, ref = 'suspensionAntiDiveMultiplier', step = 0.05},
	{"Steering Lock", 0.1, 55, ref = 'steeringLock', step = 1},
	
	{"Mass Weight (Kg)", 50, 10000, ref = 'mass', step = 10},
	{"Center of Mass X", -1, 1, ref = 'centerOfMassX', step = 0.01},
	{"Center of Mass Y", -1, 1, ref = 'centerOfMassY', step = 0.01},
	{"Center of Mass Z", -1, 1, ref = 'centerOfMassZ', step = 0.01},

	{"Drag Coefficiency", 0.1, 6, ref = 'dragCoeff', step = 0.05},
	{"Braking Power", 0.1, 50, ref = 'brakeDeceleration', step = 0.1},
	{"Braking Bias", 0.1, 1, ref = 'brakeBias', step = 0.01},
	{"Traction Multiplier", 0.1, 6, ref = 'tractionMultiplier', step = 0.01},
	{"Traction Loss", 0.1, 1, ref = 'tractionLoss', step = 0.01},
	{"Traction Bias", 0.1, 1, ref = 'tractionBias', step = 0.01},
}

driveTypes = { "rwd", "fwd", "awd" }

Handling = {}

-- These are not in the editor, but loading the default handling changes them too, and undo has to bring them back.
local HIDDEN_VALUES = {
	"turnMass", "percentSubmerged", "numberOfGears", "engineType", "ABS", "suspensionHighSpeedDamping", "suspensionUpperLimit",
	"seatOffsetDistance", "collisionDamageMultiplier", "modelFlags", "handlingFlags",
}

local CENTER_OF_MASS = { "centerOfMassX", "centerOfMassY", "centerOfMassZ" }

function Handling.getDefinition(ref)
	for _, value in ipairs(handlingValues) do
		if value.ref == ref then
			return value
		end
	end
end

function Handling.getName(ref)
	local definition = Handling.getDefinition(ref)
	return ref == "driveType" and "Drive Type" or definition and definition[1]
end

-- The game stores 0.53 as 0.52999997138977. This only removes that noise, it does not round the value.
function Handling.clean(number)
	return tonumber(("%.6g"):format(number))
end

function Handling.isAllowed(ref, value)
	if ref == "driveType" then
		return value == "rwd" or value == "fwd" or value == "awd"
	end
	local definition = Handling.getDefinition(ref)
	return definition ~= nil and type(value) == "number" and value >= definition[2] - 0.0001 and value <= definition[3] + 0.0001
end

-- Without the limits of the editor, because a vehicle may already have a value outside of them and has to get it back with undo.
function Handling.isUsable(ref, value)
	if ref == "driveType" then
		return Handling.isAllowed(ref, value)
	end
	for _, hidden in ipairs(HIDDEN_VALUES) do
		if hidden == ref then
			return type(value) == "number" or type(value) == "string" or type(value) == "boolean"
		end
	end
	return Handling.getDefinition(ref) ~= nil and type(value) == "number" and math.abs(value) <= 100000
end

function Handling.clamp(ref, value)
	local definition = Handling.getDefinition(ref)
	return math.max(definition[2], math.min(definition[3], value))
end

-- All values by their ref, also the hidden ones.
function Handling.read(vehicle)
	local handling = getVehicleHandling(vehicle)
	for index, ref in ipairs(CENTER_OF_MASS) do
		handling[ref] = handling.centerOfMass[index]
	end

	local values = { driveType = handling.driveType }
	for _, value in ipairs(handlingValues) do
		values[value.ref] = Handling.clean(handling[value.ref])
	end
	for _, ref in ipairs(HIDDEN_VALUES) do
		values[ref] = handling[ref]
	end
	return values
end

-- Changes only the given values, so all other values stay exactly as they are.
function Handling.write(vehicle, values)
	local centerOfMass
	for index, ref in ipairs(CENTER_OF_MASS) do
		if values[ref] then
			centerOfMass = centerOfMass or getVehicleHandling(vehicle).centerOfMass
			centerOfMass[index] = values[ref]
		end
	end
	if centerOfMass then
		setVehicleHandling(vehicle, "centerOfMass", centerOfMass)
	end

	for ref, value in pairs(values) do
		if ref == "suspensionLowerLimit" and math.abs(value) < 0.001 then
			value = 0.001 -- the game refuses 0
		end
		if ref:sub(1, 12) ~= "centerOfMass" then
			setVehicleHandling(vehicle, ref, value)
		end
	end
end

-- The values of the second table that differ from the first one.
function Handling.getChanges(from, to)
	local changes = {}
	for ref, value in pairs(to) do
		if from[ref] ~= value then
			changes[ref] = value
		end
	end
	return changes
end

handlings = {
	[1]={"mass", mass},
	[2]={"turnMass", turnMass},
	[3]={"dragCoeff", dragCoeff},
	[4]={"centerOfMass", centerOfMass, true},
	[5]={"percentSubmerged", percentSubmerged},
	[6]={"tractionMultiplier", tractionMultiplier},
	[7]={"tractionLoss", tractionLoss},
	[8]={"tractionBias", tractionBias},
	[9]={"numberOfGears", numberOfGears},
	[10]={"maxVelocity", maxVelocity},
	[11]={"engineAcceleration", engineAcceleration},
	[12]={"engineInertia", engineInertia},
	[13]={"driveType", driveType, false, true},
	[14]={"engineType", engineType, false, true},
	[14]={"engineType", engineType, false, true},
	[15]={"brakeDeceleration", brakeDeceleration},
	[16]={"brakeBias", brakeBias},
	[17]={"ABS", ABS},
	[18]={"steeringLock", steeringLock},
	[19]={"suspensionForceLevel", suspensionForceLevel},
	[20]={"suspensionDamping", suspensionDamping},
	[21]={"suspensionHighSpeedDamping", suspensionHighSpeedDamping},
	[22]={"suspensionUpperLimit", suspensionUpperLimit},
	[23]={"suspensionLowerLimit", suspensionLowerLimit},
	[24]={"suspensionFrontRearBias", suspensionFrontRearBias},
	[25]={"suspensionAntiDiveMultiplier", suspensionAntiDiveMultiplier},
	[26]={"seatOffsetDistance", seatOffsetDistance},
	[27]={"collisionDamageMultiplier", collisionDamageMultiplier},
	[28]={"monetary", monetary},
	[29]={"modelFlags", modelFlags},
	[30]={"handlingFlags", handlingFlags},
	[31]={"headLight", headLight, false, true},
	[32]={"tailLight", tailLight, false, true},
	[33]={"animGroup", animGroup}
}