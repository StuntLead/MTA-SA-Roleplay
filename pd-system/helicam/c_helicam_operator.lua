--[[
	Looking through the camera of a helicopter, and keeping an eye on the target. The operator can close the camera and
	still be the one who follows the target, for example a pilot who is alone.
]]

local MOUSE_SENSITIVITY = 0.12
local LOCK_SPEED = 9 -- how fast the camera goes to the target, per second
local PICK_SHARE = 0.16 -- how far from the middle of the picture a target can be, compared to the width of the picture
local CHECK_INTERVAL = 100
local DUTY_INTERVAL = 1000

-- To read a plate, the car must look as near as without zoom from this distance, and not be seen from right above
local PLATE_DISTANCE = 30
local PLATE_SIDE = 0.25
local PLATE_TIME = 1500

local VISIONS = { { "normal", "Normal" }, { "nightvision", "Night vision" }, { "thermalvision", "Heat vision" } }

-- The controls of the helicopter, for a pilot who looks through the camera
local VEHICLE_CONTROLS = {
	"accelerate", "brake_reverse", "vehicle_left", "vehicle_right", "steer_forward", "steer_back", "handbrake", "horn", "sub_mission",
	"vehicle_fire", "vehicle_secondary_fire", "vehicle_look_left", "vehicle_look_right", "vehicle_look_behind", "vehicle_mouse_look",
	"special_control_left", "special_control_right", "special_control_up", "special_control_down",
}

local screenWidth, screenHeight = guiGetScreenSize()

--[[
	{ vehicle, heading, pitch, target, seenAt = ticks, isSeen, isLooking, vision, isPilot, plateProgress, isPlateSent,
		lastTick, lastCheck, lastSent, sentHeading, sentPitch, sentView, skipFrames }
]]
local own = nil

local isOfficer, dutyCheckedAt = false, nil

-- On duty at the LSPD
function HeliCam.isOfficer()
	local now = getTickCount()
	if not dutyCheckedAt or now - dutyCheckedAt > DUTY_INTERVAL then
		dutyCheckedAt = now
		isOfficer = tonumber(exports.factions:getCurrentFactionDuty(localPlayer) or nil) == HeliCam.FACTION
	end
	return isOfficer
end

-- Is the camera of this helicopter on the screen of this player as the operator?
function HeliCam.isOnScreen(vehicle)
	return own ~= nil and own.isLooking and own.vehicle == vehicle
end

function HeliCam.getOwnDirection()
	return own.heading, own.pitch
end

-- THE TARGET

local function setTarget(target, isLost)
	own.target = target or nil
	own.seenAt, own.isSeen, own.lastCheck = getTickCount(), target and true or false, 0
	own.plateProgress, own.isPlateSent = 0, false
	triggerServerEvent("helicam:lock", resourceRoot, target or false, isLost)
	playSoundFrontEnd(target and 40 or 41)
end

local function isHidden(element)
	return getElementAlpha(element) < 100 or getElementData(element, "reconx") -- a member of the staff who watches
end

local function isInSight(x, y, z, element)
	local targetX, targetY, targetZ = HeliCam.getTargetPoint(element)
	return isElementStreamedIn(element) and isLineOfSightClear(x, y, z, targetX, targetY, targetZ, true, false, false, true, false, true, false)
end

-- The car or person nearest to the middle of the picture
local function findTarget()
	local x, y, z = HeliCam.getLens(own.vehicle)
	local best, bestAngle = nil, CamView.getView() * PICK_SHARE
	local frontX, frontY, frontZ = Drones.getFront(own.heading, own.pitch)
	for _, kind in ipairs({ "vehicle", "player", "ped" }) do
		for _, element in ipairs(getElementsByType(kind, root, true)) do
			if element ~= own.vehicle and element ~= localPlayer and not isHidden(element) and (kind == "vehicle" or not getPedOccupiedVehicle(element)) then
				local targetX, targetY, targetZ = HeliCam.getTargetPoint(element)
				local distance = getDistanceBetweenPoints3D(x, y, z, targetX, targetY, targetZ)
				if distance > 1 and distance < HeliCam.LOCK_RANGE then
					local cosine = ((targetX - x) * frontX + (targetY - y) * frontY + (targetZ - z) * frontZ) / distance
					local angle = math.deg(math.acos(math.max(-1, math.min(1, cosine))))
					if angle < bestAngle and isInSight(x, y, z, element) then
						best, bestAngle = element, angle
					end
				end
			end
		end
	end
	return best
end

local function toggleLock()
	if isCursorShowing() then
		return
	elseif own.target then
		return setTarget(nil)
	end
	local target = findTarget()
	if target then
		setTarget(target)
	else
		playSoundFrontEnd(4)
		own.notice, own.noticeAt = "Nothing to follow in the middle of the picture", getTickCount()
	end
