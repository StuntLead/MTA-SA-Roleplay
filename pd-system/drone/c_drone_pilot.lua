--[[
	Flying the own drone. With the controls in their hands the player sees through its camera (cams/c_cams_view.lua).
	Without them the drone flies home by itself, which this client does as well.
]]

local SPEED, FAST_SPEED, CLIMB_SPEED = 13, Drones.FASTEST, 7 -- metres per second
local AGILITY = 3 -- how fast it reaches a new speed
local MOUSE_SENSITIVITY = 0.12
local MARGIN = 0.6 -- metres to walls
local SIDES = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }
local WATER_MARGIN = 1.2

local HOME_SPEED, HOME_CLIMB = 16, 8
local HOME_HEIGHT = 35 -- metres above the pilot, to get over houses
local HOME_NEAR = 10 -- from here it goes straight to the pilot
local HAND_HEIGHT = 1.1
local ARRIVED = 1.2
local STUCK_TIME = 2500 -- then it doesn't look at walls anymore, so it always comes back

local VISIONS = { { "normal", "Normal" }, { "nightvision", "Night vision" }, { "thermalvision", "Heat vision" } }

local screenWidth, screenHeight = guiGetScreenSize()

-- { element, x, y, z, speedX, speedY, speedZ, heading, pitch, battery, name, isControlled, vision, isLightOn, lastTick, lastSent, ... }
local own = nil

-- True if one of the keys is pressed. The keys are the names that MTA gives them.
local function isPressed(...)
	if isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() then
		return false
	end
	for _, key in ipairs({ ... }) do
		if getKeyState(key) then
			return true
		end
	end
	return false
end

-- 1, -1 or 0
local function getAxis(isPositive, isNegative)
	return (isPositive and 1 or 0) - (isNegative and 1 or 0)
end

-- Where it starts and lands: the roof of the command truck, or the hands of the pilot
local function getHome()
	if own.home and isElement(own.home.vehicle) then
		return Truck.toWorld(own.home.vehicle, unpack(own.home.place))
	end
	local x, y, z = getElementPosition(localPlayer)
	return x, y, z + HAND_HEIGHT
end

-- MOVING

local function findWall(x, y, z, toX, toY, toZ)
	local isHit, hitX, hitY, hitZ, _, normalX, normalY, normalZ = processLineOfSight(x, y, z, toX, toY, toZ, true, true, false, true, false)
	if isHit then
		return true, normalX, normalY, normalZ, getDistanceBetweenPoints3D(x, y, z, hitX, hitY, hitZ)
	end
	return false
end

-- Along a wall it could get nearer and nearer to it, until the camera is inside.
local function keepOffWalls()
	local x, y, z = own.x, own.y, own.z
	for _, side in ipairs(SIDES) do
		local isHit, _, _, _, distance = findWall(x, y, z, x + side[1] * MARGIN, y + side[2] * MARGIN, z + side[3] * MARGIN)
		if isHit then
			local push = MARGIN - distance
			own.x, own.y, own.z = own.x - side[1] * push, own.y - side[2] * push, own.z - side[3] * push
		end
	end
end

-- Moves it with its speed, along walls and not through them. Returns false if a wall stops it completely.
local function move(seconds)
	for _ = 1, 3 do
		local speed = math.sqrt(own.speedX ^ 2 + own.speedY ^ 2 + own.speedZ ^ 2)
		if speed < 0.01 then
			return false
		end
		local reach = seconds + MARGIN / speed
		local isHit, normalX, normalY, normalZ = findWall(own.x, own.y, own.z, own.x + own.speedX * reach, own.y + own.speedY * reach, own.z + own.speedZ * reach)
		if not isHit then
			own.x, own.y, own.z = own.x + own.speedX * seconds, own.y + own.speedY * seconds, own.z + own.speedZ * seconds
			return true
		end
		-- take away the part of the speed that goes into the wall
		local into = own.speedX * normalX + own.speedY * normalY + own.speedZ * normalZ
		if into >= 0 then
			into = -speed
		end
		own.speedX, own.speedY, own.speedZ = own.speedX - normalX * into, own.speedY - normalY * into, own.speedZ - normalZ * into
	end
	own.speedX, own.speedY, own.speedZ = 0, 0, 0
	return false
