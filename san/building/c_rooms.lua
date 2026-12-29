--[[
	The nine floors. What players walk on and the halls of the game are always there, on all floors. The painted walls, the
	windows and the pictures are only on the floor where the player is.

	The furniture is the map "San Interglobal interior" of the map editor, and the doors are gates.
]]

local WINDOW, WINDOW_WIDTH, WINDOW_HEIGHT, WINDOW_DISTANCE = 1649, 4.45, 3.33, 120
local EVERY_DIMENSION = -1
local MIN_WAIT, MAX_WAIT = 700, 7000 -- until the floor is there
local FALL = 6
local ROOM_LIGHT, HALL_LIGHT = 0.55, 0.42 -- the halls of the game are darker

local rooms = {} -- [key] = what is in rooms.json
local shapes = {} -- [floor] = the object to walk on
local windowModel
local group, shown, shownDimension
local isWaiting = false

addEventHandler("onClientResourceStart", resourceRoot, function()
	for _, room in ipairs(SanPaint.readList("building/rooms.json")) do
		rooms[room.key] = room
	end
	for floor, info in ipairs(SanHouse.FLOORS) do
		local x, y, z = SanHouse.getOrigin(floor)
		shapes[floor] = SanModels.placeShape(info.key, x, y, z, SanHouse.INTERIOR)
		for _, shell in ipairs(rooms[info.key] and rooms[info.key].shells or {}) do
			local model, shellX, shellY, shellZ, rotation = unpack(shell)
			SanModels.place(model, x + shellX, y + shellY, z + shellZ, rotation, SanHouse.INTERIOR, EVERY_DIMENSION)
		end
	end
end)

local function addWindows(list)
	windowModel = windowModel or SanModels.getCopy(WINDOW, WINDOW_DISTANCE) or WINDOW
	for _, window in ipairs(list) do
		local x, y, z, rotation, width, height = unpack(window)
		local object = SanPaint.keep(group, SanModels.place(windowModel, group.x + x, group.y + y, group.z + z, rotation, group.interior, group.dimension))
		if object then
			setObjectScale(object, width / WINDOW_WIDTH, 1, height / WINDOW_HEIGHT)
			setElementCollisionsEnabled(object, false)
			setElementDoubleSided(object, true)
		end
	end
end

local function showFloor(floor, dimension)
	if group then
		SanScreens.stop(group)
		SanPaint.destroyGroup(group)
		group = nil
	end
	shown, shownDimension = floor, dimension
	local room = floor and rooms[SanHouse.FLOORS[floor].key]
	if not room then
		return
	end
	local x, y, z = SanHouse.getOrigin(floor)
	SanPaint.setLight(#room.shells > 0 and HALL_LIGHT or ROOM_LIGHT, x, y, z)
	group = SanPaint.newGroup(x, y, z, SanHouse.INTERIOR, dimension)
	SanPaint.addBoxes(group, room.boxes)
	for _, picture in ipairs(room.pictures) do
		if not SanScreens.add(group, picture) then
			SanPaint.addPicture(group, picture)
		end
	end
	addWindows(room.glass)
end

-- A dark screen until there is something to stand on
local function waitForFloor()
	if isWaiting or not shown or not shapes[shown] or isElementStreamedIn(shapes[shown]) then
		return
	end
	isWaiting = true
	local start = getTickCount()
	fadeCamera(false, 0)
	setElementFrozen(localPlayer, true)
	setTimer(function()
		local time = getTickCount() - start
		local isReady = time >= MIN_WAIT and shown and isElementStreamedIn(shapes[shown])
		if not shown or isReady or time >= MAX_WAIT then
			killTimer(sourceTimer)
			isWaiting = false
			setElementFrozen(localPlayer, false)
			fadeCamera(true, 0.6)
		else
			setElementFrozen(localPlayer, true) -- the object-system ends it too early
		end
	end, 100, 0)
end

addEventHandler("onClientPreRender", root, function()
	local floor = getElementData(localPlayer, "loggedin") == 1 and SanHouse.getFloor(localPlayer) or nil
	local dimension = floor and getElementDimension(localPlayer)
	if floor ~= shown or dimension ~= shownDimension then
		showFloor(floor, dimension)
		waitForFloor()
	end
end)

-- Who falls through the floor comes back to the lift.
setTimer(function()
	if shown and not isWaiting and not isElementFrozen(localPlayer) then
		local _, _, z = getElementPosition(localPlayer)
		local _, _, ground = SanHouse.getOrigin(shown)
		if z < ground - FALL then
			triggerServerEvent("san:fell", resourceRoot)
		end
	end
end, 1500, 0)