end

-- What keeps the camera from reading the plate now, or nil
local function getPlateProblem(x, y, z)
	local target = own.target
	local targetX, targetY, targetZ = HeliCam.getTargetPoint(target)
	local distance = getDistanceBetweenPoints3D(x, y, z, targetX, targetY, targetZ)
	local matrix = getElementMatrix(target, false)
	local side = ((x - targetX) * matrix[2][1] + (y - targetY) * matrix[2][2] + (z - targetZ) * matrix[2][3]) / distance
	if math.abs(side) < PLATE_SIDE then
		return "not visible from this side"
	elseif distance * math.tan(math.rad(CamView.getView() / 2)) / math.tan(math.rad(HeliCam.VIEW / 2)) > PLATE_DISTANCE then
		return "zoom in to read it"
	end
end

local function readPlate(x, y, z, seconds)
	own.plateProblem = nil
	if own.isPlateSent or getElementType(own.target) ~= "vehicle" then
		return
	end
	own.plateProblem = getPlateProblem(x, y, z)
	if own.plateProblem then
		own.plateProgress = 0
		return
	end
	own.plateProgress = own.plateProgress + seconds * 1000 / PLATE_TIME
	if own.plateProgress >= 1 then
		own.isPlateSent = true
		triggerServerEvent("helicam:plate", resourceRoot)
		playSoundFrontEnd(43)
	end
end

local function updateTarget(now, seconds)
	if not isElement(own.target) then
		return setTarget(nil)
	end
	local car = getElementType(own.target) ~= "vehicle" and getPedOccupiedVehicle(own.target)
	if car then
		return setTarget(car ~= own.vehicle and car or nil) -- they got into it
	end
	local x, y, z = HeliCam.getLens(own.vehicle)
	if now - own.lastCheck >= CHECK_INTERVAL then
		own.lastCheck = now
		local distance = getDistanceBetweenPoints3D(x, y, z, HeliCam.getTargetPoint(own.target))
		own.isSeen = distance < HeliCam.LOCK_RANGE + 20 and isInSight(x, y, z, own.target)
		if own.isSeen then
			own.seenAt = now
		elseif now - own.seenAt > HeliCam.LOST_TIME then
			own.notice, own.noticeAt = "Target lost", now
			return setTarget(nil, true)
		end
	end
	if own.isLooking and isElementStreamedIn(own.target) then
		local heading, pitch = HeliCam.getDirection(x, y, z, HeliCam.getTargetPoint(own.target))
		local part = 1 - math.exp(-LOCK_SPEED * seconds)
		own.heading = HeliCam.turn(own.heading, heading, part)
		own.pitch = math.max(HeliCam.MIN_PITCH, math.min(HeliCam.MAX_PITCH, own.pitch + (pitch - own.pitch) * part))
		if own.isSeen then
			readPlate(x, y, z, seconds)
		end
	end
end

-- UPDATING

local function sendDirection(now)
	local view = CamView.getView()
	if now - own.lastSent < HeliCam.SEND_INTERVAL
		or math.abs(own.heading - own.sentHeading) < 0.1 and math.abs(own.pitch - own.sentPitch) < 0.1 and view == own.sentView then
		return
	end
	own.lastSent, own.sentHeading, own.sentPitch, own.sentView = now, own.heading, own.pitch, view
	triggerServerEvent("helicam:aim", resourceRoot, own.heading, own.pitch, view)
end

local function update()
	if not isElement(own.vehicle) or getPedOccupiedVehicle(localPlayer) ~= own.vehicle or isPedDead(localPlayer) then
		return HeliCam.stop()
	end
	local now = getTickCount()
	local seconds = math.min(0.25, (now - own.lastTick) / 1000)
	own.lastTick = now
	if own.target then
		updateTarget(now, seconds)
	end
	if own.isLooking then
		if own.isPilot then
			local problem = HeliPilot.update(seconds, own.vehicle, own.heading, own.target, own.isSeen)
			if problem then
				outputChatBox(problem, 255, 0, 0)
				HeliCam.closeCamera() -- at once, the pilot needs the controls
				return triggerServerEvent("helicam:close", resourceRoot)
			end
		end
		sendDirection(now)
	end
end

-- THE PICTURE

local function getCamera()
	if not isElement(own.vehicle) then
		return
	end
	local x, y, z = HeliCam.getLens(own.vehicle)
	return x, y, z, Drones.getView(own.heading, own.pitch)
end

local function drawCrosshair()
	local x, y, color = screenWidth / 2, screenHeight / 2, tocolor(255, 255, 255, 170)
	for _, side in ipairs({ -1, 1 }) do
		dxDrawLine(x + side * 10, y, x + side * 34, y, color, 2)
		dxDrawLine(x, y + side * 10, x, y + side * 34, color, 2)
	end
