--[[
	Looking through a body cam, a dash cam, a drone or the camera of a helicopter: the parts that the live view and the replay both use, and the live view.
]]

CamView = {}

local MIN_FIELD_OF_VIEW = 15
local ZOOM_STEP = 0.85 -- each wheel click narrows the view to 85%
local FAR = 100 -- where the camera looks, in metres in front of it

local CONTROLS = {
	"fire", "aim_weapon", "next_weapon", "previous_weapon", "forwards", "backwards", "left", "right",
	"zoom_in", "zoom_out", "change_camera", "jump", "sprint", "look_behind", "crouch", "action", "walk",
	"enter_exit", "enter_passenger",
}

local screenWidth, screenHeight = guiGetScreenSize()

local view = nil -- what is shown now, see CamView.start

-- WHERE A CAMERA IS
-- These return the position, and then the front and up directions, each as x, y and z.

-- The front seat of a kind of car, which the place of the dash cam depends on
local function getSeat(vehicle)
	local _, y, z = getVehicleDummyPosition(vehicle, "seat_front")
	return tonumber(y), tonumber(z)
end

-- axes are the right, front and up directions of the car
function CamView.getDashCam(vehicle, model, x, y, z, axes)
	local seatY, seatZ
	if vehicle then
		seatY, seatZ = getSeat(vehicle)
	end
	local forward, high = Cams.getDashPlace(model, seatY, seatZ)
	local front, up = axes[2], axes[3]
	return x + front[1] * forward + up[1] * high, y + front[2] * forward + up[2] * high, z + front[3] * forward + up[3] * high,
		front[1], front[2], front[3], up[1], up[2], up[3]
end

function CamView.getBodyCam(x, y, z, heading)
	heading = math.rad(heading)
	local frontX, frontY = -math.sin(heading), math.cos(heading)
	return x + frontX * Cams.BODY_FORWARD, y + frontY * Cams.BODY_FORWARD, z, frontX, frontY, 0, 0, 0, 1
end

-- The camera hangs below the drone. The place is the middle of the drone.
function CamView.getDroneCam(x, y, z, heading, pitch)
	return x, y, z - 0.15, Drones.getView(heading, pitch)
end

-- How far the camera is tilted to a side. MTA wants a positive number when it is tilted to the left.
local function getRoll(frontX, frontY, frontZ, upX, upY, upZ)
	local length = math.sqrt(frontX * frontX + frontY * frontY)
	if length < 0.001 then
		return 0
	end
	local rightX, rightY = frontY / length, -frontX / length
	-- "up" of a camera that is not tilted: right x front
	local straightX, straightY, straightZ = rightY * frontZ, -rightX * frontZ, rightX * frontY - rightY * frontX
	return math.deg(math.atan2(-(upX * rightX + upY * rightY), upX * straightX + upY * straightY + upZ * straightZ))
end

-- THE VIEW

local function updateCamera()
	local x, y, z, frontX, frontY, frontZ, upX, upY, upZ, fov = view.getCamera()
	if x and view then
		fov = fov and fov * CamView.getZoom() or view.fov
		setCameraMatrix(x, y, z, x + frontX * FAR, y + frontY * FAR, z + frontZ * FAR, getRoll(frontX, frontY, frontZ, upX, upY, upZ), fov)
	end
end

function CamView.drawText(text, y, scale, alignX, r, g, b)
	local left, right = 30, screenWidth - 30
	dxDrawText(text, left + 1, y + 1, right + 1, y + 1, tocolor(0, 0, 0, 220), scale, "default-bold", alignX)
	dxDrawText(text, left, y, right, y, tocolor(r or 255, g or 255, b or 255, 230), scale, "default-bold", alignX)
end

