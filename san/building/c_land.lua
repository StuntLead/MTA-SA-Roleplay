--[[
	The outside: the old studio goes away, and the tower, the studio building, the car park and the new ground take its place.
	The trees, lamps and other small things are the map "San Interglobal exterior" of the map editor.
]]

local REMOVED = { -- model, radius, x, y, z: the old studio with what stood on its roof and in its yard
	{ 6490, 3, 717.48, -1357.3, 20.3 }, { 6491, 3, 717.48, -1357.3, 20.3 }, { 6516, 3, 717.69, -1357.28, 18.05 },
	{ 1689, 2, 650.84, -1377.66, 21.76 }, { 1689, 2, 650.84, -1356.59, 21.76 }, { 1689, 2, 650.84, -1338.24, 21.76 },
	{ 1689, 2, 745.59, -1381.11, 25.88 }, { 1689, 2, 751.34, -1368.03, 25.88 },
	{ 1415, 2, 732.85, -1332.9, 12.69 }, { 1439, 2, 732.73, -1341.77, 12.63 },
}
local BUILDINGS = { -- model, model for far away, x, y, z, rotation
	{ 4113, 4116, 676.7, -1348.2, 22.7, 13.1 }, -- the tower
	{ 6874, 7149, 718.8, -1343.2, 12.7, 180 }, -- the studio building
	{ 4726, nil, 676.2, -1347, 60.65, 0 }, -- the helipad on the tower
	{ 10010, nil, 732, -1345.83, 4.95, 90 }, -- the car park under the ground
}
local GROUND_DISTANCE, GROUND_FAR = 290, 1300
local FAR_HIDDEN = 110 -- the far models would also show when the building is behind the player
local SCREENS = { -- like the pictures in rooms.json
	{ "news", "y", -1363.95, 676, 28, 25.7, 41.7, -1 },
	{ "news", "x", 741.75, -1344.5, 20, 17.9, 28.7, 1 },
}
local FLAGS = { x = 717, y = -1381.5, z = 21.6, gap = 2, count = 6 }
local FLAG_WIDTH, FLAG_HEIGHT, FLAG_PARTS = 1.75, 1.15, 8
local SHOW, HIDE, FLAG_DISTANCE = 420, 480, 140
local MORNING, EVENING, NIGHT_LIGHT = { 5.5, 7.5 }, { 19.5, 21.5 }, 0.42 -- hours between which the light changes
local PAINT_LIGHT = 0.7 -- the game makes everything brighter
local CHECK = 500

local isBuilt = false
local far = {} -- { object, x, y, z, distance }
local boxes, group

local function getLight()
	local hour, minute = getTime()
	hour = hour + minute / 60
	local part = 1
	if hour < MORNING[2] then
		part = math.max(0, (hour - MORNING[1]) / (MORNING[2] - MORNING[1]))
	elseif hour > EVENING[1] then
		part = math.max(0, (EVENING[2] - hour) / (EVENING[2] - EVENING[1]))
	end
	return NIGHT_LIGHT + (1 - NIGHT_LIGHT) * part
end

local function addFar(object, near, distance)
	if object and near then
		setElementCollisionsEnabled(object, false)
		setLowLODElement(near, object)
		local x, y, z = getElementPosition(object)
		table.insert(far, { object = object, x = x, y = y, z = z, distance = distance })
	end
end

local function build()
	if isBuilt or not SanHouse.getProperty() then
		return
	end
	isBuilt = true
	for _, old in ipairs(REMOVED) do
		removeWorldModel(unpack(old))
	end
	local x, y, z = unpack(SanHouse.SITE)
	local ground = SanModels.place(SanModels.getGround(GROUND_DISTANCE), x, y, z)
	addFar(SanModels.place(SanModels.getGround(GROUND_FAR), x, y, z, 0, nil, nil, true), ground, GROUND_DISTANCE - 40)
	for _, building in ipairs(BUILDINGS) do
		local model, farModel, buildingX, buildingY, buildingZ, rotation = unpack(building, 1, 6)
		local object = SanModels.place(model, buildingX, buildingY, buildingZ, rotation)
		if farModel then
			addFar(SanModels.place(farModel, buildingX, buildingY, buildingZ, rotation, nil, nil, true), object, FAR_HIDDEN)
		end
	end
	SanModels.placeShape("outside", x, y, z)
end

-- The letters, the glass lobby and the two big screens exist only while the player is near them
local function show()
	boxes = boxes or SanPaint.readList("building/outside.json")
	group = SanPaint.newGroup(0, 0, 0)
	SanPaint.addBoxes(group, boxes)
	for _, picture in ipairs(SCREENS) do
		SanScreens.add(group, picture)
	end
end

local function hide()
	SanScreens.stop(group)
	SanPaint.destroyGroup(group)
	group = nil
end

setTimer(function()
	if not isBuilt then
		return
	end
	local x, y, z = getCameraMatrix()
	for _, entry in ipairs(far) do
		setElementAlpha(entry.object, getDistanceBetweenPoints3D(x, y, z, entry.x, entry.y, entry.z) < entry.distance and 0 or 255)
	end
	local isOutside = getElementInterior(localPlayer) == 0 and getElementDimension(localPlayer) == 0
	local distance = getDistanceBetweenPoints2D(x, y, SanHouse.SITE[1], SanHouse.SITE[2])
	if group and (not isOutside or distance > HIDE) then
		hide()
	elseif not group and isOutside and distance < SHOW then
		show()
	end
	if group then
		SanPaint.setLight(getLight() * PAINT_LIGHT, unpack(SanHouse.SITE))
	end
end, CHECK, 0)

local function drawFlag(x, y, z, time, top, texture, color)
	local corners = {}
	for part = 0, FLAG_PARTS do
		local along = part / FLAG_PARTS
		local wave = math.sin(time * 4 - along * 6 + x) * 0.16 * along
		local fall = along * along * 0.08
		table.insert(corners, { x + along * FLAG_WIDTH, y + wave, z - fall, color, along, top })
		table.insert(corners, { x + along * FLAG_WIDTH, y + wave * 0.8, z - FLAG_HEIGHT - fall, color, along, top + 0.5 })
	end
	dxDrawMaterialPrimitive3D("trianglestrip", texture, false, unpack(corners))
end

addEventHandler("onClientRender", root, function()
	if not group then
		return
	end
	local x, y = getCameraMatrix()
	local texture = SanPaint.getTexture("flags")
	if texture and getDistanceBetweenPoints2D(x, y, FLAGS.x, FLAGS.y) < FLAG_DISTANCE then
		local light = math.floor(getLight() * 255)
		local color, time = tocolor(light, light, light), getTickCount() / 1000
		for number = 0, FLAGS.count - 1 do
			drawFlag(FLAGS.x + number * FLAGS.gap + 0.05, FLAGS.y, FLAGS.z, time, number % 2 * 0.5, texture, color)
		end
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, build)

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if source == resourceRoot and key == "san:property" then
		build()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if isBuilt then
		for _, old in ipairs(REMOVED) do
			restoreWorldModel(unpack(old))
		end
	end
end)
