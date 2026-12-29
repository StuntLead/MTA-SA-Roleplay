--[[
	The desk in front of the screen wall.

	The game only has one camera, so it can't show the room and a camera somewhere else at the same time. When the operator
	chooses a camera, this makes a picture of the wall first. Then the game's camera goes to the other place, and here the
	picture of the wall is drawn over everything, with what the game shows now on the big screen of it.
]]

TruckWall = {}

local EYE = { 0, 3.15, 1.75 }
local BIG = { -1, 1.025, 1, 2.15 } -- left, bottom, right, top on the wall
local WALL_Y = 5.57
local CELLS = 8
local RATIO = 16 / 9
local SHARE_SIZE, SHARE_INTERVAL, SHARE_QUALITY, SHARE_SPEED = { 384, 216 }, 1000, 55, 90000
local MESSAGE_TIME = 5000
local MAST = { fov = 65, minFov = 7, minPitch = -85, maxPitch = 25, sendInterval = 250, reach = 280 }
local PICK_REACH = 70 -- pixels around the cursor to find somebody to follow

local screenWidth, screenHeight = guiGetScreenSize()
local seat, trailer = nil, nil
local shown = nil -- what is on the big screen: { title, name, area, id, camera or own, canTurn }
local own = nil -- the camera on the mast or in the interview room: { name, heading, pitch, fov, target, lastSent }
local isWaiting, isBig, isFlying = false, false, false
local message, messageSince = nil, 0
local wallPicture, live, shareTarget
local request = nil -- the camera to ask for as soon as there is a picture of the wall
local hasWallPicture = false
local rectangles = nil -- where the screens are: { big = { x, y, width, height }, cells = { ... } }
local lastShare = 0
local drag = nil

function TruckWall.isSeated()
	return seat ~= nil
end

local function ask(...)
	triggerServerEvent("truck:ask", resourceRoot, ...)
end

local function say(text)
	message, messageSince = text, getTickCount()
end

---- Where the screens are

local function getRectangle(left, bottom, right, top)
	local x, y, z = Truck.toRoom(left, WALL_Y, top)
	local screenX, screenY = getScreenFromWorldPosition(x, y, z, 2000)
	x, y, z = Truck.toRoom(right, WALL_Y, bottom)
	local screenRight, screenBottom = getScreenFromWorldPosition(x, y, z, 2000)
	if screenX and screenRight then
		return { x = screenX, y = screenY, width = screenRight - screenX, height = screenBottom - screenY }
	end
end

local function findRectangles()
	local found = { big = getRectangle(unpack(BIG)), cells = {} }
	for index = 1, CELLS do
		local side = index % 2 == 1 and -1 or 1
		local row = 3 - math.floor((index - 1) / 2)
		found.cells[index] = getRectangle(side * 1.32 - 0.235, 1.012 + row * 0.3, side * 1.32 + 0.235, 1.268 + row * 0.3)
	end
	if found.big and #found.cells == CELLS then
		rectangles = found
	end
end

---- The cameras of the truck itself

local function getMastEye()
	return Truck.toWorld(trailer, Truck.MAST[1], Truck.MAST[2], Truck.MAST_UP + Truck.EYE)
end

local function getDirection(heading, pitch)
	heading, pitch = math.rad(heading), math.rad(pitch)
	return -math.sin(heading) * math.cos(pitch), math.cos(heading) * math.cos(pitch), math.sin(pitch)
end

-- Turns to who or what it follows
local function follow()
	local x, y, z = getMastEye()
	if not isElement(own.target) or not isElementStreamedIn(own.target) or getDistanceBetweenPoints3D(x, y, z, getElementPosition(own.target)) > MAST.reach then
		own.target = nil
		return say("The camera lost what it followed.")
	end
	local toX, toY, toZ = getElementPosition(own.target)
	local flat = math.sqrt((toX - x) ^ 2 + (toY - y) ^ 2)
	local heading = math.deg(math.atan2(-(toX - x), toY - y))
	local pitch = math.deg(math.atan2(toZ - z, flat))
	local change = (heading - own.heading + 180) % 360 - 180
	own.heading = (own.heading + change * 0.15) % 360
	own.pitch = own.pitch + (pitch - own.pitch) * 0.15
end

