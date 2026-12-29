--[[
	The inside of the observatory: entrance hall with the ticket desk, star hall, telescope dome, museum and cafe.
	It's number 177 of the interiors in official-interiors, and /setupobservatory puts it behind the door (s_setup.lua).

	Positions are measured from ORIGIN: x to the east, y to the north, z up from the floor.
]]

Inside = {}

Inside.INTERIOR_ID = 177
Inside.INTERIOR = 3
Inside.ORIGIN = { -2100, -2200, 900 }
Inside.ENTRY = { 0, 1.5, 1, 0 } -- also in official-interiors
Inside.STREET = { 1123.7, -2037, 69.8, 270 } -- in front of the door of the building
local WEST, EAST, SOUTH, NORTH, DEPTH, HEIGHT = -45, 45, -15, 60, 800, 40

---- Tickets

Inside.TICKET_PRICE = 15
Inside.TICKET_ENDS = 6 -- a ticket is valid until this hour
Inside.SELLER = { name = "Stella Marsh", skin = 148, x = -6.6, y = 4.4, rotation = 270 }
Inside.DESK = { -4.3, 4.4, 1 }
Inside.GATE_Y = 8 -- behind this line one needs a ticket

---- Star hall

Inside.HALL = { 19, 12, 4.2 } -- the middle of the dome
Inside.HALL_ROOM = { 8, 30, 1, 23 }
Inside.CONSOLE = { 10.6, 9.1, 1 } -- starts the show
Inside.SHOW_TIME = 190 -- seconds
Inside.SHOW_PAUSE = 8 -- between two shows
Inside.SEATS = {} -- { x, y }, everybody looks to the east

for row = 0, 4 do
	for seat = 0, 3 do
		for side = -1, 1, 2 do
			table.insert(Inside.SEATS, { 13.6 + 1.9 * row, 12 + side * (1.75 + 1.15 * seat) })
		end
	end
end
Inside.SEAT_HEIGHT, Inside.SEAT_ROTATION = 1.02, 270

---- Telescope dome

Inside.SCOPE = { -19, 12, 3.8 } -- the point that the big telescope turns around
Inside.SCOPE_ROOM = { -30, -8, 1, 23 }
Inside.CONTROLS = { -19, 5, 1 } -- the desk where one looks through it

---- Cafe

Inside.COUNTER = { -6.5, 41, 1 }
Inside.COUNTER_REACH = 4
Inside.MENU = { -- the prices are also on the picture pictures/rooms/menu.jpg
	{ item = 83, name = "Coffee", price = 4, text = "Hot and strong, for a long night." },
	{ item = 15, name = "Water", price = 3, text = "Also found on Mars, but this one is fresh." },
	{ item = 9, name = "Softdrink", price = 3, text = "Ice cold Sprunk." },
	{ item = 101, name = "Juice", price = 3, text = "A small carton." },
	{ item = 8, name = "Sandwich", price = 8, text = "With cheese. Not from the Moon." },
	{ item = 13, name = "Donut", price = 4, text = "Round like a planet with a hole." },
	{ item = 14, name = "Cookie", price = 3, text = "With chocolate craters." },
}

Inside.SCALE = { 5.6, 33.4, 1.1 }

---- Places

function Inside.toWorld(x, y, z)
	return Inside.ORIGIN[1] + x, Inside.ORIGIN[2] + y, Inside.ORIGIN[3] + z
end

function Inside.toLocal(x, y, z)
	return x - Inside.ORIGIN[1], y - Inside.ORIGIN[2], z - Inside.ORIGIN[3]
end

-- In whichever property with this interior. Also somebody who fell through the floor
function Inside.isInside(player)
	if getElementInterior(player) ~= Inside.INTERIOR then
		return false
	end
	local x, y, z = Inside.toLocal(getElementPosition(player))
	return x > WEST and x < EAST and y > SOUTH and y < NORTH and z > -DEPTH and z < HEIGHT
end

function Inside.isNear(player, place, reach)
	local x, y, z = Inside.toLocal(getElementPosition(player))
	return Inside.isInside(player) and getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3]) <= reach
end

function Inside.isInRoom(player, room)
	local x, y = Inside.toLocal(getElementPosition(player))
	return Inside.isInside(player) and x > room[1] and x < room[2] and y > room[3] and y < room[4]
end

-- The ID of the property, or nothing before /setupobservatory
function Inside.getProperty()
	return tonumber(getElementData(resourceRoot, "observatory:property")) or nil
end

-- The big telescope is one more in the list. Only it can show what is faint, if there is a way to get to it
local x, y, z = Inside.toWorld(unpack(Inside.CONTROLS))
table.insert(Observatory.TELESCOPES, { x, y, z, 0, isBig = true })
Observatory.BIG_TELESCOPE = #Observatory.TELESCOPES

function Observatory.hasDome()
	return Inside.getProperty() ~= nil
end
