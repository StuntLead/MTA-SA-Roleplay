--[[
	The free camera of the map editor. The world around the camera loads by itself, however far it flies, while the
	character stays where it was.
]]

EditorCamera = {}

local SPEED, FAST_SPEED, SLOW_SPEED = 15, 60, 3 -- metres per second
local WHEEL_DISTANCE, FAST_WHEEL_DISTANCE = 3, 15 -- metres per notch
local LOOK_SPEED = 0.2 -- degrees per pixel

-- Where the keys go: forward, to the right, and up.
EditorCamera.KEYS = {
	w = { 1, 0, 0 },
	s = { -1, 0, 0 },
	d = { 0, 1, 0 },
	a = { 0, -1, 0 },
	e = { 0, 0, 1 },
	q = { 0, 0, -1 },
}

local screenWidth, screenHeight = guiGetScreenSize()

local camera

local function isHeld(left, right)
	return getKeyState(left) or getKeyState(right)
end

function EditorCamera.isShiftHeld()
	return isHeld("lshift", "rshift")
end

function EditorCamera.isCtrlHeld()
	return isHeld("lctrl", "rctrl")
end

function EditorCamera.isAltHeld()
	return isHeld("lalt", "ralt")
end

function EditorCamera.start()
	local x, y, z, lookX, lookY, lookZ = getCameraMatrix()
	lookX, lookY, lookZ = lookX - x, lookY - y, lookZ - z
	local length = math.sqrt(lookX * lookX + lookY * lookY + lookZ * lookZ)
	camera = {
		x = x, y = y, z = z,
		yaw = math.deg(math.atan2(-lookX, lookY)),
		pitch = length > 0 and math.deg(math.asin(lookZ / length)) or 0,
		speed = { 0, 0, 0 },
		pressed = {},
	}
end

function EditorCamera.stop()
	camera = nil
	setCameraTarget(localPlayer)
end

local function getDirections()
	local yaw, pitch = math.rad(camera.yaw), math.rad(camera.pitch)
	local forward = { -math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch) }
	return forward, { math.cos(yaw), math.sin(yaw), 0 }
end

local function move(x, y, z)
	local limit = MapEditor.MAX_POSITION
	camera.x = math.max(-limit, math.min(limit, camera.x + x))
	camera.y = math.max(-limit, math.min(limit, camera.y + y))
	camera.z = math.max(-limit, math.min(limit, camera.z + z))
end

-- Only pressing is bound, because that does nothing while the player is typing.
function EditorCamera.press(key)
	camera.pressed[key] = true
end

function EditorCamera.update(timeSlice)
	local seconds = math.min(timeSlice, 100) / 1000
	local ahead, aside, up = 0, 0, 0
	for key in pairs(camera.pressed) do
		if getKeyState(key) then
			local direction = EditorCamera.KEYS[key]
			ahead, aside, up = ahead + direction[1], aside + direction[2], up + direction[3]
		else
			camera.pressed[key] = nil
		end
	end

	local forward, right = getDirections()
	local length = math.sqrt(ahead * ahead + aside * aside + up * up)
	local speed = EditorCamera.isShiftHeld() and FAST_SPEED or EditorCamera.isAltHeld() and SLOW_SPEED or SPEED
	for index = 1, 3 do
		local wanted = forward[index] * ahead + right[index] * aside + (index == 3 and up or 0)
		wanted = length > 0 and wanted / length * speed or 0
		camera.speed[index] = camera.speed[index] + (wanted - camera.speed[index]) * math.min(1, seconds * 12)
	end
	move(camera.speed[1] * seconds, camera.speed[2] * seconds, camera.speed[3] * seconds)
	setCameraMatrix(camera.x, camera.y, camera.z, camera.x + forward[1], camera.y + forward[2], camera.z + forward[3])
end

function EditorCamera.zoom(notches)
	local forward = getDirections()
	local distance = notches * (EditorCamera.isShiftHeld() and FAST_WHEEL_DISTANCE or WHEEL_DISTANCE)
	move(forward[1] * distance, forward[2] * distance, forward[3] * distance)
end

-- Turns the camera with the cursor, every frame until stopLooking.
function EditorCamera.look(cursorX, cursorY)
	local last = camera.last
	if last then
		local x, y = cursorX - last[1], cursorY - last[2]
		-- A bigger jump is not the hand of the player but the cursor being put back in the middle.
		if math.abs(x) < screenWidth / 4 and math.abs(y) < screenHeight / 4 then
			camera.yaw = EditorMath.getShortAngle(camera.yaw - x * LOOK_SPEED)
			camera.pitch = math.max(-89, math.min(89, camera.pitch - y * LOOK_SPEED))
		end
	end
	camera.last = { cursorX, cursorY }

	local border = 40
	if cursorX < border or cursorY < border or cursorX > screenWidth - border or cursorY > screenHeight - border then
		setCursorPosition(screenWidth / 2, screenHeight / 2)
		camera.last = { screenWidth / 2, screenHeight / 2 }
	end
end

function EditorCamera.stopLooking()
	camera.last = nil
end

-- Puts the camera where it sees a point from a distance.
function EditorCamera.goTo(x, y, z, distance)
	camera.pitch = -25
	local forward = getDirections()
	camera.x, camera.y, camera.z = x - forward[1] * distance, y - forward[2] * distance, z - forward[3] * distance
	camera.speed = { 0, 0, 0 }
end

-- Where the camera is and which way the cursor points from there.
function EditorCamera.getRay(cursorX, cursorY)
	local x, y, z = getCameraMatrix()
	local aimX, aimY, aimZ = getWorldFromScreenPosition(cursorX, cursorY, 50)
	aimX, aimY, aimZ = aimX - x, aimY - y, aimZ - z
	local length = math.sqrt(aimX * aimX + aimY * aimY + aimZ * aimZ)
	return x, y, z, aimX / length, aimY / length, aimZ / length
end
