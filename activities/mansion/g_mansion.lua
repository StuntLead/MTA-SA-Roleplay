--[[
	The mansion above the Vinewood Sign: where everything is, and who may use it.

	The models and their places are in g_mansion_data.lua. The mansion belongs to the property of type 4 (House with real rooms)
	whose entrance or spawn point is on the plot. Its owner opens the gate and the doors with /gate. The owner and everybody
	with a key can use the tablets and the rest.
]]

local F1, F2 = 92.15, 97.15 -- the floors
local REAL_ROOMS = 4
local HOUSE_ID = 20 -- this property comes first, if more of them are on the plot
local DOOR_REACH, DOOR_SIDE = 2.6, 1.3 -- how close to a door /gate works
local GATE_WALK, GATE_DRIVE, GATE_SIDE = 7, 15, 7.5
local HOUSE_INTERVAL = 3000

Mansion.FLOORS = { F1, F2 }
Mansion.PLOT = { 1250, -800, 1453, -692, 82, 125 } -- a little bigger than the hedge
Mansion.CENTER = { 1370, -748 }

Mansion.HOUSES = { -- the walls: from, to
	{ 1340.2, -751.8, 91, 1399.8, -728.2, 101.3 },
	{ 1322.2, -765.8, 91, 1339.9, -742.2, 101.3 },
	{ 1420.2, -783.8, 91, 1437.8, -770.2, 95.6 },
}
Mansion.PANIC_ROOM = { 1340.2, -738.9, 91, 1343.9, -728.2, 96.6 }

-- The gate: its middle, the direction it stands in, and how far it slides
Mansion.GATE = { x = 1326.646, y = -711.787, z = 91.62, rotation = 15.607, slide = 9.3 }
Mansion.PORTAL = { x = 1326, y = -709.475, z = 91.5, rotation = 15.607 }
Mansion.GATE_BELL = { 1331.2, -707.3, 92.9 }
Mansion.GATE_OUTSIDE = { 1330.2, -706.2, 91.9 }
Mansion.FRONT_BELL = { 1372.6, -727.4, 93.6 }

Mansion.SHELF = { x = 1344, y = -734.8, z = F1, rotation = 90, back = -0.42, side = -1.62 }

-- The number of the leaves is the width of the opening through the width of a leaf. inside: on which side of the line the house is
for _, door in ipairs(Mansion.DOORS) do
	door.inside = (door.name == "front" or door.name == "spa") and -1 or 1
	door.isUpstairs = door.z > 95
	Mansion.DOORS[door.name] = door
end

Mansion.COLORS = {
	{ 255, 236, 205 }, { 255, 255, 255 }, { 64, 150, 255 }, { 60, 255, 215 }, { 90, 255, 90 }, { 255, 205, 60 }, { 255, 105, 40 }, { 255, 50, 60 },
	{ 255, 70, 190 }, { 160, 80, 255 },
}
Mansion.FILMS = { "Neon Drive", "Deep Sea", "Star Flight" }
Mansion.LINK = #Mansion.FILMS + 1 -- the number of the film from a link
Mansion.MAX_LINK = 220

-- What the tablet can change, and the values from the start
Mansion.DEFAULTS = {
	lights = true, color = 1, music = false, party = false, curtains = false, fountain = true, pool = 3, gateOpen = false, doorsOpen = false, isArmed = false, callsPolice = true,
	film = 0, link = "",
}

Mansion.TABLETS = { { 1364.6, -741.7, F1 + 1 }, { 1361.9, -739.9, F1 + 1 }, { 1383, -739.9, F1 + 1 }, { 1334.7, -753.9, F2 + 1 } }
Mansion.CLOSET = { 1333, -747.4, F2 + 1 }
Mansion.BARS = { { 1380.7, -730, F1 + 1 }, { 1400.5, -762.9, 93 } }
Mansion.CAMERA_WALL = { 1341.8, -734.4, F1 + 1 }
Mansion.PANIC_BUTTON = { 1343.2, -737.6, F1 + 1 }
Mansion.BOARDS = { { 1347.8, -769, 96 }, { 1347.8, -760.5, 93.8 } } -- the ends of the diving boards, over the pool in the east

