-- The train of the Neon Serpent.

local MAX_SPEED = 28

local cars, bars = {}, {}
local places = {} -- of the cars in this frame

local function getDistance(time)
	return Park.getDistance(time)
end

-- Of the train, in metres per second
local function getSpeed(view)
	if view.state.phase ~= "riding" then
		return 0
	end
	local time = getTickCount() - view.start
	return (Park.getDistance(time + 100) - Park.getDistance(time - 100)) * 5
end

local wasBraking = false

RideView.add("coaster", {
	center = { 255, -2042, 15 }, distance = 700, lightDistance = 350, hasBars = true,

	load = function()
		local files = { "coaster_car_head", "coaster_car_mid", "coaster_car_mid", "coaster_car_mid", "coaster_car_mid", "coaster_car_tail" }
		local loaded = {}
		for index, file in ipairs(files) do
			local place = Park.getCar(Track.PARKED, index)
			cars[index], bars[index] = RideView.createObject(file, place, loaded), RideView.createObject("coaster_bar", place, loaded)
			if not cars[index] or not bars[index] then
				return false
			end
		end
	end,

	place = function(view, time)
		local distance, angle = getDistance(time), RideView.getBarAngle(view)
		for index = 1, Park.CARS do
			places[index] = Park.getCar(distance, index)
			RideView.placeObject(cars[index], places[index])
			RideView.placeObject(bars[index], places[index], Park.BAR[1], Park.BAR[2], Park.BAR[3], angle)
		end
	end,

	getSpeed = getSpeed,

	-- the outside view starts behind the train
	getOutside = function(_, seat, time)
		local x, y, z = Park.toWorld(Park.getCar(getDistance(time), math.ceil(seat / 2)), 0, 0, 0.8)
		return x, y, z, 9, math.rad(205)
	end,

	onFrame = function(view, time)
		local distance = getDistance(time)
		local isBraking = view.state.phase == "riding" and distance > Track.BRAKE[1] and distance < Track.BRAKE[2]
		if isBraking and not wasBraking and places[1] then
			RideView.playOnce("brake", places[1][1], places[1][2], places[1][3], 0.9)
		end
		wasBraking = isBraking
	end,

	loops = {
		{ name = "roar", distance = 170, get = function(view)
			local fast = math.min(1, getSpeed(view) / MAX_SPEED)
			return 0.12 + 0.95 * fast, 0.7 + 0.55 * fast, unpack(places[3], 1, 3)
		end },
		{ name = "chain", distance = 90, get = function(_, time)
			local distance = getDistance(time)
			return distance > Track.LIFT[1] and distance < Track.LIFT[2] + 12 and 0.75 or 0, 1, unpack(places[3], 1, 3)
		end },
		{ name = "wind", isOwn = true, get = function(view)
			local fast = math.min(1, getSpeed(view) / MAX_SPEED)
			return fast * fast * 0.9, 0.8 + 0.4 * fast
		end },
	},

	lights = {
		-- the eyes of the serpent
		{ size = 0.9, 0, 255, 225, 74, get = function() return Park.toWorld(places[1], -0.72, 1.9, 1.08) end },
		{ size = 0.9, 0, 255, 225, 74, get = function() return Park.toWorld(places[1], 0.72, 1.9, 1.08) end },
		{ 10, 110, 255, 200, get = function() return Park.toWorld(places[2], 0, 0, 2.6) end },
		{ 10, 255, 110, 210, get = function() return Park.toWorld(places[5], 0, 0, 2.6) end },
	},

	getStatus = function(view, _, speed)
		return view.state.phase == "riding" and math.floor(speed * 3.6 + 0.5) .. " km/h" or nil
	end,
})
