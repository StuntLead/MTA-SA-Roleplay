-- The people who work in the hospital and in the fire station. Players talk to them with E, see c_hospital.lua and
-- c_station.lua. s_setup.lua creates them.

local PEOPLE = {
	-- name, skin, x, y, z, rotation
	{ "Rosie Jenkins", 141, 1155.6, -1373, 1011, 270, id = "receptionist", isInside = true },
	{ "Dr. Emily Hart", 76, 1144.1, -1379.35, 1011, 0, id = "doctor", isInside = true },
	{ "Marcus Webb", 70, 1156.6, -1363.7, 1011, 180, id = "pharmacist", isInside = true },
	{ "Jacob Greenaway", 277, 1234.5, -1255.95, 13.6, 180, id = "firefighter" },
}

local people = {}

-- Does nothing when they are there already.
function createPeople()
	if people[1] then
		return
	end
	for index, person in ipairs(PEOPLE) do
		local name, skin, x, y, z, rotation = unpack(person)
		local ped = createPed(skin, x, y, z, rotation)
		if ped then
			setElementInterior(ped, person.isInside and Hospital.INTERIOR or 0)
			setElementDimension(ped, person.isInside and Hospital.DIMENSION or 0)
			setElementFrozen(ped, true)
			setElementData(ped, "name", name)
			setElementData(ped, "talk", 0)
			setElementData(resourceRoot, "hospital:" .. person.id, ped)
			people[index] = ped
		end
	end
end
