-- The Sunset Wheel. The server tells how far it had turned at some time, and whether a worker stopped it.

local WHEEL = Park.WHEEL
local FILES = { "ride_wheel_cabin_1", "ride_wheel_cabin_2", "ride_wheel_cabin_3" }
local FULL = 2 * math.pi
local SMOOTHNESS = 3 -- it doesn't stop from one moment to the next

local rim
local cabins = {}
local turned, lastTick -- as it is shown

local function getTarget(view)
	local extra = view.state.extra
	if not extra then
		return 0
	end
	return extra.isStopped and extra.turned or extra.turned + (getTickCount() - view.start - view.state.elapsed) / WHEEL.round * FULL
end

local function getAngle(view, seat)
	return WHEEL.getCabinAngle(math.ceil(seat / WHEEL.inCabin), getTarget(view))
end

RideView.add("wheel", {
	center = { WHEEL.x, WHEEL.y, WHEEL.z }, distance = 1200, isAlwaysMoving = true,

	load = function()
		local loaded = {}
		rim = RideView.createObject("ride_wheel_rim", { WHEEL.x, WHEEL.y, WHEEL.z }, loaded)
		local farModel = Park.loadModel("ride_wheel_rim_far", true)
		local far = farModel and createObject(farModel, WHEEL.x, WHEEL.y, WHEEL.z, 0, 0, 0, true)
		if not rim or not far then
			return false
		end
		setElementCollisionsEnabled(far, false)
		setLowLODElement(rim, far)
		for cabin = 1, WHEEL.cabins do
			cabins[cabin] = RideView.createObject(FILES[(cabin - 1) % #FILES + 1], WHEEL.getCabin(cabin, 0), loaded)
			if not cabins[cabin] then
				return false
			end
		end
		cabins.far = far
	end,

	getTime = function()
		return turned or 0
	end,

	onFrame = function(view)
		local target, now = getTarget(view), getTickCount()
		if not turned or math.abs(target - turned) > 0.4 then
			turned = target
		else
			turned = turned + (target - turned) * (1 - math.exp(-SMOOTHNESS * math.min(1, (now - lastTick) / 1000)))
		end
		lastTick = now
	end,

	place = function(view)
		local cosine, sine = math.cos(turned), math.sin(turned)
		local place = { WHEEL.x, WHEEL.y, WHEEL.z, 1, 0, 0, 0, cosine, sine, 0, -sine, cosine }
		RideView.placeObject(rim, place)
		RideView.placeObject(cabins.far, place)
		if view.cameraDistance < 330 then
			for cabin, object in ipairs(cabins) do
				RideView.placeObject(object, WHEEL.getCabin(cabin, turned))
			end
		end
	end,

	getSpeed = function()
		return 0
	end,

	getOutside = function(_, seat)
		local cabin = WHEEL.getCabin(math.ceil(seat / WHEEL.inCabin), turned)
		return cabin[1], cabin[2], cabin[3] - 1.3, 8, math.rad(90)
	end,

	canSit = function(view, seat)
		return math.abs(getAngle(view, seat)) < WHEEL.window * 0.95
	end,

	canGetUp = function(view, seat)
		local since = getTickCount() - view.boarded
		return since < 20000 and getAngle(view, seat) < WHEEL.window and getAngle(view, seat) > -WHEEL.window
	end,

	getDeskText = function(view)
		return view.state.extra and view.state.extra.isStopped and "Let the wheel turn again" or "Stop the wheel for a moment"
	end,

	getStatus = function(view, _, _, seat)
		local _, _, z = unpack(WHEEL.getCabin(math.ceil(seat / WHEEL.inCabin), turned))
		return math.max(0, math.floor(z - Park.DECK - 2.45)) .. " m above the pier"
	end,

	onState = function(view)
		local seat
		for number, player in pairs(view.state.riders) do
			if player == localPlayer then
				seat = number
			end
		end
		if seat ~= view.lastSeat then
			view.boarded, view.lastSeat = getTickCount(), seat
		end
	end,

	lights = {
		{ 14, 255, 170, 200, get = function() return WHEEL.x - 4.5, WHEEL.y, Park.DECK + 4 end },
		{ 14, 255, 190, 120, get = function() return WHEEL.x + 4.5, WHEEL.y, Park.DECK + 4 end },
	},
})
