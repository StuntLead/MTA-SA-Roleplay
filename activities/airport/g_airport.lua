--[[
	The VIP airport north of Richman: where everything is, what it costs, and small helpers for both sides.

	The models and their places are in g_airport_data.lua. The airport has its own system of places: u runs along the runway
	(east is more), v across it (north is more), and z is the same as in the game. VipAirport.toWorld() and toLocal() convert.
	The guests come from the road in the south, the aircraft stand on the "airside" between the terminal and the runway.
]]

local ORIGIN_X, ORIGIN_Y, ANGLE = 256, -795, 17
local COS, SIN = math.cos(math.rad(ANGLE)), math.sin(math.rad(ANGLE))
local GROUND, FLOOR, CAB = 26, 26.12, 52

VipAirport.ANGLE, VipAirport.GROUND, VipAirport.FLOOR = ANGLE, GROUND, FLOOR
VipAirport.NAME = "Los Santos VIP Airport"
VipAirport.CARD_ITEM = 281
VipAirport.POLICE, VipAirport.PILOTS = 1, 47 -- factions

VipAirport.WEEK, VipAirport.MAX_WEEKS = 7 * 86400, 4 -- how far ahead one can pay
VipAirport.MEMBER_PRICE, VipAirport.HANGAR_PRICE = 50000, 75000 -- for a week
VipAirport.MEMBER_DISCOUNT = 0.05
VipAirport.VALET_PRICE = 100 -- for guests
VipAirport.DRINK_PRICE = 25 -- for guests
VipAirport.FUEL_PRICE = 3 -- for a litre
VipAirport.REPAIR_SHARE, VipAirport.MIN_REPAIR, VipAirport.USUAL_VALUE = 0.02, 500, 1000000 -- of the price when new

---- Places

function VipAirport.toWorld(u, v)
	return ORIGIN_X + u * COS - v * SIN, ORIGIN_Y + u * SIN + v * COS
end

function VipAirport.toLocal(x, y)
	x, y = x - ORIGIN_X, y - ORIGIN_Y
	return x * COS + y * SIN, y * COS - x * SIN
end

function VipAirport.isInWorld(element)
	return getElementInterior(element) == 0 and getElementDimension(element) == 0
end

-- Returns u, v, z of an element
function VipAirport.getPlace(element)
	local x, y, z = getElementPosition(element)
	local u, v = VipAirport.toLocal(x, y)
	return u, v, z
end

local function isInBox(box, u, v)
	return u >= box[1] and u <= box[2] and v >= box[3] and v <= box[4]
end
VipAirport.isInBox = isInBox

VipAirport.RUNWAY = { -282, 278, -9, 21 }
VipAirport.TERMINAL = { -58, -4, -108, -82 }
VipAirport.SHOWROOM = { -92, -58, -108, -76 }
VipAirport.FUEL_STAND = { 76, 100, -74, -50 }
VipAirport.WORKSHOP = { 107, 131, -81, -55 }
VipAirport.LAYBY = { -47, -19, -120, -113.5 }
VipAirport.DELIVERY = { u = -75, v = -62 } -- the stand for new aircraft
VipAirport.VIP_STANDS = { { u = -44, v = -62 }, { u = -16, v = -62 } }
VipAirport.STAND_SIZE = 12 -- from the middle to the edge

-- On the ground of the airport: the runway, the taxiways, the stands and the buildings
function VipAirport.isOnField(u, v)
	return u > -300 and u < 300 and v > -13 and v < 33 or u > -248 and u < 136 and v > -112 and v <= -13
end

-- On the plot, with the road and the parking places
function VipAirport.isOnPlot(u, v, z)
	return z > GROUND - 3 and z < CAB + 8 and (VipAirport.isOnField(u, v) or u > -147 and u < -10 and v > -129 and v < -76)
end

function VipAirport.isInTower(u, v, z)
	return z > CAB - 1 and z < CAB + 5 and getDistanceBetweenPoints2D(u, v, 7, -101) < 8
