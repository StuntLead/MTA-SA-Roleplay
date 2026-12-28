-- The ship of the Salty Kraken, with one bar over the legs for each of its six rows.

local SHIP = Park.SHIP
local BAR_FRONT, BAR_UP = 0.62, 0.55 -- the bar turns around this place, seen from the floor under the seats

local ship
local bars = {}
local lastAngle, wasRising = 0, false

-- Radians in a second
local function getTurning(view)
	if view.state.phase ~= "riding" then
		return 0
	end
	local time = getTickCount() - view.start
	return (SHIP.getAngle(time + 50) - SHIP.getAngle(time - 50)) * 10
end

local function getMiddle(time)
	local angle = SHIP.getAngle(time)
	return SHIP.x, SHIP.y + 10 * math.sin(angle), SHIP.axle - 10 * math.cos(angle)
end

RideView.add("ship", {
	center = { SHIP.x, SHIP.y, Park.DECK + 6 }, hasBars = true,

	load = function()
		local loaded = {}
		ship = RideView.createObject("ride_ship_boat", SHIP.getPlace(-1, 0), loaded)
		for index = 1, 6 do
			bars[index] = RideView.createObject("ride_ship_bar", SHIP.getPlace(-1, 0), loaded)
		end
		return ship and bars[6] and true or false
	end,

	place = function(view, time)
		local angle = RideView.getBarAngle(view) * 0.8
		RideView.placeObject(ship, SHIP.getPlace(-1, time))
		for index, bar in ipairs(bars) do
			local row = SHIP.rows[(index - 1) % 3 + 1]
			RideView.placeObject(bar, SHIP.getPlace(index <= 3 and 1 or -1, time), 0, -row[1] + BAR_FRONT, row[2] + BAR_UP, angle)
		end
	end,

	getOutside = function()
		return SHIP.x, SHIP.y, SHIP.axle - 5.5, 17, math.rad(-90)
	end,

	-- the wood creaks when the ship turns back
	onFrame = function(_, time)
		local angle = SHIP.getAngle(time)
		local isRising = math.abs(angle) > math.abs(lastAngle)
		if wasRising and not isRising and math.abs(angle) > 0.25 then
			local x, y, z = getMiddle(time)
			RideView.playOnce("creak", x, y, z, 0.35 + 0.35 * math.abs(angle), 0.9 + math.random() * 0.25)
		end
		lastAngle, wasRising = angle, isRising
	end,

	loops = {
		{ name = "whoosh", distance = 80, get = function(view, time)
			local fast = math.min(1, math.abs(getTurning(view)) / 1.2)
			return fast * fast * 0.8, 0.6 + 0.35 * fast, getMiddle(time)
		end },
		{ name = "wind", isOwn = true, get = function(view)
			local fast = math.min(1, math.abs(getTurning(view)) / 1.2)
			return fast * fast * 0.5, 0.75 + 0.3 * fast
		end },
	},

	lights = {
		{ 13, 120, 255, 170, get = function(_, time) local x, y, z = getMiddle(time) return x + 3, y, z + 2.5 end },
		{ 13, 255, 200, 120, get = function(_, time) local x, y, z = getMiddle(time) return x - 3, y, z + 2.5 end },
	},
})
