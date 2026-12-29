--[[
	Everything in the observatory that one can see. The shape to walk on is always there, in all dimensions. The painted
	walls, the furniture and the telescope are only there while the player is inside.

	What moves is here too: the gates, the pendulum, the big telescope with the slit of its dome, and the screen that shows
	everybody what somebody sees in the telescope.
]]

local FOLDER = "observatory/models/"
local BASE_MODEL = 3458 -- an object that doesn't move or break, the new models behave like it
local EVERY_DIMENSION = -1
local VIEW_DISTANCE = 200
local MIN_WAIT, MAX_WAIT = 700, 7000 -- until there is something to stand on
local FALL = 6

local GATE_WIDTH, GATE_SPEED = 2.05, 2.6 -- metres, metres in a second
local GATE_NEAR = 3.5
local PENDULUM = { x = 0, y = 12, top = 5.9, length = 5.1, reach = 0.24, radius = 0.2 } -- reach: radians
local PENDULUM_TIME = 4600 -- milliseconds to and fro
local TURN_SPEED = 28 -- degrees in a second
local REST = { heading = 40, height = 48 } -- of the telescope when nobody uses it
local SCREEN_WIDTH, SCREEN_HEIGHT, SCREEN_INTERVAL = 792, 384, 100
local AIM_INTERVAL = 700
local DOME_LIGHT = 0.5

local room -- what is in rooms.json
local models = {}
local shape, gate
local isShown, shownDimension = false, nil
local isWaiting = false
local hasTicket = false
local wings, opening = {}, 0 -- 0 closed, 1 open
local bob
local fork, tube, slit
local heading, height = REST.heading, REST.height
local aim -- of whoever is at the big telescope
local screen, lastScreen, lastAim = nil, 0, 0

---- Models

local function getModel(name)
	if models[name] ~= nil then
		return models[name] or nil
	end
	models.textures = models.textures or engineLoadTXD(FOLDER .. "observatory.txd")
	local model = engineRequestModel("object", BASE_MODEL)
	local collision = engineLoadCOL(FOLDER .. name .. ".col")
	local isVisible = fileExists(FOLDER .. name .. ".dff")
	local look = isVisible and engineLoadDFF(FOLDER .. name .. ".dff")
	if not model or not collision or isVisible and not look then
		outputDebugString("[Observatory] The model " .. name .. " couldn't be loaded.", 1)
		models[name] = false
		return nil
	end
	if look then
		engineImportTXD(models.textures, model)
		engineReplaceModel(look, model)
	end
	engineReplaceCOL(collision, model)
	engineSetModelLODDistance(model, VIEW_DISTANCE)
	models[name] = model
	return model
end

local function placeShape(name, x, y, z)
	local model = getModel(name)
	local worldX, worldY, worldZ = Inside.toWorld(x, y, z)
	local object = model and createObject(model, worldX, worldY, worldZ)
	if object then
		setElementFrozen(object, true)
		setElementAlpha(object, 0)
		setElementInterior(object, Inside.INTERIOR)
		setElementDimension(object, EVERY_DIMENSION)
	end
	return object
end

local function placeModel(name, x, y, z, rotation, isSolid)
	local model = getModel(name)
	local object = model and InsidePaint.place(model, x, y, z, 0, 0, rotation)
	if object and not isSolid then
		setElementCollisionsEnabled(object, false)
	end
	return object
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	local file = fileOpen("observatory/inside/rooms.json", true)
	if file then
		room = fromJSON(fileRead(file, fileGetSize(file)))
		fileClose(file)
	end
	shape = placeShape("ob_rooms", 0, 0, 0)
	gate = placeShape("ob_gate", 0, Inside.GATE_Y, 0)
end)

---- Appear and disappear

function Inside.isShown()
	return isShown
end

