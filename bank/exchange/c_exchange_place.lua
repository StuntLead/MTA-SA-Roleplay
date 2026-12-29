--[[
	The building near Pershing Square: the front with the golden bull, the hall, the people, the door to the VIP floor, the bell,
	and what the E key does. The models are made for this place, they replace the plain office block that stood there.
]]

local FOLDER, TEXTURES = "exchange/models/", "exchange.txd"
local BLIP = 52
local OLD_BUILDING = { 4005, 4054, 1402.5, -1682.02, 25.55 } -- the second model is the one for far away
local FRONT = { { "sx_front", 1410, -1680.3, 24.55 }, { "sx_plaza", 1416, -1680.3, 14.55 } }
local ROOMS = { { "sx_hall", 20, 0, 6 }, { "sx_side", 20, 15, 4 }, { "sx_panes", 20, 5, 5, true } } -- the last one is glass
local STREET_THINGS = { -- model, x, y, z, rotation: flowers and trees, benches, and the flags
	{ 870, 1418, -1669.3, 13.05, 0 },
	{ 869, 1418, -1666.4, 13.05, 0 },
	{ 870, 1418, -1660.9, 13.05, 0 },
	{ 738, 1418, -1658.9, 12.97, 0 },
	{ 869, 1418, -1657.1, 13.05, 0 },
	{ 1256, 1418.2, -1663.3, 13.25, 0 },
	{ 870, 1418, -1691.3, 13.05, 0 },
	{ 869, 1418, -1694.2, 13.05, 0 },
	{ 870, 1418, -1699.7, 13.05, 0 },
	{ 738, 1418, -1701.7, 12.97, 0 },
	{ 869, 1418, -1703.5, 13.05, 0 },
	{ 1256, 1418.2, -1697.3, 13.25, 0 },
	{ 7090, 1412.5, -1691, 24.5, 0 },
	{ 7090, 1412.5, -1669.6, 24.5, 0 },
}
local PLANT, PLANTS = 2811, { { 0.8, 10.7, 0 }, { 0.8, -10.7, 0 }, { 0.8, 17.8, 0 }, { 37.2, 17.8, 0 }, { 0.8, 12.6, 5.2 }, { 6.3, 17.8, 5.2 }, { 8.2, 17.8, 5.2 }, { 18.4, 17.8, 5.2 } }
local LEAVES = { { 7.1, 14.1, 90, 12 }, { 7.1, 16.1, -90, -12 } } -- of the VIP door: x, y, rotation when closed and when open
local DOOR_HEIGHT, DOOR_TIME = 5.2, 700
local SWING_TIME = 7000
local CONFETTI, CONFETTI_TIME, CONFETTI_AREA = 170, 9000, { 8, 34, -9.5, 9.5, 11.6 }
local CONFETTI_COLORS = { tocolor(240, 196, 90), tocolor(250, 236, 200), tocolor(70, 190, 220), tocolor(62, 207, 142) }

local floor, bell
local leaves, progress = {}, 0
local ringing -- the tick of the start
local confetti = {}

local function placeInside(model, x, y, z, rotation)
	x, y, z = Exchange.toWorld(x, y, z)
	return Bank.placeObject(model, x, y, z, rotation, Exchange.INTERIOR, Exchange.DIMENSION)
end

local function getModel(name, hasGlass)
	return Bank.getModel(name, hasGlass, FOLDER, TEXTURES)
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	local model, far, x, y, z = unpack(OLD_BUILDING)
	removeWorldModel(model, 5, x, y, z)
	removeWorldModel(far, 5, x, y, z)
	for _, part in ipairs(FRONT) do
		Bank.placeObject(getModel(part[1]), part[2], part[3], part[4])
	end
	for _, thing in ipairs(STREET_THINGS) do
		Bank.placeObject(unpack(thing))
	end
	createBlip(Exchange.STREET[1], Exchange.STREET[2], Exchange.STREET[3], BLIP, 2, 255, 255, 255, 255, 0, 500)

	for _, room in ipairs(ROOMS) do
		local object = placeInside(getModel(room[1], room[5]), room[2], room[3], room[4])
		floor = floor or object
	end
	for _, plant in ipairs(PLANTS) do
		placeInside(PLANT, plant[1], plant[2], plant[3])
	end
	for index, leaf in ipairs(LEAVES) do
		leaves[index] = placeInside(getModel("sx_leaf"), leaf[1], leaf[2], DOOR_HEIGHT, leaf[3])
	end
	bell = placeInside(getModel("sx_bell"), Exchange.BELL[1], Exchange.BELL[2], Exchange.BELL[3])
	for _, person in ipairs(Exchange.PEDS) do
		local pedX, pedY, pedZ = Exchange.toWorld(person.x, person.y, person.z)
		Bank.placePed(person, pedX, pedY, pedZ, Exchange.INTERIOR, Exchange.DIMENSION)
	end
end)

addEvent("exchange:moved", true)
addEventHandler("exchange:moved", resourceRoot, function(isInside)
	Bank.arrive(isInside and floor)
end)

-- Who falls through the floor comes back to the street.
setTimer(function()
	if Exchange.isInside(localPlayer) and not isElementFrozen(localPlayer) then
		local _, _, z = getElementPosition(localPlayer)
		if z < Exchange.ORIGIN[3] - 5 then
			triggerServerEvent("exchange:enter", resourceRoot, false)
		end
	end
end, 2000, 0)