-- The corner with the red light, and the lines with the name and the place
function CamView.drawTitle(label, isBlinking, title, name, area, clock)
	local y = screenHeight * 0.06
	if not isBlinking or getTickCount() % 1200 < 800 then
		dxDrawCircle(40, y + 13, 8, 0, 360, tocolor(230, 30, 30, 255), tocolor(230, 30, 30, 255), 24, 1)
	end
	local text = label .. "   " .. title
	dxDrawText(text, 57, y + 1, screenWidth, y + 1, tocolor(0, 0, 0, 220), 1.5, "default-bold")
	dxDrawText(text, 56, y, screenWidth, y, tocolor(255, 255, 255, 230), 1.5, "default-bold")
	CamView.drawText(name, y + 30, 1.3, "left")
	CamView.drawText(area .. "   " .. clock, y + 54, 1.2, "left")
end

local function drawView()
	view.draw()
end

local function zoom(key)
	local factor = key == "mouse_wheel_up" and ZOOM_STEP or 1 / ZOOM_STEP
	view.fov = math.max(view.minFov or MIN_FIELD_OF_VIEW, math.min(view.startFov, view.fov * factor))
end

function CamView.zoom(direction)
	zoom(direction > 0 and "mouse_wheel_up" or "mouse_wheel_down")
end

local function onKey(key, state)
	-- They also work with the cursor on, or a player who has it on could not leave.
	if view and view.keys[key] and not isChatBoxInputActive() and not isConsoleActive() then
		view.keys[key](key, state)
	end
end

--[[
	Shows something in place of the normal camera, and takes the controls away. It needs
		getCamera	returns where the camera is, or nothing to leave it where it is. After that it can return another
					field of view, which the player can zoom into
		draw		draws the texts over it
		keys		{ [key] = function }
		fov			the field of view without zoom
		minFov		and with all of it, if it is not the usual one
		controls	more controls to take away, for somebody who drives
		isScreen	it's on the screen of a police computer, which draws everything and has its own keys
]]
function CamView.start(newView)
	CamView.stop()
	view = newView
	view.startFov = view.fov
	if view.isScreen then
		addEventHandler("onClientPreRender", root, updateCamera)
		return
	end
	view.keys.mouse_wheel_up, view.keys.mouse_wheel_down = zoom, zoom

	view.disabledControls = {}
	for _, controls in ipairs({ CONTROLS, view.controls or {} }) do
		for _, control in ipairs(controls) do
			if isControlEnabled(control) then
				table.insert(view.disabledControls, control)
				toggleControl(control, false)
			end
		end
	end
	setElementData(localPlayer, "exclusiveGUI", true, false)
	Cctv.hideCursor()
	for key in pairs(view.keys) do
		bindKey(key, "down", onKey)
	end
	addEventHandler("onClientPreRender", root, updateCamera)
	addEventHandler("onClientRender", root, drawView)
end

-- 1 without zoom, and smaller the more it is zoomed in
function CamView.getZoom()
	return view and view.fov / view.startFov or 1
end

-- The field of view now
function CamView.getView()
	return view and view.fov or 70
end

function CamView.isOnScreen()
	return view ~= nil and view.isScreen == true
end

function CamView.stop()
	if not view then
		return
	end
	removeEventHandler("onClientPreRender", root, updateCamera)
	if view.isScreen then
		view = nil
		setCameraTarget(localPlayer)
		return
	end
	removeEventHandler("onClientRender", root, drawView)
	for key in pairs(view.keys) do
		unbindKey(key, "down", onKey)
	end
	-- Only give back what the player had before, so a cuffed player stays cuffed.
	for _, control in ipairs(view.disabledControls) do
		toggleControl(control, true)
	end
	view = nil
	setCameraTarget(localPlayer)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

addEventHandler("onClientResourceStop", resourceRoot, CamView.stop)

-- LIVE

local live = nil -- { camera, place, isBody, title, name, area }

local function isHere(element)
	return isElement(element) and isElementStreamedIn(element)
end

local function getCarAxes(car)
	local matrix = getElementMatrix(car, false)
	return matrix and { matrix[1], matrix[2], matrix[3] }
end