end

---- Doors: inside is the side of the line where the room is

local INSIDE = { front = 1, show = 1, apron = -1, tower = -1, pass = 1, exit = 1 }
for _, door in ipairs(VipAirport.DOORS) do
	door.inside = INSIDE[door.name]
	VipAirport.DOORS[door.name] = door
end
VipAirport.LEAF = 2.2
VipAirport.GATE = { u = -96, v = -77.75, slide = -7.7 }

-- Returns how far a place is behind the line of a door (more is north or east) and how far next to the opening
function VipAirport.getAtDoor(door, u, v)
	local across, along = v - door.line, u
	if door.axis == "v" then
		across, along = u - door.line, v
	end
	return across, math.max(door.from - along, along - door.to, 0)
end

VipAirport.HANGARS = {}
for number = 1, 6 do
	local u = -232 + (number - 1) * 24
	-- the door turns around its top edge, the panel is where people open it
	VipAirport.HANGARS[number] = { u = u, v = -59, door = { u, -48.15, GROUND + 7.2 }, panel = { u + 11.6, -47.3, GROUND + 1 }, inner = { u + 10.8, -49, GROUND + 1 } }
end

-- The hangar whose floor or door is at a place, or nothing. reach: how far in front of the door still counts
function VipAirport.getHangarAt(u, v, reach)
	if v < -70.5 or v > -48 + (reach or 0) then
		return nil
	end
	local number = math.floor((u + 244) / 24) + 1
	return VipAirport.HANGARS[number] and number or nil
end

VipAirport.LIFT = { bottom = { 7, -96.9, GROUND + 1.1 }, top = { 7, -101.5, CAB + 1 } }

---- People. They only stand where they have something to do

VipAirport.PEOPLE = {
	-- name, skin, u, v, z, rotation
	clerk = { "Olivia Sterling", 141, -28, -100.75, FLOOR + 1, 180 },
	guard = { "Marcus Webb", 71, -40.6, -94.2, FLOOR + 1, 200 },
	barman = { "Leon Castillo", 171, -14, -91.4, FLOOR + 1, 0 },
	seller = { "Grace Whitmore", 150, -60.1, -92.4, FLOOR + 1, 90 },
	valet = { "Danny Cole", 189, -38.4, -112.7, GROUND + 1, 180 },
	tower = { "Howard Pike", 153, 5.3, -98.8, CAB + 1, 0 },
	mechanic = { "Rosa Delgado", 50, 128.5, -67.5, GROUND + 1, 90 },
}

function VipAirport.getPerson(name)
	local person = VipAirport.PEOPLE[name]
	return person[3], person[4], person[5]
end

---- What the showroom sells. height: how high the middle of it is above the ground, ring: where one stands on display

VipAirport.AIRCRAFT = {
	{ model = 593, name = "Dodo", price = 400000, seats = 2, height = 1.6, text = "Small, cheap and friendly. The right one to learn flying." },
	{ model = 512, name = "Cropduster", price = 450000, seats = 1, height = 1.6, text = "A strong workhorse that lands on every field." },
	{ model = 513, name = "Stuntplane", price = 850000, seats = 1, height = 1.8, text = "Loops and rolls. Nothing else turns this fast." },
	{ model = 469, name = "Sparrow", price = 1200000, seats = 2, height = 1.0, text = "A light helicopter with a view to all sides." },
	{ model = 511, name = "Beagle", price = 2400000, seats = 2, height = 2.5, text = "Two engines and a lot of room for luggage." },
	{ model = 487, name = "Maverick", price = 3200000, seats = 4, height = 1.2, text = "From roof to roof in minutes. The classic of the city." },
	{ model = 563, name = "Raindance", price = 6500000, seats = 2, height = 1.8, text = "A heavy helicopter for every weather." },
	{ model = 519, name = "Shamal", price = 12000000, seats = 1, height = 2.1, text = "The private jet, with a cabin for your guests. Welcome to the top." },
}
for _, aircraft in ipairs(VipAirport.AIRCRAFT) do
	VipAirport.AIRCRAFT[aircraft.model] = aircraft