end

-- A strip with the directions of the sky, at the top
local function drawCompass()
	local width, y = screenWidth * 0.3, screenHeight * 0.03
	local middle = screenWidth / 2
	for heading = 0, 345, 15 do
		local side = (heading - own.heading + 180) % 360 - 180
		if math.abs(side) < 60 then
			local x = middle - side / 60 * width / 2
			local isNamed = heading % 45 == 0
			dxDrawLine(x, y, x, y + (isNamed and 10 or 5), tocolor(255, 255, 255, 190), 1)
			if isNamed then
				local name = HeliCam.getDirectionName(heading):gsub("(%l)%l*%-?(%l?)%l*", "%1%2"):upper()
				dxDrawText(name, x - 20, y + 12, x + 20, y + 28, tocolor(255, 255, 255, 220), 1, "default-bold", "center")
			end
		end
	end
	dxDrawLine(middle, y - 6, middle, y + 14, tocolor(255, 80, 80, 230), 2)
end

local function getPlateText(heli)
	local known = HeliCam.describePlate(heli)
	if known then
		return known
	elseif not own.isSeen then
		return "-"
	elseif own.plateProblem then
		return own.plateProblem
	end
	return ("reading... %d%%"):format(math.min(1, own.plateProgress) * 100)
end

local function countPeople(vehicle)
	local amount = 0
	for _ in pairs(getVehicleOccupants(vehicle) or {}) do
		amount = amount + 1
	end
	return amount
end

local function drawTargetInfo(heli)
	local y = screenHeight * 0.72
	if own.isSeen or getTickCount() % 600 < 300 then
		HeliCam.drawTarget(own.target, own.isSeen and 230 or 120)
	end
	CamView.drawText(own.isSeen and "TARGET LOCKED" or "TARGET HIDDEN", y, 1.4, "center", 255, own.isSeen and 90 or 200, own.isSeen and 80 or 0)
	CamView.drawText(HeliCam.describe(own.vehicle, heli), y + 26, 1.3, "center")
	if getElementType(own.target) == "vehicle" then
		CamView.drawText("Plate   " .. getPlateText(heli), y + 50, 1.2, "center", 255, heli.wanted and 90 or 255, heli.wanted and 60 or 255)
		if VISIONS[own.vision][1] == "thermalvision" and own.isSeen then
			local amount = countPeople(own.target)
			CamView.drawText(amount == 0 and "Nobody inside" or amount == 1 and "1 person inside" or amount .. " people inside", y + 72, 1.2, "center")
		end
	end
end

