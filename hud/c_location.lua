-- Where the player is, for the bar at the top left. Only for players who carry a Portable GPS.

local PORTABLE_GPS = 111
local UPDATE_TIME = 1000 -- milliseconds, because it is asked for in every frame
local FIRST_VEHICLE_WORLD = 20000 -- the inside of a vehicle is dimension 20000 + its ID
local MAX_DOORS = 5 -- a flat in a building in a building is 2

local location, updatedAt = nil, nil

local function getArea(x, y, z)
	local area = getZoneName(x, y, z)
	if area == "Unknown" then
		area = getZoneName(x, y, z, true)
	end
	return area ~= "Unknown" and area or "San Andreas"
end

local function getVehicle(id)
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		if tonumber(getElementData(vehicle, "dbid")) == id then
			return vehicle
		end
	end
end

-- Inside a property it is the area where its entrance is, so it goes out through one door after the other.
local function findLocation()
	local x, y, z = getElementPosition(localPlayer)
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	for _ = 1, MAX_DOORS do
		if dimension == 0 then
			return interior == 0 and getArea(x, y, z) or "No signal"
		elseif dimension > FIRST_VEHICLE_WORLD then
			local vehicle = getVehicle(dimension - FIRST_VEHICLE_WORLD)
			if not vehicle then
				return "No signal"
			end
			x, y, z = getElementPosition(vehicle)
			interior, dimension = getElementInterior(vehicle), getElementDimension(vehicle)
		else
			local property = getElementByID("int" .. dimension)
			local entrance = property and getElementData(property, "entrance")
			if not entrance then
				return "No signal"
			end
			x, y, z, interior, dimension = entrance.x, entrance.y, entrance.z, entrance.int, entrance.dim
		end
	end
	return "No signal"
end

-- Returns nothing without a GPS.
function getGPSLocation()
	local now = getTickCount()
	if not updatedAt or now - updatedAt >= UPDATE_TIME then
		updatedAt = now
		location = exports.global:hasItem(localPlayer, PORTABLE_GPS) and findLocation() or nil
	end
	return location
end
