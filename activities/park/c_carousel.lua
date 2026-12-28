-- The Starlight Carousel: everything above its base turns, and the animals go up and down. Its music is the organ in c_park.lua.

local CAROUSEL = Park.CAROUSEL
local HORSES, DOLPHINS = { "ride_horse_1", "ride_horse_2", "ride_horse_3" }, { "ride_dolphin_1", "ride_dolphin_2" }

local top
local animals = {}

RideView.add("carousel", {
	center = { CAROUSEL.x, CAROUSEL.y, Park.DECK + 3 },

	load = function(view)
		local loaded = {}
		top = RideView.createObject("ride_carousel_top", Park.getUpright(CAROUSEL.x, CAROUSEL.y, Park.DECK, 0), loaded)
		for seat = 1, view.ride.seats do
			local file = seat <= CAROUSEL.horses and HORSES[seat % #HORSES + 1] or DOLPHINS[seat % #DOLPHINS + 1]
			animals[seat] = RideView.createObject(file, (view.ride.getSeat(seat, 0)), loaded)
			if not animals[seat] then
				return false
			end
		end
		return top ~= false and top ~= nil
	end,

	place = function(view, time)
		RideView.placeObject(top, Park.getUpright(CAROUSEL.x, CAROUSEL.y, Park.DECK, CAROUSEL.getAngle(time)))
		for seat, animal in ipairs(animals) do
			RideView.placeObject(animal, (view.ride.getSeat(seat, time)))
		end
	end,

	getOutside = function()
		return CAROUSEL.x, CAROUSEL.y, Park.DECK + 2.2, 13, math.rad(60)
	end,

	lights = {
		{ 12, 255, 200, 130, get = function() return CAROUSEL.x + 4, CAROUSEL.y, Park.DECK + 3.6 end },
		{ 12, 255, 200, 130, get = function() return CAROUSEL.x - 4, CAROUSEL.y, Park.DECK + 3.6 end },
	},
})