local function moveOwnCamera()
	if own.name == "room" then
		local place = Truck.INTERVIEW_CAMERA
		local x, y, z = Truck.toRoom(place[1], place[2], place[3])
		local toX, toY, toZ = Truck.toRoom(place[4], place[5], place[6])
		return setCameraMatrix(x, y, z, toX, toY, toZ, 0, own.fov)
	elseif not isElement(trailer) then
		return
	elseif own.target then
		follow()
	end
	local x, y, z = getMastEye()
	local frontX, frontY, frontZ = getDirection(own.heading, own.pitch)
	x, y = x + frontX * 0.45, y + frontY * 0.45
	setCameraMatrix(x, y, z, x + frontX * 100, y + frontY * 100, z + frontZ * 100, 0, own.fov)
	local now = getTickCount()
	if now - own.lastSent > MAST.sendInterval and (own.sentHeading ~= own.heading or own.sentPitch ~= own.pitch) then
		own.lastSent, own.sentHeading, own.sentPitch = now, own.heading, own.pitch
		local _, _, rotation = getElementRotation(trailer)
		ask("eye", own.heading - rotation, own.pitch)
	end
end

local function turn(x, y)
	if own and own.name == "mast" then
		own.target = nil
		own.heading = (own.heading + x * own.fov) % 360
		own.pitch = math.max(MAST.minPitch, math.min(MAST.maxPitch, own.pitch + y * own.fov))
	elseif not own then
		turnPoliceCamera(x, y)
	end
end

local function zoom(direction)
	if own then
		local widest = own.name == "mast" and MAST.fov or 75
		own.fov = math.max(own.name == "mast" and MAST.minFov or 30, math.min(widest, own.fov * (direction > 0 and 1 / 1.15 or 1.15)))
	else
		zoomPoliceCamera(direction)
	end
end

-- The person or car next to a place on the real screen
local function pick(x, y)
	local best, distance
	for _, kind in ipairs({ "vehicle", "player", "ped" }) do
		for _, element in ipairs(getElementsByType(kind, root, true)) do
			local isPassenger = kind ~= "vehicle" and getPedOccupiedVehicle(element)
			if element ~= localPlayer and element ~= trailer and not isPassenger and getElementAlpha(element) > 0 then
				local elementX, elementY = getScreenFromWorldPosition(getElementPosition(element))
				local away = elementX and math.sqrt((elementX - x) ^ 2 + (elementY - y) ^ 2)
				if away and away < (distance or PICK_REACH) then
					best, distance = element, away
				end
			end
		end
	end
	return best
end

---- Choosing a camera

local function getValue(entry)
	return entry.own or entry.camera or entry.id
end

local function isShown(entry)
	return shown ~= nil and (entry.own and entry.own == shown.own or entry.camera and entry.camera == shown.camera or entry.id and entry.id == shown.id) and true or false
end

local function watch(entry)
	if isWaiting or not entry or isShown(entry) then
		return
	elseif not entry.isOn then
		return say(entry.name .. ": " .. entry.status)
	end
	isWaiting = getTickCount()
	if shown then
		ask("watch", getValue(entry))
	else
		request = getValue(entry) -- after the next picture of the wall
	end
end