local function draw()
	local vehicle = own.vehicle
	local heli = HeliCam.getState(vehicle)
	if not heli or not isElement(vehicle) then
		return
	end
	local time = getRealTime()
	local clock = ("%02d/%02d/%04d %02d:%02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute, time.second)
	local x, y, z = getElementPosition(vehicle)
	CamView.drawTitle("LIVE", true, "LSPD HELICOPTER", getPlayerName(localPlayer):gsub("_", " "), getZoneName(x, y, z), clock)
	drawCompass()
	drawCrosshair()
	if isElement(own.target) and heli.target == own.target then
		drawTargetInfo(heli)
	elseif own.notice and getTickCount() - own.noticeAt < 2500 then
		CamView.drawText(own.notice, screenHeight * 0.72, 1.4, "center", 255, 200, 0)
	end

	local top = screenHeight * 0.06
	local ground = getGroundPosition(x, y, z) or 0
	CamView.drawText(("Height %d m   Speed %d km/h"):format(math.max(0, z - ground), HeliCam.getSpeed(vehicle)), top, 1.2, "right")
	CamView.drawText(("Zoom %.1fx   %s%s"):format(HeliCam.VIEW / CamView.getView(), VISIONS[own.vision][2], heli.isLightOn and "   Light on" or ""), top + 24, 1.2, "right")
	if own.isPilot then
		CamView.drawText("Autopilot   " .. HeliPilot.getStatus(), top + 48, 1.2, "right", 150, 220, 255)
		CamView.drawText("W A S D: fly  |  Space / Ctrl: up / down  |  Shift: faster", screenHeight - 98, 1.2, "center", 150, 220, 255)
	end
	CamView.drawText("Mouse: look  |  Wheel: zoom  |  Left click: lock or let go of a target  |  Right click: night and heat vision", screenHeight - 74, 1.2, "center")
	CamView.drawText("E: searchlight  |  Backspace: close the camera", screenHeight - 50, 1.2, "center")
end

local function onMouseMove(_, _, x, y)
	-- Skip a few frames after a cursor was shown, or the view jumps.
	if isCursorShowing() or isMTAWindowActive() then
		own.skipFrames = 5
		return
	elseif own.skipFrames > 0 then
		own.skipFrames = own.skipFrames - 1
		return
	elseif own.target then
		return -- the camera follows it
	end
	local sensitivity = MOUSE_SENSITIVITY * CamView.getZoom()
	own.heading = (own.heading - (x - screenWidth / 2) * sensitivity) % 360
	own.pitch = math.max(HeliCam.MIN_PITCH, math.min(HeliCam.MAX_PITCH, own.pitch - (y - screenHeight / 2) * sensitivity))
end

local function toggleLight()
	local heli = HeliCam.getState(own.vehicle)
	if heli and not isCursorShowing() then
		triggerServerEvent("helicam:light", resourceRoot, not heli.isLightOn)
		playSoundFrontEnd(heli.isLightOn and 33 or 32)
	end
end

local function changeVision()
	if not isCursorShowing() then
		own.vision = own.vision % #VISIONS + 1
		setCameraGoggleEffect(VISIONS[own.vision][1], false)
		playSoundFrontEnd(32)
	end
end

local function askToggle()
	triggerServerEvent("helicam:toggle", resourceRoot)
end

local function askClose()
	triggerServerEvent("helicam:close", resourceRoot)
end

-- OPENING AND CLOSING

function HeliCam.closeCamera()
	if not own or not own.isLooking then
		return
	end
	own.isLooking = false
	if own.isPilot then
		HeliPilot.stop()
	end
	removeEventHandler("onClientCursorMove", root, onMouseMove)
	setCameraGoggleEffect("normal")
	setElementData(localPlayer, "helicam", false, false) -- realism shows its own names of cars and people again
	CamView.stop()
end

-- Not the operator anymore
function HeliCam.stop()
	if own then
		HeliCam.closeCamera()
		own = nil
		removeEventHandler("onClientPreRender", root, update)
	end
end

addEvent("helicam:open", true)
addEventHandler("helicam:open", resourceRoot, function(vehicle, heading, pitch, target)
	HeliCam.stop()
	if not isElement(vehicle) or getPedOccupiedVehicle(localPlayer) ~= vehicle then
		return
	end
	local now = getTickCount()
	own = {
		vehicle = vehicle, heading = heading, pitch = pitch, isLooking = true, vision = 1, skipFrames = 5,
		isPilot = getVehicleOccupant(vehicle, 0) == localPlayer,
		target = isElement(target) and target or nil, seenAt = now, isSeen = true, plateProgress = 0,
		lastTick = now, lastCheck = 0, lastSent = 0, sentHeading = heading, sentPitch = pitch, sentView = 0,
	}
	local heli = HeliCam.getState(vehicle)
	own.isPlateSent = heli ~= nil and heli.plate ~= nil
	addEventHandler("onClientPreRender", root, update, true, "high") -- before the camera takes its place
	CamView.start({
		getCamera = getCamera,
		draw = draw,
		fov = HeliCam.VIEW,
		minFov = HeliCam.MIN_VIEW,
		controls = VEHICLE_CONTROLS,
		keys = { mouse1 = toggleLock, mouse2 = changeVision, e = toggleLight, backspace = askClose },
	})
	setElementData(localPlayer, "helicam", true, false)
	addEventHandler("onClientCursorMove", root, onMouseMove)
	if own.isPilot then
		HeliPilot.start(vehicle)
	end
end)

addEvent("helicam:close", true)
addEventHandler("helicam:close", resourceRoot, function()
	if own and not own.target then
		return HeliCam.stop()
	end
	HeliCam.closeCamera()
end)

addEvent("helicam:end", true)
addEventHandler("helicam:end", resourceRoot, HeliCam.stop)

-- The server doesn't allow this target, or it is gone
addEvent("helicam:unlock", true)
addEventHandler("helicam:unlock", resourceRoot, function()
	if own then
		own.target, own.isSeen = nil, false
	end
end)

-- The key works in a helicopter of the LSPD, also to close the camera.
bindKey(HeliCam.KEY, "down", function()
	if not isChatBoxInputActive() and not isConsoleActive() and not isCursorShowing() and HeliCam.isIn(getPedOccupiedVehicle(localPlayer)) then
		askToggle()
	end
end)

-- From the right-click menu of the helicopter (vehicle/c_vehicle_rightclick.lua)
addEvent("helicam:menu", false)
addEventHandler("helicam:menu", localPlayer, askToggle)

addEventHandler("onClientPlayerVehicleEnter", localPlayer, function(vehicle)
	if HeliCam.isIn(vehicle) and HeliCam.isOfficer() then
		outputChatBox("Press " .. HeliCam.KEY:upper() .. " for the camera of the helicopter.", 255, 194, 14)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if own and own.isLooking then
		setCameraGoggleEffect("normal")
		setElementData(localPlayer, "helicam", false, false)
	end
end)