local function paintDome(object, isHall)
	local dome, plate = InsidePaint.keep(InsidePaint.makeShader(isHall and "dome" or "slit")), InsidePaint.keep(InsidePaint.makeShader("plate"))
	if not object or not dome or not plate then
		return nil
	end
	engineApplyShaderToWorldTexture(dome, "ob_dome", object)
	engineApplyShaderToWorldTexture(plate, "ob_plate", object)
	if isHall then
		dxSetShaderValue(plate, "color", 0.03, 0.05, 0.12)
	else
		dxSetShaderValue(plate, "color", 0.47, 0.48, 0.5)
	end
	return dome
end

local function appear()
	isShown, shownDimension = true, getElementDimension(localPlayer)
	if not room then
		return
	end
	for _, box in ipairs(room.boxes) do
		InsidePaint.addBox(box[1], box[2], box[3], box[4], box[5], box[6], box[7], box[8] == 1)
	end
	for _, ball in ipairs(room.balls) do
		InsidePaint.addBall(ball[1], ball[2], ball[3], ball[4], ball[5], true)
	end
	for _, thing in ipairs(room.things) do
		local model, x, y, z, rx, ry, rz, scale, isSolid = unpack(thing)
		local object = InsidePaint.place(model, x, y, z, rx, ry, rz)
		if object then
			if scale ~= 1 then
				setObjectScale(object, scale)
			end
			setElementCollisionsEnabled(object, isSolid == 1)
		end
	end
	screen = InsidePaint.keep(dxCreateRenderTarget(SCREEN_WIDTH, SCREEN_HEIGHT, false))
	for _, picture in ipairs(room.pictures) do
		if picture[1] == "screen" then
			InsidePaint.addPicture(picture, screen or InsidePaint.getTexture("andromeda"))
		elseif picture[1] == "view" then
			Inside.addWindow(picture)
		else
			InsidePaint.addPicture(picture)
		end
	end

	local hall, scope = Inside.HALL, Inside.SCOPE
	StarShow.start(paintDome(placeModel("ob_ceiling", hall[1], hall[2], hall[3], 90, true), true))
	slit = paintDome(placeModel("ob_ceiling", scope[1], scope[2], hall[3], 0, true), false)
	placeModel("ob_pier", scope[1], scope[2], 0, 0)
	fork = placeModel("ob_fork", scope[1], scope[2], scope[3], -heading)
	tube = placeModel("ob_tube", scope[1], scope[2], scope[3], -heading)

	wings = {}
	for side = -1, 1, 2 do
		local from, to = side < 0 and -GATE_WIDTH or 0.02, side < 0 and -0.02 or GATE_WIDTH
		local wing = InsidePaint.addBox(from, to, Inside.GATE_Y - 0.02, Inside.GATE_Y + 0.02, 0.2, 0.95, "steel")
		local line = InsidePaint.addBox(from, to, Inside.GATE_Y - 0.03, Inside.GATE_Y + 0.03, 0.88, 0.94, "cyan")
		for _, object in ipairs({ wing or nil, line or nil }) do
			local x, y, z = getElementPosition(object)
			table.insert(wings, { object = object, x = x, y = y, z = z, side = side })
		end
	end
	opening = 0
	bob = InsidePaint.addBall(PENDULUM.x, PENDULUM.y, PENDULUM.top - PENDULUM.length, PENDULUM.radius, "gold")
	lastScreen = 0
end

local function disappear()
	isShown, shownDimension = false, nil
	StarShow.stop()
	Inside.closeWindows()
	InsidePaint.clear()
	wings, bob, fork, tube, slit, screen, aim = {}, nil, nil, nil, nil, nil, nil
	if not StarBook.isOpen() and not Telescope.isActive() then
		SkyView.free()
	end
end

