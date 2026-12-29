--[[
	The 14 stores of the Verona Mall. They are rooms of the building itself, so they have no interior ID. This file knows
	where they are, and other resources ask it with getMallStore() which store something is in.

	x, y: the left corner of the front, seen from outside. angle: the direction of the front, from left to right.
	door: metres from that corner to the middle of the door.
	The stores with a boutique always belong to the mall. The others can be sold to players.
]]

Mall = {
	KEY_OFFSET = 900000, -- the key of store 3 has the value 900003, so it never opens a house or a business
	NAME_LENGTH = 28,
	NOTE_LENGTH = 100,
	MAX_PRICE = 100000000,
}

Mall.STORES = {
	{ x = 1120.292, y = -1524.647, angle = 159.8, width = 11.43, depth = 12.27, door = 8.8, floor = 14.796, ceiling = 19.06, boutique = "Prada", picture = "prada" },
	{ x = 1146.85, y = -1520.905, angle = 200.2, width = 11.434, depth = 12.049, door = 2.71, floor = 14.796, ceiling = 19.04, boutique = "Kate Spade", picture = "kate-spade" },
	{ x = 1100.02, y = -1509.733, angle = 111.3, width = 11.431, depth = 12.363, door = 2.68, floor = 14.796, ceiling = 19.04 },
	{ x = 1095.424, y = -1481.634, angle = 72.5, width = 17.433, depth = 9.392, door = 8.66, floor = 14.796, ceiling = 19.03 },
	{ x = 1101.72, y = -1460.47, angle = 90, width = 11.42, depth = 24.71, door = 2.5, floor = 14.796, ceiling = 19.04 },
	{ x = 1101.76, y = -1448.83, angle = 90, width = 17.43, depth = 9.39, door = 8.66, floor = 14.796, ceiling = 19.05 },
	{ x = 1155.38, y = -1431.33, angle = 270, width = 17.5, depth = 27.88, door = 8.88, floor = 14.796, ceiling = 19.05, boutique = "Premium Cars", picture = "premium-cars", defaultPicture = "mall/files/premium-cars.png" },
	{ x = 1155.33, y = -1449.05, angle = 270, width = 11.42, depth = 12.46, door = 8.96, floor = 14.796, ceiling = 19.06 },
	{ x = 1156.23, y = -1465, angle = 287.6, width = 17.508, depth = 9.524, door = 8.85, floor = 14.796, ceiling = 19.03 },
	{ x = 1161.073, y = -1498.783, angle = 248.7, width = 11.435, depth = 12.363, door = 8.85, floor = 14.796, ceiling = 19.06, boutique = "YSL", picture = "ysl" },
	{ x = 1103.826, y = -1529.763, angle = 131.3, width = 20.445, depth = 16.846, door = 10.47, floor = 21.745, ceiling = 26, isUpstairs = true, boutique = "Louis Vuitton", picture = "louis-vuitton" },
	{ x = 1165.669, y = -1514.37, angle = 228.7, width = 20.445, depth = 16.784, door = 10.03, floor = 21.745, ceiling = 26, isUpstairs = true, boutique = "Gucci", picture = "gucci" },
	{ x = 1163.07, y = -1424.51, angle = 270, width = 20.43, depth = 16.76, door = 10.46, floor = 21.745, ceiling = 25.99, isUpstairs = true, boutique = "Chanel", picture = "chanel" },
	{ x = 1094.33, y = -1461.68, angle = 90, width = 20.43, depth = 16.76, door = 10.44, floor = 21.745, ceiling = 25.99, isUpstairs = true, boutique = "Hermès", picture = "hermes" },
}

-- The colors a store can choose for its sign: background, letters
Mall.SIGNS = {
	{ "Black and white", { 18, 18, 20 }, { 245, 245, 245 } },
	{ "White and black", { 238, 236, 230 }, { 20, 20, 22 } },
	{ "Black and gold", { 18, 18, 20 }, { 226, 186, 98 } },
	{ "Red and white", { 176, 26, 32 }, { 250, 250, 250 } },
	{ "Blue and white", { 24, 74, 160 }, { 250, 250, 250 } },
	{ "Green and white", { 22, 110, 66 }, { 250, 250, 250 } },
	{ "Orange and black", { 240, 138, 30 }, { 20, 20, 22 } },
	{ "Pink and white", { 214, 74, 130 }, { 250, 250, 250 } },
}

