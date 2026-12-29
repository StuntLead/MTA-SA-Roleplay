--[[
	The inside of the command truck. The room only exists on the clients of who is in there. Its left wall moves out with the
	outside of the trailer. The screens are drawn here: the list of cameras, the big screen, and the map on the table.
]]

TruckRoom = {}

local WALL_IN, WALL_OUT = -1.6, -3.1
local DOOR_TIME = 700
local LIST_SIZE = { 512, 576 }
local BIG_SIZE = { 1024, 576 }
local MAP_SIZE = { 1050, 600 }
local MAP_VIEW = { x = 1500, y = -1750, zoom = 0.35 }
local REDRAW = 500
local CELLS = 8

local room = nil -- { dimension, trailer, objects = { room, wall, table, door }, progress, doorProgress }
local pictures = {} -- [trailer] = texture
local cameras, isDishBroken = {}, false
local shaders, targets = {}, {}
local lastDraw, lastFrame = 0, getTickCount()

function TruckRoom.getTrailer()
	return room and isElement(room.trailer) and room.trailer or nil
end

function TruckRoom.getCameras()
	return cameras, isDishBroken
end

-- The entries on the small screens. The operator chooses the page.
function TruckRoom.getPage()
	local state = room and Truck.getState(room.trailer)
	local pages = math.max(1, math.ceil(#cameras / CELLS))
	return math.min(pages, state and state.page or 1), pages
end

function TruckRoom.getCell(index)
	return cameras[(TruckRoom.getPage() - 1) * CELLS + index]
end

---- The pictures

local function drawNoise(x, y, width, height)
	for _ = 1, 70 do
		local shade = math.random(30, 170)
		local lineWidth = math.random(20, 220)
		dxDrawRectangle(x + math.random(0, math.max(1, width - lineWidth)), y + math.random(0, height - 4), lineWidth, math.random(1, 4), tocolor(shade, shade, shade, 160))
	end
end

local function drawList()
	dxSetRenderTarget(targets.list, true)
	local scale = TruckUI.setScale(1)
	TruckUI.box(0, 0, LIST_SIZE[1], LIST_SIZE[2], { 5, 9, 16 })
	for index = 1, CELLS do
		local x, y = (index - 1) % 2 * 256, math.floor((index - 1) / 2) * 144
		local entry = TruckRoom.getCell(index)
		TruckUI.box(x + 4, y + 4, 248, 136, { 14, 26, 42 })
		if entry then
			local color = entry.isOn and TruckUI.GOOD or TruckUI.BAD
			TruckUI.box(x + 4, y + 4, 248, 26, entry.isOn and { 28, 62, 112 } or { 60, 34, 38 })
			TruckUI.text(entry.kind, x + 12, y + 4, 200, 26, TruckUI.WHITE, 15)
			TruckUI.circle(x + 238, y + 17, 6, color)
			TruckUI.text(entry.name, x + 12, y + 40, 232, 34, TruckUI.WHITE, 21)
			TruckUI.text(tostring(entry.area), x + 12, y + 74, 232, 28, TruckUI.GRAY, 17)
			TruckUI.text(entry.status, x + 12, y + 104, 232, 28, color, 17)
		else
			TruckUI.text("NO SIGNAL", x + 4, y + 4, 248, 136, { 70, 95, 125 }, 18, "center")
			if isDishBroken then
				drawNoise(x + 4, y + 4, 248, 136)
			end
		end
	end
	TruckUI.setScale(scale)
	dxSetRenderTarget()
end

local function drawBig()
	local picture = room and pictures[room.trailer]
	dxSetRenderTarget(targets.big, true)
	if isElement(picture) then
		dxDrawImage(0, 0, BIG_SIZE[1], BIG_SIZE[2], picture)
	else
		dxDrawRectangle(0, 0, BIG_SIZE[1], BIG_SIZE[2], tocolor(6, 10, 18))
		drawNoise(0, 0, BIG_SIZE[1], BIG_SIZE[2])
		drawNoise(0, 0, BIG_SIZE[1], BIG_SIZE[2])
		local scale = TruckUI.setScale(1)
		TruckUI.text("NO SIGNAL", 0, 0, BIG_SIZE[1], BIG_SIZE[2], TruckUI.WHITE, 60, "center")
		TruckUI.setScale(scale)
	end
	dxSetRenderTarget()
end

local function drawTable()
	dxSetRenderTarget(targets.map, true)
	local scale = TruckUI.setScale(1)
	TruckMap.draw({ x = 0, y = 0, width = MAP_SIZE[1], height = MAP_SIZE[2] }, MAP_VIEW, false)
	TruckUI.setScale(scale)
	dxSetRenderTarget()
end

local function setPicture(name, texture, object, isShown)
	local shader = shaders[name]
	if not shader or not isElement(object) then
		return
	end
	if isShown and shader.object ~= object then
		if isElement(shader.object) then
			engineRemoveShaderFromWorldTexture(shader.element, texture, shader.object)
		end
		engineApplyShaderToWorldTexture(shader.element, texture, object)
		shader.object = object
	elseif not isShown and shader.object then
		if isElement(shader.object) then
			engineRemoveShaderFromWorldTexture(shader.element, texture, shader.object)
		end
		shader.object = nil
	end
end

local function makeShader(name, target)
	local element = dxCreateShader("truck/picture.fx")
	if element and target then
		dxSetShaderValue(element, "picture", target)
	end
	shaders[name] = element and { element = element } or nil
end

local function makeScreens()
	if targets.list then
		return
	end
	targets.list = dxCreateRenderTarget(LIST_SIZE[1], LIST_SIZE[2])
	targets.big = dxCreateRenderTarget(BIG_SIZE[1], BIG_SIZE[2])
	targets.map = dxCreateRenderTarget(MAP_SIZE[1], MAP_SIZE[2])
	makeShader("list", targets.list)
	makeShader("big", targets.big)
	makeShader("map", targets.map)
	if shaders.map then
		dxSetShaderValue(shaders.map.element, "isTurned", true)
	end
end

function TruckRoom.getListPicture()
	return targets.list
end

---- The room

local function findTrailer(dimension)
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		local state = getElementModel(vehicle) == Truck.TRAILER and Truck.getState(vehicle)
		if state and state.id == dimension - Truck.DIMENSION then
			return vehicle
		end
	end
end

local function removeRoom()
	if room then
		for _, object in pairs(room.objects) do
			if isElement(object) then
				destroyElement(object)
			end
		end
		room = nil
		for _, shader in pairs(shaders) do
			shader.object = nil
		end
		if TruckUI.isOpen() then
			TruckUI.close()
		end
	end
end

local function createRoom(dimension, trailer)
	if not TruckOutside.getModel("ct_idoor") then
		return
	end
	makeScreens()
	local state = Truck.getState(trailer)
	room = { dimension = dimension, trailer = trailer, objects = {}, progress = state.up and 1 or 0, doorProgress = state.door and 1 or 0 }
	for name, place in pairs({ room = { "ct_room", 0, 0 }, wall = { "ct_wall", state.up and WALL_OUT or WALL_IN, 2 }, table = { "ct_table", -0.95, 1.7 }, door = { "ct_idoor", 0.55, Truck.INTERVIEW_Y } }) do
		local object = createObject(TruckOutside.getModel(place[1]), Truck.toRoom(place[2], place[3], 0))
		setElementInterior(object, Truck.INTERIOR)
		setElementDimension(object, dimension)
		setObjectBreakable(object, false)
		room.objects[name] = object
	end
	setElementRotation(room.objects.door, 0, 0, room.doorProgress * -95)
	lastDraw = 0
end

local function getDimension()
	if TruckWall.isSeated() then
		return room and room.dimension -- also while they watch something far away
	end
	return Truck.isInside(localPlayer) and getElementDimension(localPlayer) or nil
end

local function moveWall(change)
	local target = Truck.getState(room.trailer).up and 1 or 0
	if room.progress ~= target then
		room.progress = target == 1 and math.min(1, room.progress + change) or math.max(0, room.progress - change)
		local part = TruckOutside.getPart(room.progress, 0.15, 0.45)
		setElementPosition(room.objects.wall, Truck.toRoom(WALL_IN + (WALL_OUT - WALL_IN) * part, 2, 0))
	end
end

local function moveDoor(milliseconds)
	local target = Truck.getState(room.trailer).door and 1 or 0
	if room.doorProgress ~= target then
		local change = milliseconds / DOOR_TIME
		room.doorProgress = target == 1 and math.min(1, room.doorProgress + change) or math.max(0, room.doorProgress - change)
		setElementRotation(room.objects.door, 0, 0, room.doorProgress * -95)
	end
end

addEventHandler("onClientPreRender", root, function()
	local now = getTickCount()
	local passed = now - lastFrame
	lastFrame = now
	local dimension = getDimension()
	if room and (room.dimension ~= dimension or not Truck.getState(room.trailer)) then
		removeRoom()
	end
	if dimension and not room then
		local trailer = findTrailer(dimension)
		if trailer then
			createRoom(dimension, trailer)
		end
	end
	if room then
		moveWall(passed / Truck.SET_UP_TIME)
		moveDoor(passed)
	end
end)

-- The pictures are drawn twice per second.
addEventHandler("onClientHUDRender", root, function()
	local now = getTickCount()
	if now - lastDraw < REDRAW then
		return
	end
	if room and targets.list and targets.big and targets.map then
		lastDraw = now
		drawList()
		drawTable()
		setPicture("list", "ct_list", room.objects.room, true)
		setPicture("map", "ct_map", room.objects.table, true)
		local hasPicture = isElement(pictures[room.trailer]) or isDishBroken
		if hasPicture then
			drawBig()
		end
		setPicture("big", "ct_big", room.objects.room, hasPicture)
	end
	-- the same picture on the screen at the briefing place
	for trailer, picture in pairs(pictures) do
		local shell = isElement(trailer) and TruckOutside.getBriefing(trailer)
		if shell and isElement(picture) then
			if not shaders.briefing then
				makeShader("briefing")
			end
			if shaders.briefing then
				dxSetShaderValue(shaders.briefing.element, "picture", picture)
				setPicture("briefing", "ct_brief", shell, true)
			end
		end
	end
end)

---- From the server

addEvent("truck:cameras", true)
addEventHandler("truck:cameras", resourceRoot, function(list, isBroken)
	cameras, isDishBroken = list, isBroken
end)

-- A small picture of what the operator sees, about once per second
addEvent("truck:picture", true)
addEventHandler("truck:picture", resourceRoot, function(trailer, data)
	if not isElement(trailer) then
		return
	end
	local last = pictures[trailer]
	pictures[trailer] = data and dxCreateTexture(data, "argb", false, "clamp") or nil
	if not pictures[trailer] and shaders.briefing then
		setPicture("briefing", "ct_brief", shaders.briefing.object, false)
	end
	if isElement(last) then
		destroyElement(last)
	end
end)
