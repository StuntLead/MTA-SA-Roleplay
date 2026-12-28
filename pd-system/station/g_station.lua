-- Shared by the outside of the LSPD station: whether it was built, and where everything is.

Station = {
	FACTION = 1,
	GUARD = { name = "Officer Dale Pruitt", x = 1542.2, y = -1632.55, z = 13.38, rotation = 70 }, -- at the entrance of the parking lot
	MICROPHONE = {
		x = 1548.35, y = -1669.8, z = 13.85, -- where the speaker stands, behind the desk
		reach = 1.8, -- metres, to turn it on
		leash = 3, -- metres, who walks away further turns it off
		range = 60, -- metres, so far everybody hears the speakers
	},
	SPEAKERS = { { 1547.23, -1671.25, 14.45 }, { 1547.23, -1668.35, 14.45 } },
}

-- It only exists after /setupstation.
function Station.isBuilt()
	return getElementData(resourceRoot, "station:built") == true
end

function Station.isOutside(player)
	return getElementInterior(player) == 0 and getElementDimension(player) == 0
end

function Station.getDistance(player, place)
	return getDistanceBetweenPoints3D(place.x, place.y, place.z, getElementPosition(player))
end
