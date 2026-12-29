--[[
	The inside of City Hall: number 175 of the interiors in official-interiors, so any property can have it.

	The rooms are there in every property with this interior. The doors that move, the people at the counters and the judge's
	gavel are only in the City Hall itself: the government property with this interior (see s_cityhall.lua).

	Positions are measured from ORIGIN: x into the building, y to the left, z up from the ground floor.
]]

CityHall = {}

CityHall.GOVERNMENT, CityHall.COURT = 3, 50 -- factions
CityHall.INTERIOR_ID = 175
CityHall.INTERIOR = 3
CityHall.ORIGIN = { 1480, -1790, 700 }
CityHall.ENTRY = { 1.4, 0, 1, 270 } -- also in official-interiors
CityHall.STREET = { 1481.58, -1768.63, 18.8, 0 } -- in front of the building
CityHall.UPSTAIRS = 5.6

-- x, y, z: the middle of the opening. side: where the room is, axis: which way the wall is crossed
CityHall.DOORS = {
	court = { text = "Courtroom", x = 5.2, y = 11.2, z = 1, axis = "y", side = 1, isPublic = true },
	press = { text = "Press room", x = 4, y = -11.2, z = 1, axis = "y", side = -1, isPublic = true },
	council = { text = "Council chamber", x = 12, y = 11.2, z = 6.6, axis = "y", side = 1 },
	office = { text = "Offices", x = 12, y = -11.2, z = 6.6, axis = "y", side = -1 },
	secretary = { text = "Secretary of the mayor", x = 30.2, y = 0, z = 6.6, axis = "x", side = 1, isPublic = true },
	mayor = { text = "Office of the mayor", x = 35.6, y = 0, z = 6.6, axis = "x", side = 1 },
}

CityHall.JUDGE = { 20.6, 18.7, 1.7 } -- where the gavel is
CityHall.GAVEL_REACH = 1.9

function CityHall.toWorld(x, y, z)
	return CityHall.ORIGIN[1] + x, CityHall.ORIGIN[2] + y, CityHall.ORIGIN[3] + z
end

function CityHall.toLocal(x, y, z)
	return x - CityHall.ORIGIN[1], y - CityHall.ORIGIN[2], z - CityHall.ORIGIN[3]
end

-- Whether the player is in these rooms, in whichever property. Also true for somebody who fell through the floor.
function CityHall.isInside(player)
	if getElementInterior(player) ~= CityHall.INTERIOR then
		return false
	end
	local x, y, z = CityHall.toLocal(getElementPosition(player))
	return x > -30 and x < 80 and y > -55 and y < 55 and z > -200 and z < 40
end

-- The ID of the property, or nothing before /setupcityhall
function CityHall.getProperty()
	return tonumber(getElementData(resourceRoot, "cityhall:property"))
end

function CityHall.isInCityHall(player)
	return CityHall.isInside(player) and getElementDimension(player) == CityHall.getProperty()
end