end

local function keepOutOfWater()
	local water = getWaterLevel(own.x, own.y, own.z)
	if water and own.z < water + WATER_MARGIN then
		own.z = water + WATER_MARGIN
		own.speedZ = math.max(0, own.speedZ)
	end
end

local function changeSpeed(x, y, z, seconds)
	local part = 1 - math.exp(-AGILITY * seconds)
	own.speedX, own.speedY, own.speedZ = own.speedX + (x - own.speedX) * part, own.speedY + (y - own.speedY) * part, own.speedZ + (z - own.speedZ) * part
end

local function flyWithKeys(seconds)
	local forward = getAxis(isPressed("w"), isPressed("s"))
	local right = getAxis(isPressed("d"), isPressed("a"))
	local up = getAxis(isPressed("space"), isPressed("lctrl", "rctrl"))
	local length = math.max(1, math.sqrt(forward * forward + right * right))
	local speed = isPressed("lshift", "rshift") and FAST_SPEED or SPEED
	local heading = math.rad(own.heading)
	local frontX, frontY = -math.sin(heading), math.cos(heading)
	changeSpeed((frontX * forward + frontY * right) / length * speed, (frontY * forward - frontX * right) / length * speed, up * CLIMB_SPEED, seconds)

	-- the end of the signal, and of the height
	local pilotX, pilotY, pilotZ = getHome()
	local awayX, awayY = own.x - pilotX, own.y - pilotY
	own.distance = math.sqrt(awayX * awayX + awayY * awayY)
	if own.distance > Drones.RANGE then
		awayX, awayY = awayX / own.distance, awayY / own.distance
		local outwards = own.speedX * awayX + own.speedY * awayY
		if outwards > 0 then
			own.speedX, own.speedY = own.speedX - awayX * outwards, own.speedY - awayY * outwards
		end
	end
	if own.z > pilotZ + Drones.HEIGHT then
		own.speedZ = math.min(0, own.speedZ)
	end
	move(seconds)
	keepOffWalls()
	keepOutOfWater()
end

local function flyHome(seconds, now)
	local toX, toY, toZ = getHome()
	local awayX, awayY, awayZ = toX - own.x, toY - own.y, toZ - own.z
	local flat = math.sqrt(awayX * awayX + awayY * awayY)
	local distance = math.sqrt(flat * flat + awayZ * awayZ)

	if distance < ARRIVED then
		if not own.hasArrived or now - own.hasArrived > 1000 then
			own.hasArrived = now
			triggerServerEvent("drones:arrived", resourceRoot)
		end
		return
	end

	local wantX, wantY, wantZ
	if own.isStuck or flat < HOME_NEAR then
		local speed = math.min(HOME_SPEED, 2 + distance)
		wantX, wantY, wantZ = awayX / distance * speed, awayY / distance * speed, awayZ / distance * speed
	else
		local height = math.max(own.homeHeight, toZ + HOME_HEIGHT)
		local isHigh = own.z > height - 3
		local speed = isHigh and HOME_SPEED or HOME_SPEED * 0.25
		if findWall(own.x, own.y, own.z, own.x + awayX / flat * 12, own.y + awayY / flat * 12, own.z) then
			speed, isHigh = 0, false -- a building: over it
			own.homeHeight = own.z + 10
		end
		wantX, wantY = awayX / flat * speed, awayY / flat * speed
		wantZ = isHigh and math.max(-HOME_CLIMB, math.min(HOME_CLIMB, height - own.z)) or HOME_CLIMB
	end
	changeSpeed(wantX, wantY, wantZ, seconds)
	own.heading = math.deg(math.atan2(-awayX, awayY)) % 360
	own.pitch = own.pitch * math.max(0, 1 - 2 * seconds)

	if own.isStuck then
		own.x, own.y, own.z = own.x + own.speedX * seconds, own.y + own.speedY * seconds, own.z + own.speedZ * seconds
	else
		local x, y, z = own.x, own.y, own.z
		move(seconds)
		keepOffWalls()
		if getDistanceBetweenPoints3D(x, y, z, own.x, own.y, own.z) > 0.8 * seconds then
			own.lastProgress = now
		elseif now - own.lastProgress > STUCK_TIME then
			own.isStuck = true
		end
	end