local function getLiveCamera()
	local camera = live.camera
	local car = live.isBody and isElement(camera) and getPedOccupiedVehicle(camera) or camera
	live.isConnected = true
	if live.isDrone then
		local x, y, z, heading, pitch = Drones.getShown(camera)
		if x then
			return CamView.getDroneCam(x, y, z, heading, pitch)
		end
		live.isConnected = false
		return CamView.getDroneCam(live.place.x, live.place.y, live.place.z, live.place.rz, live.place.rx)
	elseif live.isBody and isHere(camera) and not isHere(getPedOccupiedVehicle(camera)) then
		local x, y, z = getPedBonePosition(camera, 3)
		local _, _, heading = getElementRotation(camera)
		return CamView.getBodyCam(x, y, z + 0.15, heading)
	elseif isHere(car) and getElementType(car) == "vehicle" then
		if HeliCam.getShown(car) then
			return HeliCam.getShown(car) -- what the operator sees
		end
		local axes = getCarAxes(car)
		if axes then
			local x, y, z = getElementPosition(car)
			return CamView.getDashCam(car, getElementModel(car), x, y, z, axes)
		end
	end

	-- Too far away: from here the server sends more, and the game loads what is around it.
	live.isConnected = false
	local place = live.place
	return CamView.getDashCam(nil, 0, place.x, place.y, place.z, Cctv.getAxes(place.rx, place.ry, place.rz))
end

local function drawLive()
	local time = getRealTime()
	local clock = ("%02d/%02d/%04d %02d:%02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute, time.second)
	CamView.drawTitle("LIVE", true, live.title, live.name, live.area, clock)
	if not live.isConnected then
		CamView.drawText("Connecting...", screenHeight * 0.45, 2, "center")
	end
	CamView.drawText("Wheel: zoom  |  Left / Right arrow: switch camera  |  Backspace: exit", screenHeight - 50, 1.2, "center")
end

local function switchCamera(key)
	triggerServerEvent("cams:switch", resourceRoot, key == "arrow_l" and -1 or 1)
end

addEvent("cams:startLive", true)
addEventHandler("cams:startLive", resourceRoot, function(info)
	live = info
	Drones.lookFrom(info.isDrone and info.camera or nil)
	CamView.start({
		getCamera = getLiveCamera,
		draw = drawLive,
		fov = info.isDrone and Drones.VIEW or info.isBody and Cams.BODY_VIEW or Cams.DASH_VIEW,
		isScreen = info.isScreen,
		keys = {
			arrow_l = switchCamera,
			arrow_r = switchCamera,
			backspace = function()
				triggerServerEvent("cams:stop", resourceRoot)
			end,
		},
	})
	if info.isScreen then
		Screen.tell({ title = info.title, name = info.name, area = info.area, camera = info.camera, canTurn = false })
	end
end)

-- Whether the car, officer or drone is already loaded
function CamView.isConnected()
	return live == nil or live.isConnected == true
end

addEvent("cams:place", true)
addEventHandler("cams:place", resourceRoot, function(camera, place)
	if live and live.camera == camera then
		live.place = place
	end
end)

addEvent("cams:stopLive", true)
addEventHandler("cams:stopLive", resourceRoot, function()
	if live then
		local isScreen = live.isScreen
		live = nil
		Drones.lookFrom(nil)
		CamView.stop()
		if isScreen then
			Screen.tell(false)
		end
	end
end)

-- THE OWN BODY CAM

local isBodyCamOn = false

local function drawBodyCam()
	if isPlayerMapVisible() or isMainMenuActive() then
		return
	end
	local x, y = screenWidth - 118, screenHeight * 0.4
	dxDrawRectangle(x, y, 106, 22, tocolor(0, 0, 0, 130))
	if getTickCount() % 2000 < 1400 then
		dxDrawCircle(x + 13, y + 11, 4, 0, 360, tocolor(230, 30, 30, 255), tocolor(230, 30, 30, 255), 16, 1)
	end
	dxDrawText("BODY CAM ON", x + 23, y, x + 104, y + 22, tocolor(235, 235, 235, 220), 1, "default", "left", "center")
end

addEvent("cams:bodyCam", true)
addEventHandler("cams:bodyCam", resourceRoot, function(isOn)
	if isOn and not isBodyCamOn then
		addEventHandler("onClientRender", root, drawBodyCam)
	elseif not isOn and isBodyCamOn then
		removeEventHandler("onClientRender", root, drawBodyCam)
	end
	isBodyCamOn = isOn
end)