Mansion.CAMERAS = {
	-- name, where it hangs, where it looks, field of view
	{ "Gate", 1321.9, -711.6, 96.4, 1330.4, -704.6, 91.8, 72 },
	{ "Driveway", 1362.2, -727.2, 99.6, 1364, -711, 92, 85 },
	{ "Front door", 1361.6, -726.6, 96.2, 1371.4, -727.6, 92.6, 60 },
	{ "Hall", 1363.6, -729, 99.8, 1373, -743, 92, 88 },
	{ "Living room", 1341, -739.8, 95.9, 1357, -748, 92, 85 },
	{ "Kitchen", 1398.9, -739.8, 95.9, 1384, -748, 92, 85 },
	{ "Office", 1350.8, -738.2, 95.9, 1345.4, -731.6, 92.2, 85 },
	{ "Pool", 1341.9, -756.6, 99.6, 1378, -773, 91, 82 },
	{ "Terrace", 1396.4, -786.2, 97.5, 1362, -791, 92, 80 },
	{ "Garden", 1401.8, -752.6, 99.8, 1427, -764, 92, 85 },
	{ "Helipads", 1318.6, -755.2, 101.5, 1285, -743, 92, 80 },
}

Mansion.BUTLER = { name = "Winston Hale", skin = 171, x = 1367, y = -731.6, z = F1 + 1, rotation = 320 }

---- Places where one can sit, lie or train: { kind, x, y, z, rotation, text }

Mansion.ANIMATIONS = {
	lie = { "BEACH", "bather" }, sit = { "INT_OFFICE", "OFF_Sit_Idle_Loop" }, run = { "GYMNASIUM", "gym_tread_sprint" },
	bike = { "GYMNASIUM", "gym_bike_pedal" }, box = { "GYMNASIUM", "GYMshadowbox" },
}

local spots = {}
Mansion.SPOTS = spots

local function add(kind, x, y, z, rotation, text)
	table.insert(spots, { kind = kind, x = x, y = y, z = z, rotation = rotation % 360, text = text })
end

local BEDS = {
	-- middle, floor, rotation (its head is at the back), distance of the two sides
	{ 1329.2, -754.45, F2, 0, 0.6 }, { 1341.75, -748, F2, 90, 0.5 }, { 1361.5, -748, F2, 270, 0.5 }, { 1378.5, -748, F2, 90, 0.5 },
	{ 1394, -745.75, F2, 0, 0.5 }, { 1398.3, -731.2, F2, 270 }, { 1398.3, -735.4, F2, 270 },
}
for _, bed in ipairs(BEDS) do
	local x, y, floor, rotation, side = unpack(bed)
	local cos, sin = math.cos(math.rad(rotation)), math.sin(math.rad(rotation))
	for _, across in ipairs(side and { -side, side } or { 0 }) do
		add("lie", x + across * cos - 0.2 * sin, y + across * sin + 0.2 * cos, floor + 1.62, rotation + 180, "Lie down")
	end
end
for _, row in ipairs({ { 1386.4, 0.6 }, { 1388.9, 0.4 }, { 1391.4, 0.2 }, { 1393.9, 0 } }) do
	for seat = 0, 5 do
		add("sit", row[1], -735.8 + seat * 1.3 + (seat > 2 and 0.45 or 0), F1 + row[2] + 1.06, 270, "Take a seat")
	end
end
for _, x in ipairs({ 1335.6, 1337, 1338.4 }) do
	add("sit", x, -755.2, F1 + 1, 180, "Sit in the sauna")
end
for _, tub in ipairs({ { 1326.6, -760.2, F1 + 0.92, 1.72 }, { 1371, -790.4, 92.92, 1.5 } }) do
	for index = 0, 3 do
		local angle = math.rad(45 + index * 90)
		add("sit", tub[1] + math.cos(angle) * tub[4], tub[2] + math.sin(angle) * tub[4], tub[3], 135 + index * 90, "Get into the hot tub")
	end
end
for index = 0, 3 do
	add("run", 1324.4 + index * 1.7, -745.65, F1 + 0.93, 0, "Run")
end
for index = 0, 2 do
	add("bike", 1331.86 + index * 1.4, -743.19, F1 + 1.02, 180, "Ride the bike")
end
add("box", 1338.2, -746.4, F1 + 1, 0, "Train at the bag")
for _, thing in ipairs(Mansion.THINGS) do
	if thing[1] == 1646 or thing[1] == 1647 then
		add("lie", thing[2], thing[3], thing[4] + 1.06, thing[5] + 180, "Lie in the sun")
	end
end

