-- What the members of the Los Santos Emergency Services hear about vehicle fires.

local LSES = 2
local SIREN_PAUSE = 30 * 1000 -- the siren of the station plays for 27 seconds
local SPREAD_DISTANCE = 30

local lastSiren

function tellFirefighters(lines, isUrgent)
	for _, player in ipairs(exports.factions:getPlayersInFaction(LSES)) do
		for _, line in ipairs(lines) do
			outputChatBox(line, player, 245, 40, 135)
		end
		if isUrgent then
			triggerClientEvent(player, "phones:radioDispatchBeep", player)
		end
	end
end

local function isBesideFire(vehicle, fires)
	local x, y, z = getElementPosition(vehicle)
	for other in pairs(fires) do
		if getElementDimension(other) == getElementDimension(vehicle) and getDistanceBetweenPoints3D(x, y, z, getElementPosition(other)) <= SPREAD_DISTANCE then
			return true
		end
	end
	return false
end

-- fires has the vehicles that burn already.
function alarmAboutFire(vehicle, place, fires)
	local name = exports.global:getVehicleName(vehicle)
	if isBesideFire(vehicle, fires) then
		tellFirefighters({ ("[RADIO] The vehicle fire at %s has spread to another vehicle: %s."):format(place, name) }, true)
		return
	end

	local isOnMap = getElementInterior(vehicle) == 0 and getElementDimension(vehicle) == 0
	tellFirefighters({
		("[RADIO] This is dispatch. A vehicle exploded and is on fire: %s."):format(name),
		("[RADIO] Location: %s.%s"):format(place, isOnMap and " We marked it on your map." or ""),
	}, true)
	if not lastSiren or getTickCount() - lastSiren >= SIREN_PAUSE then
		lastSiren = getTickCount()
		soundAlarm(("There is a vehicle fire at %s."):format(place), "vehicle", place)
	end
end