local function switch(direction)
	local list, position = {}, 0
	for _, entry in ipairs((TruckRoom.getCameras())) do
		if entry.isOn or isShown(entry) then
			table.insert(list, entry)
			position = isShown(entry) and #list or position
		end
	end
	if #list > 1 then
		watch(list[(position - 1 + direction) % #list + 1])
	end
end

local function turnPage(direction)
	local page, pages = TruckRoom.getPage()
	ask("page", (page - 1 + direction) % pages + 1)
end

---- The picture for the others

local function getCut()
	local width, height = dxGetMaterialSize(live)
	local cutWidth, cutHeight = width, width / RATIO
	if cutHeight > height then
		cutWidth, cutHeight = height * RATIO, height
	end
	return (width - cutWidth) / 2, (height - cutHeight) / 2, cutWidth, cutHeight
end

local function drawLive(x, y, width, height)
	local cutX, cutY, cutWidth, cutHeight = getCut()
	dxDrawImageSection(x, y, width, height, cutX, cutY, cutWidth, cutHeight, live)
end

local function hasAudience()
	local isUp = (Truck.getState(trailer) or {}).up
	local x, y, z = getElementPosition(trailer)
	local dimension = Truck.DIMENSION + ((Truck.getState(trailer) or {}).id or 0)
	for _, player in ipairs(getElementsByType("player")) do
		if player ~= localPlayer then
			if getElementDimension(player) == dimension then
				return true
			elseif isUp and getElementDimension(player) == 0 and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < 35 then
				return true
			end
		end
	end
	return false
end

local function share()
	local now = getTickCount()
	if now - lastShare < SHARE_INTERVAL or not isElement(trailer) then
		return
	end
	lastShare = now
	if not hasAudience() then
		return
	end
	shareTarget = shareTarget or dxCreateRenderTarget(SHARE_SIZE[1], SHARE_SIZE[2])
	if not shareTarget then
		return
	end
	dxSetRenderTarget(shareTarget, true)
	drawLive(0, 0, SHARE_SIZE[1], SHARE_SIZE[2])
	dxSetRenderTarget()
	local pixels = dxGetTexturePixels(shareTarget)
	local picture = pixels and dxConvertPixels(pixels, "jpeg", SHARE_QUALITY)
	if picture then
		triggerLatentServerEvent("truck:picture", SHARE_SPEED, false, resourceRoot, picture)
	end
end

---- Drawing

local function toUnits(rectangle)
	local scale = TruckUI.getScale()
	return rectangle.x / scale, rectangle.y / scale, rectangle.width / scale, rectangle.height / scale
end

local function drawTitle(x, y, width)
	if not shown then
		return
	end
	TruckUI.box(x, y, width, 34, TruckUI.DARK, 160)
	if getTickCount() % 1200 < 800 then
		TruckUI.circle(x + 18, y + 17, 6, { 235, 50, 45 })
	end
	local time = getRealTime()
	TruckUI.text(shown.title .. "   " .. tostring(shown.name) .. "   " .. tostring(shown.area), x + 34, y, width - 140, 34, nil, 15)
	TruckUI.text(("%02d:%02d:%02d"):format(time.hour, time.minute, time.second), x + width - 110, y, 98, 34, nil, 15, "right")
	if own and own.target then
		TruckUI.text("FOLLOWING", x + 14, y + 38, 200, 28, TruckUI.GOLD, 15)
	end
end

local function drawHelp(width)
	local text = "1 - 8 or click: choose a camera  |  Q / E: other page  |  Backspace: get up"
	if shown then
		text = (shown.canTurn and "Drag: turn  |  " or "") .. (shown.own == "mast" and "Right click: follow somebody or a car  |  " or "")
			.. "Wheel: zoom  |  Arrows: other camera  |  Space: " .. (isBig and "back to the wall" or "bigger") .. "  |  Backspace: stop"
	end
	local page, pages = TruckRoom.getPage()
	TruckUI.box(0, 1020, width, 60, TruckUI.DARK, 225)
	TruckUI.text(text, 30, 1020, width - 260, 60, nil, 17)
	TruckUI.text("Page " .. page .. " of " .. pages, width - 220, 1020, 190, 60, TruckUI.GRAY, 17, "right")
	if message and getTickCount() - messageSince < MESSAGE_TIME then
		local textWidth = TruckUI.getTextWidth(message, 18) + 40
		TruckUI.box(width / 2 - textWidth / 2, 960, textWidth, 46, TruckUI.DARK, 235)
		TruckUI.text(message, width / 2 - textWidth / 2, 960, textWidth, 46, TruckUI.GOLD, 18, "center")
	end
end

local function addPictureArea(x, y, width, height)
	TruckUI.area(x, y, width, height, function(button, cursorX, cursorY)
		if button == "left" then
			drag = { x = cursorX, y = cursorY, width = width }
		elseif own and own.name == "mast" then
			-- from the picture to the real screen
			local cutX, cutY, cutWidth, cutHeight = getCut()
			local liveWidth, liveHeight = dxGetMaterialSize(live)
			local partX, partY = (cursorX - x) / width, (cursorY - y) / height
			local target = pick((cutX + partX * cutWidth) / liveWidth * screenWidth, (cutY + partY * cutHeight) / liveHeight * screenHeight)
			if target then
				own.target = target
				say("The camera follows " .. (getElementType(target) == "vehicle" and "the " .. getVehicleName(target) or "this person") .. ". Drag to stop it.")
			else
				own.target = nil
				say("There is nobody to follow. Right click on a person or a car.")
			end
		end
	end)
end

local function drawDesk(width)
	if isFlying then
		return
	end
	local isOverlay = hasWallPicture and rectangles and (shown or isWaiting)
	if isOverlay and shown and isBig and live then
		drawLive(0, 0, screenWidth, screenHeight)
		addPictureArea(0, 0, width, 1020)
		drawTitle(0, 0, width)
		return drawHelp(width)
	end
	if isOverlay then
		dxDrawImage(0, 0, screenWidth, screenHeight, wallPicture)
		local big = rectangles.big
		if shown and live then
			drawLive(big.x, big.y, big.width, big.height)
		else
			dxDrawRectangle(big.x, big.y, big.width, big.height, tocolor(6, 10, 18))
			local x, y, bigWidth, bigHeight = toUnits(big)
			TruckUI.text("Connecting...", x, y, bigWidth, bigHeight, TruckUI.GRAY, 24, "center")
		end
		local list = TruckRoom.getListPicture()
		for index, cell in ipairs(rectangles.cells) do
			if list then
				dxDrawImageSection(cell.x, cell.y, cell.width, cell.height, (index - 1) % 2 * 256, math.floor((index - 1) / 2) * 144, 256, 144, list)
			end
		end
	end
	if rectangles then
		if shown and live then
			local x, y, bigWidth, bigHeight = toUnits(rectangles.big)
			addPictureArea(x, y, bigWidth, bigHeight)
			drawTitle(x, y, bigWidth)
		end
		for index, cell in ipairs(rectangles.cells) do
			local entry = TruckRoom.getCell(index)
			local x, y, cellWidth, cellHeight = toUnits(cell)
			if entry then
				local isHovered = TruckUI.area(x, y, cellWidth, cellHeight, function()
					watch(entry)
				end)
				if isHovered or isShown(entry) then
					local color = isShown(entry) and TruckUI.GOLD or TruckUI.WHITE
					TruckUI.box(x, y, cellWidth, 3, color)
					TruckUI.box(x, y + cellHeight - 3, cellWidth, 3, color)
					TruckUI.box(x, y, 3, cellHeight, color)
					TruckUI.box(x + cellWidth - 3, y, 3, cellHeight, color)
				end
			end
		end
	end
	drawHelp(width)
end

---- The drone, on the right seat

local function drawDroneDesk(width)
	if isFlying then
		return
	end
	local left, top = width / 2 - 260, 740
	TruckUI.panel(left, top, 520, 210)
	TruckUI.text("Roof drone", left + 26, top + 14, 300, 40, nil, 23)
	local state = Truck.getState(trailer) or {}
	TruckUI.text(state.drone and "The drone stands on the roof." or "The drone is in the air, or a new one is on its way.", left + 26, top + 58, 470, 30, TruckUI.GRAY, 16)
	TruckUI.button("Take the controls", left + 26, top + 104, 290, 50, function() ask("drone") end, "main", 18)
	TruckUI.button("Get up", left + 336, top + 104, 158, 50, function() TruckUI.close() end)
	local text = message and getTickCount() - messageSince < MESSAGE_TIME and message or "It flies up to " .. Drones.RANGE .. " metres away, and lands on the roof by itself."
	TruckUI.text(text, left + 26, top + 162, 470, 36, TruckUI.GOLD, 14)
end

---- Keys

local function onKey(key)
	if isFlying then
		return "pass"
	elseif key == "backspace" or key == "escape" then
		if seat == 1 and (shown or isWaiting) then
			isBig, isWaiting, request = false, false, nil
			ask("watch", false)
			return true
		end
		return false -- closes it, and the player gets up
	elseif seat == 2 then
		return false
	end
	local number = tonumber(key)
	if number and number >= 1 and number <= CELLS then
		watch(TruckRoom.getCell(number))
	elseif key == "q" or key == "e" then
		turnPage(key == "q" and -1 or 1)
	elseif key == "space" and shown then
		isBig = not isBig
	elseif (key == "arrow_l" or key == "arrow_r") and shown then
		switch(key == "arrow_l" and -1 or 1)
	elseif (key == "mouse_wheel_up" or key == "mouse_wheel_down") and shown then
		zoom(key == "mouse_wheel_up" and 1 or -1)
	else
		return false
	end
	return true
end

---- Every frame

local function placeCamera()
	if not seat or shown or isFlying then
		if own then
			moveOwnCamera()
		end
		return
	end
	local x, y, z = Truck.toRoom(unpack(EYE))
	if seat == 2 then
		x = x + 0.35
	end
	setCameraMatrix(x, y, z, x, y + 10, z, 0, 70)
	if isWaiting and not request and getTickCount() - isWaiting > 8000 then
		isWaiting = false
	end
end

addEventHandler("onClientPreRender", root, function()
	if not seat then
		return
	end
	if drag then
		if getKeyState("mouse1") and isCursorShowing() then
			local x, y = TruckUI.getCursor()
			if x ~= drag.x or y ~= drag.y then
				turn((x - drag.x) / drag.width, (y - drag.y) / drag.width)
				drag.x, drag.y = x, y
			end
		else
			drag = nil
		end
	end
	placeCamera()
end, true, "low-5")

addEventHandler("onClientHUDRender", root, function()
	if seat ~= 1 then
		return
	end
	if shown then
		live = live or dxCreateScreenSource(math.min(1280, screenWidth), math.floor(math.min(1280, screenWidth) * screenHeight / screenWidth))
		if live then
			dxUpdateScreenSource(live, true)
			share()
		end
	elseif not isWaiting or request then
		findRectangles()
		if request then
			wallPicture = wallPicture or dxCreateScreenSource(screenWidth, screenHeight)
			if wallPicture then
				dxUpdateScreenSource(wallPicture, true)
				hasWallPicture = true
			end
			ask("watch", request)
			request = nil
		end
	end
end)

---- What is shown now

-- From cams/c_screen.lua for all cameras of the police, and from here for the own ones. info: nothing when it stopped
function TruckWall.onCamera(info)
	shown = info or nil
	if shown then
		isWaiting = false
	else
		own, drag = nil, nil
	end
end

addEvent("truck:view", true)
addEventHandler("truck:view", resourceRoot, function(name, vehicle)
	if not name then
		return TruckWall.onCamera(false)
	end
	trailer = vehicle or trailer
	local _, _, rotation = getElementRotation(trailer)
	local eye = getElementData(trailer, "command:eye") or { 0, 0 }
	own = { name = name, heading = (rotation + eye[1]) % 360, pitch = eye[2] == 0 and -12 or eye[2], fov = name == "mast" and Truck.MAST_FOV or 75, lastSent = 0 }
	TruckWall.onCamera({
		title = name == "mast" and "MAST" or "ROOM", name = name == "mast" and "Mast camera" or "Interview room", area = getZoneName(getElementPosition(trailer)),
		own = name, canTurn = name == "mast",
	})
end)

addEvent("truck:problem", true)
addEventHandler("truck:problem", resourceRoot, function(text)
	isWaiting, request = false, nil
	say(text)
end)

local function leaveSeat()
	if seat then
		seat, shown, own, request, drag = nil, nil, nil, nil, nil
		isWaiting, isBig, isFlying, hasWallPicture = false, false, false, false
		for _, texture in ipairs({ live or false, wallPicture or false, shareTarget or false }) do
			if isElement(texture) then
				destroyElement(texture)
			end
		end
		live, wallPicture, shareTarget = nil, nil, nil
		setCameraTarget(localPlayer)
	end
end

addEvent("truck:seat", true)
addEventHandler("truck:seat", resourceRoot, function(number, vehicle)
	leaveSeat()
	TruckUI.close()
	if not number then
		return
	end
	seat, trailer = number, vehicle
	message = nil
	TruckUI.open({
		draw = number == 1 and drawDesk or drawDroneDesk,
		key = onKey,
		close = function()
			if seat then
				leaveSeat()
				ask("standUp")
			end
		end,
	})
end)

-- While the pilot flies, drone/c_drone_pilot.lua has the whole screen and the mouse.
addEventHandler("drones:control", resourceRoot, function()
	if seat then
		isFlying = true
		showCursor(false)
	end
end)

addEventHandler("drones:release", resourceRoot, function()
	if seat and isFlying then
		isFlying = false
		showCursor(true)
	end
end)