---- Where somebody is

local function isInBox(box, x, y, z)
	return x >= box[1] and x <= box[4] and y >= box[2] and y <= box[5] and z >= box[3] and z <= box[6]
end

function Mansion.isOnPlot(x, y, z)
	local plot = Mansion.PLOT
	return x >= plot[1] and x <= plot[3] and y >= plot[2] and y <= plot[4] and z >= plot[5] and z <= plot[6]
end

function Mansion.isInHouse(x, y, z)
	for _, box in ipairs(Mansion.HOUSES) do
		if isInBox(box, x, y, z) then
			return true
		end
	end
	return false
end

function Mansion.isInPanicRoom(x, y, z)
	return isInBox(Mansion.PANIC_ROOM, x, y, z)
end

function Mansion.isInWorld(element)
	return getElementInterior(element) == 0 and getElementDimension(element) == 0
end

-- True for a player who stands on the plot
function Mansion.isThere(player)
	return Mansion.isInWorld(player) and Mansion.isOnPlot(getElementPosition(player))
end

-- Returns how far a place is in front of the gate (outside is more than 0) and how far to the side
function Mansion.getAtGate(x, y)
	local gate = Mansion.GATE
	local angle = math.rad(gate.rotation)
	local alongX, alongY = math.cos(angle), math.sin(angle)
	local differenceX, differenceY = x - gate.x, y - gate.y
	return -differenceX * alongY + differenceY * alongX, differenceX * alongX + differenceY * alongY
end

-- Returns how far a place is behind the line of a door (inside is more than 0) and how far next to the opening
function Mansion.getAtDoor(door, x, y)
	local across, along = y - door.line, x
	if door.axis == "y" then
		across, along = x - door.line, y
	end
	return across * door.inside, math.max(door.from - along, along - door.to, 0)
end

-- Returns the door ("gate" for the gate) at a place, how far inside of it that is (outside is less than 0) and how far next to
-- the opening
function Mansion.getOpening(x, y, z, isDriving)
	local ahead, aside = Mansion.getAtGate(x, y)
	if math.abs(ahead) < (isDriving and GATE_DRIVE or GATE_WALK) and math.abs(aside) < GATE_SIDE and z > 88 and z < 98 then
		return "gate", -ahead, 0
	end
	local name, inside, nearest
	for _, door in ipairs(isDriving and {} or Mansion.DOORS) do
		local floor = Mansion.FLOORS[door.isUpstairs and 2 or 1]
		local behind, beside = Mansion.getAtDoor(door, x, y)
		local distance = math.abs(behind) + beside
		if z > floor - 0.5 and z < floor + 3 and math.abs(behind) < DOOR_REACH and beside < DOOR_SIDE and (not nearest or distance < nearest) then
			name, inside, nearest = door.name, behind, distance
		end
	end
	return name, inside, nearest and nearest - math.abs(inside)
end

---- The property and its keys

local house, houseTick

-- The property that the mansion belongs to, or nothing
function Mansion.getHouse()
	local now = getTickCount()
	if houseTick and now - houseTick < HOUSE_INTERVAL and (not house or isElement(house)) then
		return house
	end
	house, houseTick = nil, now
	for _, interior in ipairs(getElementsByType("interior")) do
		local status = getElementData(interior, "status")
		local isFirst = getElementData(interior, "dbid") == HOUSE_ID
		if status and (isFirst or status.type == REAL_ROOMS and not house) then
			for _, name in ipairs({ "entrance", "exit" }) do
				local point = getElementData(interior, name)
				if point and point.dim == 0 and point.int == 0 and Mansion.isOnPlot(point.x, point.y, point.z) then
					house = interior
				end
			end
			if isFirst and house == interior then
				break
			end
		end
	end
	return house
end

function Mansion.isOwner(player)
	local property = Mansion.getHouse()
	local owner = property and getElementData(property, "status").owner
	return owner ~= nil and owner > 0 and owner == getElementData(player, "dbid")
end

-- Returns if somebody is the owner or has a key. Who works as an admin can use everything too, isAdmin says that then
function Mansion.hasAccess(player)
	local property = Mansion.getHouse()
	if property then
		if Mansion.isOwner(player) or exports.global:hasItem(player, 4, getElementData(property, "dbid")) then
			return true
		end
	end
	if getElementData(player, "duty_admin") == 1 then
		return true, true
	end
	return false
end
