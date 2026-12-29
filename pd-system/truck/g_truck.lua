--[[
	The command truck of the LSPD: a Linerunner with a trailer full of screens. For the server and the clients.

	The trailer is a normal vehicle of the faction. Its outside is made of models of our own (c_truck_outside.lua), and its
	inside is a room in its own interior and dimension, which only exists on the clients of who is in there (c_truck_room.lua).

	All places are seen from the middle of the trailer, or of the room: to the right, to the front, up.
	Element data of the trailer:
		"command:truck" = { id = of the vehicle, up, lights, blue, door, jammer, drone, page, broken = { dish, mast } }
		"command:eye" = { heading, pitch } of the camera on the mast, seen from the trailer
]]

Truck = {
	TRACTOR = 403, TRAILER = 435,
	FACTION = 1,

	INTERIOR = 34, DIMENSION = 20000, -- plus the ID of the trailer, as in the vehicle-interiors resource
	ROOM = { 0, 0, 1300 },

	SET_UP_TIME = 12000, -- milliseconds to fold everything out or in
	MAX_TILT = 7, -- degrees, then the ground isn't flat enough
	DOOR_SPEED = 10, -- km/h, faster than this nobody gets in or out

	-- outside, on the ground
	DOOR = { 2.2, 0, -0.5 },
	DOOR_UP = { 3.7, 0, -0.5 }, -- below the steps
	REAR = { 0, -5.1, -0.5 }, -- the drawer with the barriers, and the ladder
	GROUND = -1.5,

	-- on the roof
	PAD = { 0, 1.3, 2.75 },
	DISH = { 0, 5.5, 3.1 },
	MAST = { -0.7, -3.4 },
	MAST_DOWN = 2.6, MAST_UP = 9, -- how high the head of the mast is
	EYE = 0.32, -- the lens, above the head of the mast
	MAST_FOV = 60,

	-- in the room
	INSIDE = { 0.95, 0, 1 },
	SEATS = { { -0.75, 4.3 }, { 0.75, 4.3 } }, -- for the cameras, for the drone
	INTERVIEW_Y = -3.25, -- behind this is the interview room
	INTERVIEW_CAMERA = { 1.2, -5.42, 2.2, -0.6, -4.2, 0.6 }, -- where it is and where it looks

	JAMMER_RANGE = 150, JAMMER_TIME = 600, JAMMER_COOLING = 600, -- metres, seconds
	TRACK_BIG = 450, TRACK_SMALL = 60, TRACK_TIME = 60, -- radius of the circles, and seconds until it gets small
	KNOCK_TIME = 20, -- seconds to let somebody in

	MARKS = {
		{ id = "danger", name = "Danger", color = { 255, 80, 70 }, blip = 20 },
		{ id = "meet", name = "Meeting point", color = { 80, 220, 130 }, blip = 41 },
		{ id = "block", name = "Roadblock", color = { 255, 190, 60 }, blip = 0 },
		{ id = "target", name = "Target", color = { 200, 120, 255 }, blip = 23 },
	},
	MAX_MARKS = 12,

	BARRIERS = {
		{ id = "cone", name = "Cone", model = 1238, height = 0.33 },
		{ id = "barrier", name = "Barrier", model = 1228, height = 0.42 },
		{ id = "tape", name = "Police tape", model = 1459, height = 0.55, isTape = true },
	},
	MAX_BARRIERS = 40, BARRIER_RANGE = 60, -- metres from the trailer
}

function Truck.getState(trailer)
	return isElement(trailer) and getElementData(trailer, "command:truck") or nil
end

-- A place seen from the trailer, in the world
function Truck.toWorld(trailer, x, y, z)
	local matrix = getElementMatrix(trailer)
	return x * matrix[1][1] + y * matrix[2][1] + z * matrix[3][1] + matrix[4][1],
		x * matrix[1][2] + y * matrix[2][2] + z * matrix[3][2] + matrix[4][2],
		x * matrix[1][3] + y * matrix[2][3] + z * matrix[3][3] + matrix[4][3]
end

function Truck.toRoom(x, y, z)
	return Truck.ROOM[1] + x, Truck.ROOM[2] + y, Truck.ROOM[3] + (z or 0)
end

function Truck.isInside(element)
	return getElementInterior(element) == Truck.INTERIOR and getElementDimension(element) > Truck.DIMENSION
end

function Truck.getSpeed(vehicle)
	local x, y, z = getElementVelocity(vehicle)
	return math.sqrt(x * x + y * y + z * z) * 180
end

-- Where the door is for people outside: at the bottom of the steps once they are out
function Truck.getDoor(trailer)
	local state = Truck.getState(trailer)
	return Truck.toWorld(trailer, unpack(state and state.up and Truck.DOOR_UP or Truck.DOOR))
end
