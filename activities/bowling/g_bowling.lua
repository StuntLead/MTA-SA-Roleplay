--[[
	Bowling on the eight lanes of Strike & Cue (hall/g_hall.lua).

	Places on a lane are { x, y } in metres: x from its middle to the right, y from the foul line towards the pins.
]]

Bowling = {}

Bowling.PRICE = 25 -- for each player and game
Bowling.MAX_PLAYERS = 6
Bowling.BETS = { 0, 100, 500, 1000, 5000 } -- for each player, the best one gets everything
Bowling.THROW_TIME = 60 -- seconds for a throw
Bowling.MAX_TIMEOUTS = 3 -- after so many missed throws a player is out
Bowling.LEAVE_TIME = 90 -- seconds somebody can be out of the hall
Bowling.RUN_TIME = 1700 -- milliseconds from the start of the run-up until the ball leaves the hand
Bowling.CLEAR_TIME = 2600 -- the machine takes the fallen pins away

Bowling.LANES = { 1.115, 3.185, 4.765, 6.835, 8.415, 10.485, 12.065, 14.135 } -- their middles, from the left wall of the hall
Bowling.FOUL_LINE = 12.5 -- from the front wall
Bowling.HALF_WIDTH = 0.525
Bowling.GUTTER = 0.645 -- the middle of a gutter
Bowling.SIDE = 0.765 -- the walls beside the pins
Bowling.FIRST_PIN, Bowling.PIN_ROW, Bowling.PIN_GAP = 18.29, 0.264, 0.3048
Bowling.DECK_END, Bowling.PIT_END = 19.4, 20.12
Bowling.BALL_RADIUS = 0.108
Bowling.PIN_CENTER = 0.147 -- how high the middle of the weight of a pin is
Bowling.MAX_OFFSET = 0.42 -- of the ball from the middle when it is thrown
Bowling.MAX_ANGLE = math.rad(4)
Bowling.MIN_SPEED, Bowling.MAX_SPEED = 4.6, 9.6 -- metres per second

-- Where the pins stand, 1 is the one in front
Bowling.SPOTS = {}
for row = 0, 3 do
	for place = 0, row do
		table.insert(Bowling.SPOTS, { (place - row / 2) * Bowling.PIN_GAP, Bowling.FIRST_PIN + row * Bowling.PIN_ROW })
	end
end

function Bowling.toWorld(lane, x, y, height)
	return Hall.X + Bowling.LANES[lane] + x, Hall.Y + Bowling.FOUL_LINE + y, Hall.Z + (height or 0)
end

--[[
	Pins and throws travel as whole numbers, so that the server and every client calculate the same from them.
	pins: { [number] = { x, y } }, packed: { number, x, y, number, x, y, ... } in tenths of a millimetre
]]
function Bowling.packPins(pins)
	local packed = {}
	for number = 1, 10 do
		local pin = pins[number]
		if pin then
			table.insert(packed, number)
			table.insert(packed, math.floor(pin[1] * 10000 + 0.5))
			table.insert(packed, math.floor(pin[2] * 10000 + 0.5))
		end
	end
	return packed
end

function Bowling.unpackPins(packed)
	local pins = {}
	for index = 1, #packed, 3 do
		pins[packed[index]] = { packed[index + 1] / 10000, packed[index + 2] / 10000 }
	end
	return pins
end

function Bowling.getAllPins()
	return Bowling.packPins(Bowling.SPOTS)
end

local function round(value, lowest, highest)
	return math.max(lowest, math.min(highest, math.floor(value + 0.5)))
end

-- x: of the ball, angle: to the right in radians, power: 0 to 1, curve: -1 (to the left) to 1, miss: -1 to 1, 0 is perfect
function Bowling.packShot(x, angle, power, curve, miss)
	return {
		round(x * 1000, -Bowling.MAX_OFFSET * 1000, Bowling.MAX_OFFSET * 1000), round(angle * 100000, -Bowling.MAX_ANGLE * 100000, Bowling.MAX_ANGLE * 100000),
		round(power * 1000, 0, 1000), round(curve * 100, -100, 100), round(miss * 100, -100, 100),
	}
end

-- Returns the shot that a client has sent, or nothing if something is wrong with it
function Bowling.readShot(sent)
	if type(sent) ~= "table" then
		return nil
	end
	local limits = { { Bowling.MAX_OFFSET * 1000 }, { Bowling.MAX_ANGLE * 100000 }, { 1000, 0 }, { 100 }, { 100 } }
	local shot = {}
	for index, limit in ipairs(limits) do
		local value = sent[index]
		if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value > limit[1] or value < (limit[2] or -limit[1]) then
			return nil
		end
		shot[index] = value
	end
	return shot
end
