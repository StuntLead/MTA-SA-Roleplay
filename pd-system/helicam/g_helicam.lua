--[[
	The camera of the LSPD helicopters, for the server and the clients.

	It hangs under the nose. One officer in the helicopter is the operator: they look through it, point the searchlight
	and lock the camera on a car or a person. Without looking through the camera they stay the operator, so that the
	target is still followed. Only the operator's client knows if something is in front of the target.
]]

HeliCam = {
	FACTION = 1, -- the LSPD
	KEY = "h",

	VIEW = 70, MIN_VIEW = 5, -- field of view without zoom, and with all of it
	MIN_PITCH = -89, MAX_PITCH = 12,

	LOCK_RANGE = 280, -- metres. The game shows cars up to about this distance
	LOST_TIME = 5000, -- milliseconds behind something until the target is lost

	LIGHT_RANGE = 200,
	LIGHT_PITCH = -35, -- where the light points when nobody points it

	SEND_INTERVAL = 150, -- milliseconds between two directions from the operator
}

-- Where the camera is, in metres in front of and above the middle of the helicopter
local PLACES = {
	[417] = { 4.2, -0.95 }, -- Leviathan
	[447] = { 1.8, -0.75 }, -- Seasparrow
	[469] = { 1.8, -0.75 }, -- Sparrow
	[487] = { 3.1, -0.8 }, -- Maverick
	[488] = { 2.3, -0.8 }, -- News Chopper
	[497] = { 3.1, -0.8 }, -- Police Maverick
	[548] = { 5.5, -2.2 }, -- Cargobob
	[563] = { 3.9, -1.15 }, -- Raindance
}

function HeliCam.getPlace(model)
	local place = PLACES[model]
	if place then
		return place[1], place[2]
	end
end

-- Is this a helicopter with the camera?
function HeliCam.isIn(vehicle)
	return isElement(vehicle) and getElementType(vehicle) == "vehicle" and PLACES[getElementModel(vehicle)] ~= nil
		and tonumber(getElementData(vehicle, "faction")) == HeliCam.FACTION
end