-- A dark screen until there is something to stand on
local function waitForRoom()
	if isWaiting or not shape or isElementStreamedIn(shape) then
		return
	end
	isWaiting = true
	local start = getTickCount()
	fadeCamera(false, 0)
	setElementFrozen(localPlayer, true)
	setTimer(function()
		local time = getTickCount() - start
		if not isShown or time >= MAX_WAIT or time >= MIN_WAIT and isElementStreamedIn(shape) then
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
	local isInside = getElementData(localPlayer, "loggedin") == 1 and Inside.isInside(localPlayer)
	if isShown and (not isInside or getElementDimension(localPlayer) ~= shownDimension) then
		disappear()
	end
	if isInside and not isShown then
		appear()
		waitForRoom()
		triggerServerEvent("observatory:enter", resourceRoot)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if isShown then
		disappear()
	end
	if isWaiting then
		setElementFrozen(localPlayer, false)
		fadeCamera(true, 0)
	end
end)

-- The pictures on the graphics card are lost, so everything is made again
addEventHandler("onClientRestore", root, function(didClear)
	if didClear and isShown then
		disappear()
	end
end)

---- Gates. They are open for those with a ticket, and always from the inside

addEvent("observatory:ticket", true)
addEventHandler("observatory:ticket", resourceRoot, function(hasOne)
	if hasOne and not hasTicket and isShown then
		playSoundFrontEnd(5)
	end
	hasTicket = hasOne
end)

function Inside.isTicketHolder()
	return hasTicket
end

local function moveGate(passed, x, y)
	local isNear = math.abs(x) < GATE_NEAR and math.abs(y - Inside.GATE_Y) < GATE_NEAR
	local isOpen = isNear and (hasTicket or y > Inside.GATE_Y)
	if gate then
		setElementCollisionsEnabled(gate, not isOpen)
	end
	local last = opening
	local step = GATE_SPEED * passed / 1000 / GATE_WIDTH
	opening = isOpen and math.min(1, opening + step) or not isOpen and math.max(0, opening - step) or opening
	if opening ~= last then
		for _, wing in ipairs(wings) do
			setElementPosition(wing.object, wing.x + wing.side * opening * (GATE_WIDTH - 0.05), wing.y, wing.z)
		end
	end
end

---- The pendulum. It swings in a plane that turns slowly, because the Earth turns below it

local function swing()
	local tick = getTickCount()
	local angle = PENDULUM.reach * math.sin(tick / PENDULUM_TIME * 2 * math.pi)
	local plane = tick / 600000 * 2 * math.pi
	local side, down = math.sin(angle) * PENDULUM.length, math.cos(angle) * PENDULUM.length
	local x, y, z = Inside.toWorld(PENDULUM.x + side * math.cos(plane), PENDULUM.y + side * math.sin(plane), PENDULUM.top - down)
	setElementPosition(bob, x, y, z)
	local topX, topY, topZ = Inside.toWorld(PENDULUM.x, PENDULUM.y, PENDULUM.top)
	dxDrawLine3D(topX, topY, topZ, x, y, z, tocolor(210, 190, 140), 1.2)
end

---- The big telescope

addEvent("observatory:aim", true)
addEventHandler("observatory:aim", resourceRoot, function(new)
	aim = new or nil
	lastScreen = 0
end)

local function turnTo(from, to, step)
	local way = (to - from + 180) % 360 - 180
	return from + math.max(-step, math.min(step, way))
end

local function moveTelescope(passed)
	local wantedHeading, wantedHeight = REST.heading, REST.height
	if aim then -- it goes on turning with the stars
		wantedHeading, wantedHeight = Sky.toLocal({ Sky.getAxes(SkyView.getHour()) }, aim.x, aim.y, aim.z)
	end
	local step = TURN_SPEED * passed / 1000
	heading, height = turnTo(heading, wantedHeading, step) % 360, math.max(5, math.min(85, turnTo(height, wantedHeight, step)))
	if fork and tube then
		setElementRotation(fork, 0, 0, -heading)
		setElementRotation(tube, height, 0, -heading)
	end
	if slit then
		local hour = SkyView.getHour()
		local sun = math.max(0, math.min(1, (math.cos((hour - 13) / 12 * math.pi) + 0.32) * 2.2)) -- 0 at night, 1 by day
		local map = SkyView.getPicture("sky")
		dxSetShaderValue(slit, "way", math.sin(math.rad(heading)), math.cos(math.rad(heading)))
		dxSetShaderValue(slit, "sky", 0.015 + 0.3 * sun, 0.025 + 0.5 * sun, 0.07 + 0.72 * sun)
		dxSetShaderValue(slit, "stars", 1.3 * (1 - sun))
		dxSetShaderValue(slit, "light", DOME_LIGHT)
		if map then
			dxSetShaderValue(slit, "map", map)
		end
	end