Mall.AREA = { 1070, -1562, 10, 1190, -1405, 36 } -- x, y, z from and to
Mall.ADVERTS = 12 -- pictures for the screens, and as many for the posters

local MARGIN = 0.4 -- metres around a room that still belong to it

for number, store in ipairs(Mall.STORES) do
	local angle = math.rad(store.angle)
	store.number = number
	store.alongX, store.alongY = math.cos(angle), math.sin(angle)
	store.outX, store.outY = store.alongY, -store.alongX
end

-- Turns metres from the left corner (along the front, out of the store, above its floor) into a position.
function Mall.getPosition(store, along, out, height)
	return store.x + store.alongX * along + store.outX * out, store.y + store.alongY * along + store.outY * out, store.floor + (height or 0)
end

-- Returns the number of the store at this position, or nothing.
function Mall.getStoreAt(x, y, z, margin)
	margin = margin or MARGIN
	for number, store in ipairs(Mall.STORES) do
		local dx, dy = x - store.x, y - store.y
		local along = dx * store.alongX + dy * store.alongY
		local inside = -(dx * store.outX + dy * store.outY)
		if along > -margin and along < store.width + margin and inside > -margin and inside < store.depth + margin
			and z > store.floor - 0.5 and z < store.ceiling + 0.5 then
			return number
		end
	end
end

-- How many metres a position is outside the mall, 0 = in it.
function Mall.getDistance(x, y, z)
	local area = Mall.AREA
	local dx, dy = math.max(area[1] - x, 0, x - area[4]), math.max(area[2] - y, 0, y - area[5])
	return math.sqrt(dx * dx + dy * dy + math.max(area[3] - z, 0, z - area[6]) ^ 2)
end

-- The names a picture in the folder can have: the logo of each store, and the adverts.
function Mall.getPictureName(number)
	return Mall.STORES[number].picture or ("store-" .. number)
end

function Mall.getPictureNames()
	local names = {}
	for number in ipairs(Mall.STORES) do
		table.insert(names, Mall.getPictureName(number))
	end
	for index = 1, Mall.ADVERTS do
		table.insert(names, "screen-" .. index)
		table.insert(names, "poster-" .. index)
	end
	return names
end

function Mall.getElement(number)
	return getElementByID("mallstore" .. tostring(number)) or nil
end

function Mall.getDefaultName(number)
	return Mall.STORES[number].boutique or ("Store " .. number)
end

function Mall.getName(number)
	local element = Mall.getElement(number)
	return element and getElementData(element, "name") or Mall.getDefaultName(number)
end

function Mall.getKey(number)
	return Mall.KEY_OFFSET + number
end

function Mall.getFaction()
	return tonumber(getElementData(resourceRoot, "mall:faction")) or 0
end

-- Those who run the mall: the leaders of its faction, everyone in it who may manage interiors, and the senior staff.
function Mall.isManager(player)
	if exports.integration:isPlayerSeniorAdmin(player) or exports.integration:isPlayerScripter(player) then
		return true
	end
	local faction = Mall.getFaction()
	if faction == 0 then
		return false
	end
	local isMember, _, isLeader = exports.factions:isPlayerInFaction(player, faction)
	return isMember and (isLeader or exports.factions:hasMemberPermissionTo(player, faction, "manage_interiors")) or false
end

-- Exported. Returns the store of the mall this element is in. It counts as a property like an interior: it has the same
-- "status". A store nobody owns is only returned with isFreeOneFine.
function getMallStore(element, isFreeOneFine)
	if not isElement(element) or getElementDimension(element) ~= 0 or getElementInterior(element) ~= 0 then
		return false
	end
	local number = Mall.getStoreAt(getElementPosition(element))
	local store = number and Mall.getElement(number)
	local status = store and getElementData(store, "status")
	if status and (isFreeOneFine or status.owner > 0 or status.faction > 0) then
		return store
	end
	return false
end