end

VipAirport.DISPLAYS = { -- model, u, v, rotation, colors
	{ 519, -75, -87.3, 35, 2, 12 }, { 487, -84.3, -101.3, 330, 1, 12 }, { 513, -65.3, -101.3, 25, 6, 2 },
}

VipAirport.COLORS = {
	{ 14, 14, 16 }, { 245, 245, 245 }, { 92, 96, 104 }, { 184, 188, 194 }, { 120, 16, 28 }, { 214, 32, 38 }, { 238, 116, 30 }, { 248, 202, 40 },
	{ 40, 122, 62 }, { 34, 156, 168 }, { 24, 62, 150 }, { 196, 160, 92 },
}

function VipAirport.isAircraft(vehicle)
	local kind = getVehicleType(vehicle)
	return kind == "Plane" or kind == "Helicopter"
end

function VipAirport.getAircraftName(vehicle)
	local model = getElementModel(vehicle)
	local aircraft = VipAirport.AIRCRAFT[model]
	return aircraft and aircraft.name or getVehicleNameFromModel(model) or "Aircraft"
end

function VipAirport.getCallsign(vehicle)
	local sign = getElementData(vehicle, "aircallsign") or getElementData(vehicle, "plate") or getVehiclePlateText(vehicle)
	sign = tostring(sign or ""):gsub("#%x%x%x%x%x%x", ""):sub(1, 14)
	return sign ~= "" and sign or "UNKNOWN"
end

function VipAirport.getPriceFor(aircraft, isMember)
	return isMember and math.floor(aircraft.price * (1 - VipAirport.MEMBER_DISCOUNT)) or aircraft.price
end

-- What the workshop takes for a vehicle, as damaged as it is now
function VipAirport.getRepairPrice(vehicle)
	local aircraft = VipAirport.AIRCRAFT[getElementModel(vehicle)]
	local damage = math.max(0, 1 - getElementHealth(vehicle) / 1000)
	return math.max(VipAirport.MIN_REPAIR, math.floor((aircraft and aircraft.price or VipAirport.USUAL_VALUE) * VipAirport.REPAIR_SHARE * damage))
end

function VipAirport.formatMoney(amount)
	return "$" .. exports.global:formatMoney(amount)
end

-- "3 days", "5 hours": until a time
function VipAirport.formatRest(ends, now)
	local rest = math.max(0, ends - now)
	if rest >= 2 * 86400 then
		return math.floor(rest / 86400) .. " days"
	elseif rest >= 2 * 3600 then
		return math.floor(rest / 3600) .. " hours"
	end
	return math.max(1, math.floor(rest / 60)) .. " minutes"
end

---- Seats: { u, v, z, rotation, text }. Furniture looks to where its rotation + 180 points

local SEAT_HEIGHT, STOOL_HEIGHT = 1, 1.36
VipAirport.SEATS = {}

local function addSeat(u, v, floor, rotation, height, text)
	table.insert(VipAirport.SEATS, { u = u, v = v, z = floor + height, rotation = (rotation + 180) % 360, text = text or "Take a seat" })
end

