-- The gondola of the Sky Drop, with a shoulder bar for each of its four sides.

local TOWER = Park.TOWER
local BAR_FRONT, BAR_UP = 1.72, 2.12 -- the bars turn around this place behind the heads
local BAR_OPEN = 1.5 -- radians

local gondola
local bars = {}
local lastSpeed = 0

-- Upwards, in metres per second
local function getSpeed(view)
	if view.state.phase ~= "riding" then
		return 0
	end
	local time, variation = getTickCount() - view.start, view.state.variation
	return (TOWER.getHeight(time + 50, variation) - TOWER.getHeight(time - 50, variation)) * 10
end

local function getMiddle(view, time)
	return TOWER.x, TOWER.y, Park.DECK + TOWER.getHeight(time, view.state.variation) + 1.5
end

RideView.add("tower", {
	center = { TOWER.x, TOWER.y, Park.DECK + 25 }, hasBars = true,

	load = function()
		local loaded = {}
		gondola = RideView.createObject("ride_tower_car", TOWER.getSide(1, 0), loaded)
		for side = 1, 4 do
			bars[side] = RideView.createObject("ride_tower_bar", TOWER.getSide(side, 0), loaded)
		end
		return gondola and bars[4] and true or false
	end,

	place = function(view, time)
		local variation, angle = view.state.variation, BAR_OPEN * RideView.getOpenness(view)
		RideView.placeObject(gondola, TOWER.getSide(1, time, variation))
		for side, bar in ipairs(bars) do
			RideView.placeObject(bar, TOWER.getSide(side, time, variation), 0, BAR_FRONT, BAR_UP, angle)
		end
	end,

	getOutside = function(view, seat, time)
		local x, y, z = getMiddle(view, time)
		return x, y, z, 10, math.rad(20 - math.floor((seat - 1) / TOWER.seatsOnSide) * 90)
	end,

	onFrame = function(view, time)
		local speed = getSpeed(view)
		if speed > lastSpeed and speed < -8 and lastSpeed < -12 and not view.hasBraked then
			view.hasBraked = true
			local x, y, z = getMiddle(view, time)
			RideView.playOnce("brake", x, y, z, 1)
		elseif speed > -1 then
			view.hasBraked = false
		end
		lastSpeed = speed
	end,

	loops = {
		{ name = "motor", distance = 70, get = function(view, time)
			local speed = getSpeed(view)
			return speed > 0.1 and 0.55 or 0, 0.85 + math.min(0.5, math.max(0, speed) * 0.09), getMiddle(view, time)
		end },
		{ name = "whoosh", distance = 110, get = function(view, time)
			local fast = math.min(1, math.max(0, -getSpeed(view)) / 24)
			return fast * 0.9, 0.75 + 0.5 * fast, getMiddle(view, time)
		end },
		{ name = "wind", isOwn = true, get = function(view, time)
			local fast = math.min(1, math.max(0, -getSpeed(view)) / 24)
			return 0.02 + math.min(0.12, TOWER.getHeight(time, view.state.variation) / 400) + fast * 0.8, 0.8 + 0.4 * fast
		end },
	},

	lights = {
		{ 12, 255, 130, 110, get = function(view, time) local x, y, z = getMiddle(view, time) return x - 3.5, y - 3.5, z + 1 end },
		{ 12, 120, 210, 255, get = function(view, time) local x, y, z = getMiddle(view, time) return x + 3.5, y + 3.5, z + 1 end },
	},

	getStatus = function(view, time)
		if view.state.phase ~= "riding" then
			return
		end
		return ("%d m      %d km/h"):format(TOWER.getHeight(time, view.state.variation) + 0.5, math.abs(getSpeed(view)) * 3.6 + 0.5)
	end,
})
