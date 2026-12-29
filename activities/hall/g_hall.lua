--[[
	Strike & Cue: the hall for pool and bowling. The room is a model of our own, high above the city in its own dimension. The
	furniture and the pool tables are a map ("Strike & Cue"), so they can be changed with /mapeditor.
]]

Hall = {}

Hall.NAME = "Strike & Cue"
Hall.GOVERNMENT = 3 -- the money goes to this faction
Hall.INTERIOR, Hall.DIMENSION = 3, 19100
Hall.X, Hall.Y, Hall.Z = 1500, -1700, 700 -- the front left corner of the floor, the room goes to the north
Hall.WIDTH, Hall.DEPTH, Hall.HEIGHT = 30, 34, 4.6
Hall.DOOR = { 1515, -1698.8, 701, 0 } -- x, y, z, rotation of somebody who comes in

Hall.POOL_PRICE = 20 -- for each game

Hall.PEOPLE = {
	desk = { name = "Rosie Tanner", skin = 211, x = 1510.2, y = -1697.3, z = 701, rotation = 270, reach = 2.6 },
	bar = { name = "Vince Calloway", skin = 189, x = 1524.9, y = -1670.6, z = 701, rotation = 180, reach = 3.4 },
}

-- The tables in the map, in the order of their numbers. Tables that a scripter adds have no number.
Hall.TABLES = {
	{ 1519.9, -1689.2 }, { 1525.2, -1689.2 }, { 1519.9, -1683.8 }, { 1525.2, -1683.8 }, { 1519.9, -1678.4 }, { 1525.2, -1678.4 },
}

Hall.MENU = {
	-- the same prices are on the board behind the bar (the picture hl_menu in hall.txd)
	{ name = "Beer", item = 58, price = 12, isAlcohol = true },
	{ name = "Whiskey", item = 63, price = 18, isAlcohol = true },
	{ name = "Vodka", item = 62, price = 28, isAlcohol = true },
	{ name = "Sprunk", item = 9, price = 5 },
	{ name = "Water", item = 15, price = 4 },
	{ name = "Burger", item = 12, price = 9 },
	{ name = "Hotdog", item = 1, price = 7 },
	{ name = "Taco", item = 11, price = 8 },
	{ name = "Donut", item = 13, price = 4 },
}
Hall.DRINKING_AGE = 21

function Hall.isInside(element)
	if getElementInterior(element) ~= Hall.INTERIOR or getElementDimension(element) ~= Hall.DIMENSION then
		return false
	end
	local x, y, z = getElementPosition(element)
	return x >= Hall.X and x <= Hall.X + Hall.WIDTH and y >= Hall.Y and y <= Hall.Y + Hall.DEPTH and z >= Hall.Z - 1 and z <= Hall.Z + Hall.HEIGHT
end