for _, sofa in ipairs({ -- u, v, floor, rotation, places
	{ -43, -101.7, FLOOR, 90, 3 }, { -22.9, -101.6, FLOOR, 270, 3 }, { -54.4, -88.8, FLOOR, 180, 3 }, { -49.4, -88.8, FLOOR, 180, 3 }, { -42.6, -88.8, FLOOR, 180, 3 },
	{ -51, -106.6, FLOOR, 180, 4 }, { -59.3, -81.4, FLOOR, 270, 3 }, { -241, -69.25, GROUND, 180, 3 }, { -217, -69.25, GROUND, 180, 3 }, { -193, -69.25, GROUND, 180, 3 },
	{ -169, -69.25, GROUND, 180, 3 }, { -145, -69.25, GROUND, 180, 3 }, { -121, -69.25, GROUND, 180, 3 },
}) do
	local u, v, floor, rotation, count = unpack(sofa)
	local angle = math.rad(rotation)
	for index = 1, count do
		local along = (index - (count + 1) / 2) * 0.9
		addSeat(u + along * math.cos(angle), v + along * math.sin(angle), floor, rotation, SEAT_HEIGHT)
	end
end
for _, seat in ipairs({
	{ -56.6, -86.2, 90 }, { -51.9, -85.2, 0 }, { -47.2, -86.2, 270 }, { -45, -85.2, 0 }, { -40.2, -85.2, 0 }, { -37.4, -88.6, 180 }, { -37.4, -86, 0 }, { -6.6, -87.6, 270 },
	{ -6.6, -85.9, 270 }, { -11.4, -84, 0 }, { -16, -84, 0 }, { -54.6, -97.1, 90 }, { -46.6, -97.1, 270 },
}) do
	addSeat(seat[1], seat[2], FLOOR, seat[3], SEAT_HEIGHT)
end
for index = 0, 4 do
	addSeat(-53.2 + index * 1.3, -98.5, FLOOR, 180, SEAT_HEIGHT)
	addSeat(-53.2 + index * 1.3, -95.7, FLOOR, 0, SEAT_HEIGHT)
end
for row = 0, 3 do
	for index = 0, 6 do
		addSeat(-12.2 - row * 1.35, -103.9 + index * 1.35, FLOOR, 90, SEAT_HEIGHT)
	end
end
VipAirport.FIRST_STOOL = #VipAirport.SEATS + 1
for index = 0, 7 do
	addSeat(-19 + index * 1.4, -88.95, FLOOR, 0, STOOL_HEIGHT)
end
VipAirport.LAST_STOOL = #VipAirport.SEATS
for _, index in ipairs({ 0, 2, 4 }) do
	addSeat(7 + (index - 2) * 1.7, -98 - math.abs(index - 2) * 0.35, CAB, 180, SEAT_HEIGHT)
end
addSeat(-23.2, -87.15, FLOOR, 180, SEAT_HEIGHT + 0.04, "Play the piano")
VipAirport.PIANO = #VipAirport.SEATS
VipAirport.PIANO_PLACE = { -23.2, -85.3, FLOOR + 1 }

VipAirport.BAR = { -7.6, -89.3, FLOOR + 1 }
VipAirport.BUFFET = { -51.5, -91.2, FLOOR + 1 }
VipAirport.PODIUM = { -6.6, -100.7, FLOOR + 1.34 }
VipAirport.PRESS_ROOM = { -21.9, -4.3, -107.8, -93.1 }
VipAirport.RADARS = { { 7, -98.2, CAB + 1 }, { 9.2, -98.6, CAB + 1 }, { 4.2, -99.4, CAB + 1 } }

---- The wind: the wind sock, the tower and the flight board all use the same. Returns from where it blows (0 is north, 90 east) and knots

function VipAirport.getWind(now)
	local day = now / 86400
	local direction = (math.sin(day * 5.3) * 140 + math.sin(day * 17.9) * 60 + 250) % 360
	local speed = 5 + math.sin(day * 23.1) * 3.5 + math.sin(day * 61) * 1.5
	return math.floor(direction / 10 + 0.5) * 10 % 360, math.max(1, math.floor(speed + 0.5))
end

-- The end where one should land, against the wind: "07" comes from the west, "25" from the east
function VipAirport.getLandingEnd(now)
	local direction = VipAirport.getWind(now)
	local difference = math.abs((direction - (90 - ANGLE) + 180) % 360 - 180)
	return difference <= 90 and "07" or "25"
end
