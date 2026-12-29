--[[
	San Interglobal: the tower with its nine floors. /setupsan builds it (s_setup.lua).

	The floors are number 176 of the interiors in official-interiors. They stand in a row high above the city, GAP meters from
	each other, and a lift connects them. Positions on a floor are measured from its own origin.
]]

SanHouse = {}

SanHouse.FACTION = 20
SanHouse.INTERIOR_ID = 176
SanHouse.INTERIOR = 3
SanHouse.STREET = { 707.9, -1369.7, 13.7, 180 } -- in front of the glass lobby
SanHouse.ENTRY = { -18, -12.4, 1, 270 } -- on the first floor, also in official-interiors
SanHouse.VICTORIA = { -2.9, -11.25, 1, 90 } -- the same
SanHouse.SITE = { 717.5, -1357.5, 12.7 } -- the middle of the block

-- key: the names of the files and of the rooms in rooms.json. lift: where players step out of the lift
SanHouse.FLOORS = { -- lift: where players stand, one meter above the floor
	{ key = "lobby", name = "Lobby", lift = { -10.6, 13, 1.02 } },
	{ key = "tv", name = "TV studios", lift = { 19.5, 1.3, 1 } },
	{ key = "news", name = "Newsroom and radio", lift = { 19.5, 1.3, 1 } },
	{ key = "office", name = "Offices", lift = { 19.5, 1.3, 1 } },
	{ key = "board", name = "Directors", lift = { 19.5, 1.3, 1 } },
	{ key = "conf", name = "Conference Hall", lift = { 23, 1.3, 1 } },
	{ key = "ball", name = "Ballroom", lift = { 0, -37.4, 1 } },
	{ key = "vine", name = "Vinewood Ballroom", lift = { -22.2, -16.5, 2.12 } },
	{ key = "grand", name = "Grand Ballroom", lift = { -4, -28.2, 3.17 } },
}

SanHouse.OUTSIDE_LIFTS = {
	{ floor = "-1", name = "Basement parking", x = 742, y = -1345.9, z = 5.52 },
	{ floor = "10", name = "Studio roof, helipad 2", x = 706, y = -1350, z = 30.79 },
	{ floor = "11", name = "Tower roof, helipad 1", x = 677, y = -1360.2, z = 62.98 },
}

local FIRST, GAP = { -2100, -1350, 900 }, 600
local REACH_X, REACH_Y, DEPTH, HEIGHT = 120, 120, 850, 60

function SanHouse.getOrigin(floor)
	return FIRST[1] + (floor - 1) * GAP, FIRST[2], FIRST[3]
end

function SanHouse.toWorld(floor, x, y, z)
	local originX, originY, originZ = SanHouse.getOrigin(floor)
	return originX + x, originY + y, originZ + z
end

-- The number of the floor that the player is on, in whichever property, or nothing. Also for somebody who fell through it.
function SanHouse.getFloor(player)
	if getElementInterior(player) ~= SanHouse.INTERIOR then
		return nil
	end
	local x, y, z = getElementPosition(player)
	local floor = math.floor((x - FIRST[1]) / GAP + 0.5) + 1
	if not SanHouse.FLOORS[floor] then
		return nil
	end
	local originX, originY, originZ = SanHouse.getOrigin(floor)
	local isHere = math.abs(x - originX) < REACH_X and math.abs(y - originY) < REACH_Y and z > originZ - DEPTH and z < originZ + HEIGHT
	return isHere and floor or nil
end

-- The ID of the property, or nothing before /setupsan
function SanHouse.getProperty()
	return tonumber(getElementData(resourceRoot, "san:property"))
end
