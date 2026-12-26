-- Self-driving taxi: shows the customer where the car is, where it stops and where the ride goes.

local blip, marker, markerPlace
local destinationBlip

local function hide()
	if isElement(blip) then
		destroyElement(blip)
	end
	if isElement(marker) then
		destroyElement(marker)
	end
	blip, marker, markerPlace = nil, nil, nil
end

addEvent("tesla:status", true)
addEventHandler("tesla:status", localPlayer, function(status)
	if status and status.state == "riding" and status.x then
		if not isElement(destinationBlip) then
			destinationBlip = createBlip(status.x, status.y, status.z, 41)
		end
	elseif isElement(destinationBlip) then
		destroyElement(destinationBlip)
		destinationBlip = nil
	end

	local isComing = status and (status.state == "coming" or status.state == "waiting") and isElement(status.vehicle)
	if not isComing then
		hide()
		return
	end
	if not isElement(blip) then
		blip = createBlipAttachedTo(status.vehicle, 0, 3, 232, 33, 39, 255, 100)
	end
	local place = status.x and math.floor(status.x) .. " " .. math.floor(status.y)
	if place and status.state == "coming" and place ~= markerPlace then
		if isElement(marker) then
			destroyElement(marker)
		end
		markerPlace = place
		marker = createMarker(status.x, status.y, status.z + 2.2, "arrow", 1, 232, 33, 39, 180)
	elseif status.state == "waiting" and isElement(marker) then
		destroyElement(marker) -- the car is there now
		marker = nil
	end
end)