end

local function update()
	if not isElement(own.element) then
		return Drones.stopOwn()
	end
	local now = getTickCount()
	local seconds = math.min(0.25, (now - own.lastTick) / 1000)
	own.lastTick = now
	if seconds > 0 then
		if own.isControlled then
			flyWithKeys(seconds)
			own.battery = math.max(0, own.battery - seconds * 100 / Drones.FLIGHT_TIME * (own.isLightOn and Drones.LIGHT_USE or 1))
		else
			flyHome(seconds, now)
		end
	end
	Drones.placeOwn(own.x, own.y, own.z, own.heading, own.pitch, own.speedX, own.speedY)
	if now - own.lastSent >= Drones.SEND_INTERVAL then
		own.lastSent = now
		triggerServerEvent("drones:move", resourceRoot, own.x, own.y, own.z, own.heading, own.pitch)
	end
end

-- THE PICTURE

local function getCamera()
	return CamView.getDroneCam(own.x, own.y, own.z, own.heading, own.pitch)
end

local function drawBar(x, y, width, part, r, g, b)
	dxDrawRectangle(x - 2, y - 2, width + 4, 14, tocolor(0, 0, 0, 160))
	dxDrawRectangle(x, y, width * math.max(0, math.min(1, part)), 10, tocolor(r, g, b, 230))
end

local function drawCrosshair()
	local x, y, color = screenWidth / 2, screenHeight / 2, tocolor(255, 255, 255, 170)
	for _, side in ipairs({ -1, 1 }) do
		dxDrawLine(x + side * 8, y, x + side * 24, y, color, 2)
		dxDrawLine(x, y + side * 8, x, y + side * 24, color, 2)
	end
	local width, height = screenWidth * 0.17, screenHeight * 0.17
	for _, sideX in ipairs({ -1, 1 }) do
		for _, sideY in ipairs({ -1, 1 }) do
			local cornerX, cornerY = x + sideX * width, y + sideY * height
			dxDrawLine(cornerX, cornerY, cornerX - sideX * 30, cornerY, color, 2)
			dxDrawLine(cornerX, cornerY, cornerX, cornerY - sideY * 30, color, 2)
		end
	end
end

-- Gray lines over the picture, more of them with less signal
local function drawNoise(strength)
	for _ = 1, math.floor(strength * 45) do
		local y = math.random(0, screenHeight)
		dxDrawRectangle(math.random(-200, screenWidth), y, math.random(100, screenWidth), math.random(1, 4), tocolor(200, 200, 200, math.random(20, 90)))
	end
end

