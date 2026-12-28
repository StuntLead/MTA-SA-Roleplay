-- The Sunset Wheel never stops for a ride: people get in at the bottom, and get out there after one round.

local WHEEL = Park.WHEEL
local CHECK_INTERVAL = 250
local FULL = 2 * math.pi

local base, baseTick = 0, getTickCount() -- how far it had turned at this time (radians)
local isStopped = false
local stopTimer

local function getTurned()
	return isStopped and base or base + (getTickCount() - baseTick) / WHEEL.round * FULL
end

local function getAngle(seat)
	return WHEEL.getCabinAngle(math.ceil(seat / WHEEL.inCabin), getTurned())
end

local function setStopped(shouldStop)
	base, baseTick = getTurned(), getTickCount()
	isStopped = shouldStop
	if isTimer(stopTimer) then
		killTimer(stopTimer)
	end
	stopTimer = shouldStop and setTimer(function() setStopped(false) end, WHEEL.pause, 1) or nil
	Rides.update("wheel")
end

Rides.setHandler("wheel", {
	isAlwaysMoving = true,
	help = "Press E at the desk to stop the wheel for a moment, so people can get in.",
	getTime = getTurned,
	getExtra = function()
		return { turned = getTurned(), isStopped = isStopped }
	end,
	canSit = function(_, seat)
		return math.abs(getAngle(seat)) <= WHEEL.window
	end,
	canGetUp = function(state, seat)
		return not state.riders[seat].admission
	end,
	onSit = function(state, seat)
		local rider = state.riders[seat]
		rider.leaves = getTurned() + WHEEL.window - getAngle(seat) -- the ride begins: the ticket is used
		rider.arrives = getTurned() + FULL - getAngle(seat) -- at the bottom again
	end,
	onDesk = function()
		setStopped(not isStopped)
	end,
})

setTimer(function()
	local state, turned = Rides.states.wheel, getTurned()
	local arrived, hasChanged = {}, false
	for seat, rider in pairs(state.riders) do
		if not rider.admission and turned >= rider.leaves then
			rider.admission = isElement(rider.player) and Park.takeTicket(rider.player, "wheel")
			if not rider.admission then -- gave the ticket away in the meantime
				Rides.standUp(state, seat)
				if isElement(rider.player) then
					Rides.refuse(state, rider.player)
				end
			end
			hasChanged = true
		elseif rider.admission and turned >= rider.arrives then
			Rides.standUp(state, seat)
			table.insert(arrived, { rider.character, rider.admission })
			hasChanged = true
		end
	end
	if #arrived > 0 then
		Rides.say(state, state.ride.goodbye)
		Rides.pay(state, arrived)
	end
	if hasChanged then
		Rides.update("wheel")
	end
end, CHECK_INTERVAL, 0)