---- What moves: the VIP door, the bell and the confetti

addEvent("exchange:rung", true)
addEventHandler("exchange:rung", resourceRoot, function(name)
	ringing = getTickCount()
	Exchange.showBell(name)
	local sound = playSound3D("exchange/sounds/bell.wav", Exchange.toWorld(unpack(Exchange.BELL)))
	if sound then
		setElementInterior(sound, Exchange.INTERIOR)
		setElementDimension(sound, Exchange.DIMENSION)
		setSoundMinDistance(sound, 12)
		setSoundMaxDistance(sound, 90)
	end
	for number = 1, CONFETTI do
		local area = CONFETTI_AREA
		confetti[number] = {
			x = area[1] + math.random() * (area[2] - area[1]), y = area[3] + math.random() * (area[4] - area[3]), start = math.random() * 3500,
			speed = 1.6 + math.random(), phase = math.random() * 6, color = CONFETTI_COLORS[math.random(#CONFETTI_COLORS)],
		}
	end
end)

local function drawConfetti(time)
	for _, piece in ipairs(confetti) do
		local age = (time - piece.start) / 1000
		local height = CONFETTI_AREA[5] - age * piece.speed
		if age > 0 and height > 0.05 then
			local angle = piece.phase + age * 5
			local x, y, z = Exchange.toWorld(piece.x + math.sin(angle * 0.5) * 0.25, piece.y + math.cos(angle * 0.4) * 0.25, height)
			local dx, dy, dz = math.cos(angle) * 0.05, math.sin(angle) * 0.05, math.sin(angle * 1.7) * 0.04
			dxDrawLine3D(x - dx, y - dy, z - dz, x + dx, y + dy, z + dz, piece.color, 5)
		end
	end
end

addEventHandler("onClientPreRender", root, function(elapsed)
	if getElementDimension(localPlayer) ~= Exchange.DIMENSION then
		return
	end
	local target = getElementData(resourceRoot, "exchange:door") == true and 1 or 0
	if progress ~= target then
		local step = elapsed / DOOR_TIME
		progress = target == 1 and math.min(1, progress + step) or math.max(0, progress - step)
		local eased = progress * progress * (3 - 2 * progress)
		for index, leaf in ipairs(LEAVES) do
			if leaves[index] then
				setElementRotation(leaves[index], 0, 0, leaf[3] + (leaf[4] - leaf[3]) * eased)
			end
		end
	end
	if ringing then
		local time = getTickCount() - ringing
		if bell then
			setElementRotation(bell, 0, time < SWING_TIME and 34 * math.sin(time / 1000 * 2 * math.pi) * (1 - time / SWING_TIME) or 0, 0)
		end
		drawConfetti(time)
		if time > SWING_TIME + CONFETTI_TIME then
			ringing, confetti = nil, {}
		end
	end
end)

---- The E key

local function trade()
	triggerServerEvent("exchange:visit", resourceRoot)
end

local function getPlaces()
	local list = {}
	local function add(place, text, radius, action)
		local x, y, z = Exchange.toWorld(place[1], place[2], place[3])
		table.insert(list, { x, y, z, text = text, radius = radius, action = action })
	end
	add({ 0.3, 0, 1.3 }, "Leave the stock exchange", 1.9, function() triggerServerEvent("exchange:enter", resourceRoot, false) end)
	for _, desk in ipairs(Exchange.DESKS) do
		add(desk, desk[4], desk[5], trade)
	end
	add(Exchange.BELL_PLACE, "Ring the opening bell", 1.8, function() triggerServerEvent("exchange:ring", resourceRoot) end)
	add(Exchange.BAR, "Order a drink", 2.4, function() Bank.openBar("The bar of the traders", "Goldie pours. The market pays.", "exchange:drink") end)
	if getElementData(resourceRoot, "exchange:door") ~= true then
		add(Exchange.VIP_DOOR, "Open: VIP trader floor", 1.8, function() triggerServerEvent("exchange:openDoor", resourceRoot) end)
	end
	return list
end

local street = {
	{ Exchange.STREET[1] - 0.8, Exchange.STREET[2], Exchange.STREET[3] + 0.3, text = "Go into the stock exchange", radius = 2.4, action = function() triggerServerEvent("exchange:enter", resourceRoot, true) end },
	{ Exchange.BULL[1] + 1.2, Exchange.BULL[2] - 1.9, Exchange.BULL[3] + 0.4, text = "Touch the bull for luck", radius = 2, action = function() triggerServerEvent("exchange:touch", resourceRoot) end },
	{ Exchange.BULL[1] + 1.2, Exchange.BULL[2] + 1.9, Exchange.BULL[3] + 0.4, text = "Touch the bull for luck", radius = 2, action = function() triggerServerEvent("exchange:touch", resourceRoot) end },
}

Bank.addPrompts(function(x, y)
	if Exchange.isInside(localPlayer) then
		return getPlaces()
	elseif getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0 and getDistanceBetweenPoints2D(x, y, Exchange.BULL[1], Exchange.BULL[2]) <= 15 then
		return street
	end
end)
