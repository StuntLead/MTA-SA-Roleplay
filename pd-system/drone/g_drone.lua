--[[
	The police drone, item 278, for the server and the clients.

	An officer uses the item and flies the drone with their own client, which tells the server where it is. The server
	passes that on to everyone near it, and to who watches its camera (cams/s_cams.lua). Without a pilot at the controls
	the drone flies home by itself.

	On the server a drone is an element of the type "drone". The clients make the model, the sound and the light.
]]

Drones = {
	ITEM = 278, -- its value is the battery, in percent

	FLIGHT_TIME = 480, -- seconds with a full battery
	LIGHT_USE = 1.5, -- the battery goes this much faster with the searchlight on
	CHARGE = 10, -- percent per minute, in the case
	RETURN_BATTERY = 10, -- percent, then it flies home

	RANGE = 300, -- metres from the pilot
	WEAK_SIGNAL = 230,
	HEIGHT = 150, -- metres above the pilot

	SEND_INTERVAL = 120, -- milliseconds between two places from the pilot
	FASTEST = 22, -- metres per second

	VIEW = 75, -- field of view without zoom
	MIN_PITCH = -88, MAX_PITCH = 25,
}

-- Where a heading and a pitch in degrees look at, as a direction
function Drones.getFront(heading, pitch)
	heading, pitch = math.rad(heading), math.rad(pitch)
	return -math.sin(heading) * math.cos(pitch), math.cos(heading) * math.cos(pitch), math.sin(pitch)
end

-- The same direction, and what is up in the picture
function Drones.getView(heading, pitch)
	local frontX, frontY, frontZ = Drones.getFront(heading, pitch)
	return frontX, frontY, frontZ, Drones.getFront(heading, pitch + 90)
end