local function draw()
	local time = getRealTime()
	local clock = ("%02d/%02d/%04d %02d:%02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute, time.second)
	local distance = own.distance or 0
	if distance > Drones.WEAK_SIGNAL then
		drawNoise((distance - Drones.WEAK_SIGNAL) / (Drones.RANGE - Drones.WEAK_SIGNAL))
		CamView.drawText("WEAK SIGNAL - turn back", screenHeight * 0.3, 1.6, "center", 255, 90, 60)
	end
	CamView.drawTitle("LIVE", true, "LSPD DRONE", own.name, getZoneName(own.x, own.y, own.z), clock)
	drawCrosshair()

	local x, y, width = screenWidth - 230, screenHeight * 0.06, 200
	local isLow = own.battery <= 20
	CamView.drawText(("Battery %d%%"):format(math.floor(own.battery)), y, 1.2, "right", 255, isLow and 90 or 255, isLow and 60 or 255)
	drawBar(x, y + 24, width, own.battery / 100, isLow and 230 or 70, isLow and 60 or 200, 70)
	CamView.drawText("Signal", y + 44, 1.2, "right")
	drawBar(x, y + 68, width, 1 - distance / (Drones.RANGE * 1.05), 70, 160, 230)

	local height = own.z - (getGroundPosition(own.x, own.y, own.z) or 0)
	local speed = math.sqrt(own.speedX ^ 2 + own.speedY ^ 2 + own.speedZ ^ 2) * 3.6
	CamView.drawText(("Height %d m   Speed %d km/h   Distance %d m"):format(math.max(0, height), speed, distance), y + 90, 1.2, "right")
	CamView.drawText(VISIONS[own.vision][2] .. (own.isLightOn and "   Light on" or ""), y + 114, 1.2, "right")
	CamView.drawText("W A S D: fly  |  Space / Ctrl: up / down  |  Shift: faster  |  Mouse: look  |  Wheel: zoom", screenHeight - 74, 1.2, "center")
	CamView.drawText("Left click: searchlight  |  Right click: night and heat vision  |  Backspace: let it fly home", screenHeight - 50, 1.2, "center")
end

local function onMouseMove(_, _, x, y)
	-- Skip a few frames after a cursor was shown, or the view jumps.
	if isCursorShowing() or isMTAWindowActive() then
		own.skipFrames = 5
		return
	elseif own.skipFrames > 0 then
		own.skipFrames = own.skipFrames - 1
		return
	end
	local sensitivity = MOUSE_SENSITIVITY * CamView.getZoom()
	own.heading = (own.heading - (x - screenWidth / 2) * sensitivity) % 360
	own.pitch = math.max(Drones.MIN_PITCH, math.min(Drones.MAX_PITCH, own.pitch - (y - screenHeight / 2) * sensitivity))
end

local function toggleLight()
	if not isCursorShowing() then
		own.isLightOn = not own.isLightOn
		triggerServerEvent("drones:light", resourceRoot, own.isLightOn)
		playSoundFrontEnd(own.isLightOn and 32 or 33)
	end
end

local function changeVision()
	if not isCursorShowing() then
		own.vision = own.vision % #VISIONS + 1
		setCameraGoggleEffect(VISIONS[own.vision][1], false)
		playSoundFrontEnd(32)
	end
end

local function letGo()
	triggerServerEvent("drones:home", resourceRoot)
end

-- THE CONTROLS

local function release()
	if not own or not own.isControlled then
		return
	end
	own.isControlled = false
	own.homeHeight = own.z
	own.lastProgress = getTickCount()
	removeEventHandler("onClientCursorMove", root, onMouseMove)
	setCameraGoggleEffect("normal")
	Drones.lookFrom(nil)
	CamView.stop()
end

function Drones.stopOwn()
	if own then
		release()
		own = nil
		Drones.setOwn(nil)
		removeEventHandler("onClientPreRender", root, update)
	end
end

addEvent("drones:control", true)
addEventHandler("drones:control", resourceRoot, function(element, isNew, battery, name, home)
	if isNew or not own or own.element ~= element then
		Drones.stopOwn()
		local _, _, heading = getElementRotation(home and home.vehicle or localPlayer)
		own = { home = home }
		local x, y, z = getHome()
		own = {
			element = element, home = home, x = x, y = y, z = z + (home and 0.6 or 0.1), speedX = 0, speedY = 0, speedZ = 1.5, heading = heading, pitch = 0,
			lastTick = getTickCount(), lastSent = 0,
		}
		addEventHandler("onClientPreRender", root, update)
	end
	own.battery, own.name = battery, name
	own.isControlled, own.isStuck, own.hasArrived = true, false, nil
	own.vision, own.isLightOn, own.skipFrames, own.distance = 1, own.isLightOn or false, 5, 0
	CamView.start({
		getCamera = getCamera,
		draw = draw,
		fov = Drones.VIEW,
		keys = { mouse1 = toggleLight, mouse2 = changeVision, backspace = letGo },
	})
	Drones.setOwn(element)
	Drones.lookFrom(element)
	addEventHandler("onClientCursorMove", root, onMouseMove)
end)

-- Backspace, an empty battery, or something else took the controls away
addEvent("drones:release", true)
addEventHandler("drones:release", resourceRoot, release)

local function onEnd(element)
	if own and own.element == element then
		Drones.stopOwn()
	end
end

addEventHandler("drones:remove", resourceRoot, onEnd)
addEventHandler("drones:broken", resourceRoot, onEnd)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if own and own.isControlled then
		setCameraGoggleEffect("normal")
	end
end)