end

-- The screen on the wall of the dome
local function drawScreen()
	dxSetRenderTarget(screen, true)
	local last = SportUI.setScale(SCREEN_HEIGHT / 540)
	local width = SCREEN_WIDTH / SCREEN_HEIGHT * 540
	if aim then
		SkyView.draw(aim.x, aim.y, aim.z, aim.fov, 0, (SCREEN_HEIGHT - SCREEN_WIDTH) / 2, SCREEN_WIDTH, { found = {}, isStrong = true, hasLines = aim.fov > 20 })
		SportUI.box(0, 476, width, 64, SportUI.DARK, 200)
		SportUI.text("LIVE   " .. aim.name .. " looks to the " .. Sky.getDirection(heading), 28, 476, width - 260, 64, SportUI.WHITE, 26)
		SportUI.text(string.format("Zoom %dx", math.floor(60 / aim.fov + 0.5)), width - 260, 476, 232, 64, SkyView.GOLD, 26, "right")
	else
		SportUI.box(0, 0, width, 540, { 6, 9, 22 })
		local picture = SkyView.getPicture("whirlpool")
		if picture then
			dxDrawImage(SCREEN_WIDTH * 0.6, SCREEN_HEIGHT * 0.05, SCREEN_HEIGHT * 0.9, SCREEN_HEIGHT * 0.9, picture)
		end
		local isDark = Observatory.isDark((getTime()))
		SportUI.text("The big telescope", 50, 130, 640, 70, SkyView.GOLD, 48)
		SportUI.text(isDark and "It's free. Sit down at the controls and look around." or "The sky is too bright now. It opens at " .. Observatory.OPENS .. ":00.",
			50, 210, 560, 90, SportUI.WHITE, 27, "left", "top", true)
		SportUI.text("It's strong enough for Uranus, Neptune, the Crab Nebula and the Whirlpool Galaxy.", 50, 330, 560, 90, SkyView.SKYBLUE, 23, "left", "top", true)
	end
	SportUI.setScale(last)
	dxSetRenderTarget()
end

local lastFrame = getTickCount()

addEventHandler("onClientRender", root, function()
	local tick = getTickCount()
	local passed = math.min(200, tick - lastFrame)
	lastFrame = tick
	if not isShown then
		return
	end
	local x, y = Inside.toLocal(getElementPosition(localPlayer))
	moveGate(passed, x, y)
	if bob and y < 24 then
		swing()
	end
	moveTelescope(passed)
	if screen and not Telescope.isActive() and x < 0 and y < 24 and tick - lastScreen >= (aim and SCREEN_INTERVAL or 2000) then
		lastScreen = tick
		drawScreen()
	end
end)

setTimer(function()
	local x, y, z, fov = Telescope.getAim()
	if x and getTickCount() - lastAim >= AIM_INTERVAL then
		lastAim = getTickCount()
		triggerServerEvent("observatory:aim", resourceRoot, x, y, z, fov)
	end
end, 100, 0)

---- Who falls through the floor comes back to the entrance

setTimer(function()
	if isShown and not isWaiting and not isElementFrozen(localPlayer) then
		local _, _, z = Inside.toLocal(getElementPosition(localPlayer))
		if z < -FALL then
			triggerServerEvent("observatory:fell", resourceRoot)
		end
	end
end, 1500, 0)
