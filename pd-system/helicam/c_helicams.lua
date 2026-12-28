--[[
	The helicopter cameras as everyone sees them: the searchlight, the target on the screen of the crew, and the place of
	the target on the maps of the officers. What the operator does is in c_helicam_operator.lua.
]]

local LIGHT_RIGHT = 0.6 -- metres next to the camera, or the operator would look through the beam
local LIGHT_DOWN = 0.05
local FOLLOW = 9 -- how fast the shown direction goes to the one from the server, per second
local TRACK_TIME = 4000 -- without news from the server
local BLIP_COLORS = { { 255, 50, 50 }, { 70, 130, 255 } } -- it changes between them
local BLIP_TIME = 500
local LOST_COLOR = { 255, 200, 0 }
local DIRECTIONS = { "north", "north-west", "west", "south-west", "south", "south-east", "east", "north-east" }

local screenWidth, screenHeight = guiGetScreenSize()

local helis = {} -- [vehicle] = the state from the server, and shownHeading, shownPitch, beam, spot, lamp
local tracks = {} -- [vehicle] = { blip, x, y, z, toX, toY, toZ, tick, endsAt = when it was lost }
local lastTick = 0

local function destroy(element)
	if isElement(element) then
		destroyElement(element)
	end
end

-- PLACES AND DIRECTIONS

-- A point of the helicopter in the world
local function getPoint(vehicle, right, forward, up)
	local matrix = getElementMatrix(vehicle, false)
	return matrix[4][1] + matrix[1][1] * right + matrix[2][1] * forward + matrix[3][1] * up,
		matrix[4][2] + matrix[1][2] * right + matrix[2][2] * forward + matrix[3][2] * up,
		matrix[4][3] + matrix[1][3] * right + matrix[2][3] * forward + matrix[3][3] * up
end

function HeliCam.getLens(vehicle)
	local forward, up = HeliCam.getPlace(getElementModel(vehicle))
	return getPoint(vehicle, 0, forward, up)
end

-- What the camera looks at on a target
function HeliCam.getTargetPoint(target)
	local x, y, z = getElementPosition(target)
	return x, y, z + (getElementType(target) == "vehicle" and 0.1 or 0.2)
end

-- The heading and pitch from one point to another
function HeliCam.getDirection(x, y, z, toX, toY, toZ)
	local awayX, awayY, awayZ = toX - x, toY - y, toZ - z
	return math.deg(math.atan2(-awayX, awayY)) % 360, math.deg(math.atan2(awayZ, math.sqrt(awayX * awayX + awayY * awayY)))
end

function HeliCam.turn(from, to, part)
	return (from + ((to - from + 180) % 360 - 180) * part) % 360
end

-- "north" for 0 degrees, "west" for 90
function HeliCam.getDirectionName(heading)
	return DIRECTIONS[math.floor(heading % 360 / 45 + 0.5) % 8 + 1]
end

function HeliCam.getSpeed(element)
	local x, y, z = getElementVelocity(element)
	return math.sqrt(x * x + y * y + z * z) * 180
end

-- The vehicle for somebody who sits in one
function HeliCam.getVelocityElement(target)
	return getElementType(target) ~= "vehicle" and getPedOccupiedVehicle(target) or target
end

-- Where the camera and the light of a helicopter point now
local function getWantedDirection(vehicle, heli)
	if isElement(heli.target) and isElementStreamedIn(heli.target) then
		local x, y, z = HeliCam.getLens(vehicle)
		return HeliCam.getDirection(x, y, z, HeliCam.getTargetPoint(heli.target))
	elseif heli.isLooking then
		return heli.heading, heli.pitch
	end
	local _, _, heading = getElementRotation(vehicle)
	return heading, HeliCam.LIGHT_PITCH
end

-- THE SEARCHLIGHT

local function removeLight(heli)
	destroy(heli.beam)
	destroy(heli.spot)
	destroy(heli.lamp)
	heli.beam, heli.spot, heli.lamp = nil, nil, nil
end

local function updateLight(vehicle, heli)
	local forward, up = HeliCam.getPlace(getElementModel(vehicle))
	if not heli.isLightOn or not forward then
		return removeLight(heli)
	end
	local x, y, z = getPoint(vehicle, LIGHT_RIGHT, forward, up - LIGHT_DOWN)
	local frontX, frontY, frontZ = Drones.getFront(heli.shownHeading, heli.shownPitch)
	local range = HeliCam.LIGHT_RANGE
	local endX, endY, endZ = x + frontX * range, y + frontY * range, z + frontZ * range
	local isHit, hitX, hitY, hitZ = processLineOfSight(x, y, z, endX, endY, endZ, true, true, true, true, false, false, false, false, vehicle)
	if isHit then
		endX, endY, endZ = hitX, hitY, hitZ
	end
	local radius = 0.8 + getDistanceBetweenPoints3D(x, y, z, endX, endY, endZ) * 0.07

	if not heli.beam then
		heli.beam = createSearchLight(x, y, z, endX, endY, endZ, 0.15, radius, true)
		heli.spot = createLight(0, endX, endY, endZ, radius * 2.2, 255, 250, 235)
		heli.lamp = createMarker(x, y, z, "corona", 0.9, 255, 250, 235, 170)
		attachElements(heli.lamp, vehicle, LIGHT_RIGHT, forward, up - LIGHT_DOWN)
		return
	end
	setSearchLightStartPosition(heli.beam, x, y, z)
	setSearchLightEndPosition(heli.beam, endX, endY, endZ)
	setSearchLightEndRadius(heli.beam, radius)
	-- a little in front of what it hits, or the light would be inside the wall
	setElementPosition(heli.spot, endX - frontX * 0.7, endY - frontY * 0.7, endZ - frontZ * 0.7 + 0.4)
	setLightRadius(heli.spot, isHit and radius * 2.2 or 0.1)
	setMarkerColor(heli.lamp, 255, 250, 235, HeliCam.isOnScreen(vehicle) and 0 or 170)
end

-- THE MAPS OF THE OFFICERS

local function removeTrack(vehicle)
	if tracks[vehicle] then
		destroy(tracks[vehicle].blip)
		tracks[vehicle] = nil
	end
end

local function updateTracks(now, seconds)
	local gone = {}
	for vehicle, track in pairs(tracks) do
		if track.endsAt and now > track.endsAt or not track.endsAt and now - track.tick > TRACK_TIME then
			gone[#gone + 1] = vehicle
		else
			local part = math.min(1, 3 * seconds)
			track.x, track.y, track.z = track.x + (track.toX - track.x) * part, track.y + (track.toY - track.y) * part, track.z + (track.toZ - track.z) * part
			setElementPosition(track.blip, track.x, track.y, track.z)
			local color = track.endsAt and LOST_COLOR or BLIP_COLORS[math.floor(now / BLIP_TIME) % 2 + 1]
			setBlipColor(track.blip, color[1], color[2], color[3], 255)
		end
	end
	for _, vehicle in ipairs(gone) do
		removeTrack(vehicle)
	end
end

addEvent("helicam:track", true)
addEventHandler("helicam:track", resourceRoot, function(vehicle, x, y, z, lostTime)
	if not x then
		return removeTrack(vehicle)
	end
	local now = getTickCount()
	local track = tracks[vehicle]
	if not track then
		track = { x = x, y = y, z = z, blip = createBlip(x, y, z, 0, 3, BLIP_COLORS[1][1], BLIP_COLORS[1][2], BLIP_COLORS[1][3], 255, 1000, 32767) }
		tracks[vehicle] = track
	end
	track.toX, track.toY, track.toZ, track.tick = x, y, z, now
	track.endsAt = lostTime and now + lostTime or nil
end)

-- THE SCREEN OF THE CREW

-- Corners around the target, and what is known about it
function HeliCam.drawTarget(target, alpha)
	local x, y, z = HeliCam.getTargetPoint(target)
	local centerX, centerY = getScreenFromWorldPosition(x, y, z, 0.1)
	if not centerX then
		return false
	end
	local cameraX, cameraY, cameraZ, _, _, _, _, view = getCameraMatrix()
	local distance = math.max(1, getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ))
	local size = (getElementRadius(target) or 1.5) / distance / math.tan(math.rad(math.max(1, view) / 2)) * screenWidth / 2
	size = math.max(16, math.min(screenHeight * 0.4, size * 1.1))
	local color, length = tocolor(255, 60, 60, alpha), math.max(6, size * 0.35)
	for _, sideX in ipairs({ -1, 1 }) do
		for _, sideY in ipairs({ -1, 1 }) do
			local cornerX, cornerY = centerX + sideX * size, centerY + sideY * size
			dxDrawLine(cornerX, cornerY, cornerX - sideX * length, cornerY, color, 2)
			dxDrawLine(cornerX, cornerY, cornerX, cornerY - sideY * length, color, 2)
		end
	end
	return true
end

-- "white Sultan   96 km/h north   210 m"
function HeliCam.describe(vehicle, heli)
	local target = heli.target
	local text = (heli.name or "target"):gsub("^%l", string.upper)
	if not isElementStreamedIn(target) then
		return text .. "   out of sight"
	end
	local speed = HeliCam.getSpeed(HeliCam.getVelocityElement(target))
	local x, y, z = getElementPosition(target)
	local distance = getDistanceBetweenPoints3D(x, y, z, getElementPosition(vehicle))
	if speed > 5 then
		local speedX, speedY = getElementVelocity(HeliCam.getVelocityElement(target))
		text = ("%s   %d km/h %s"):format(text, speed, HeliCam.getDirectionName(math.deg(math.atan2(-speedX, speedY))))
	else
		text = text .. "   standing still"
	end
	return ("%s   %d m"):format(text, distance)
end

function HeliCam.describePlate(heli)
	return heli.plate and heli.plate .. (heli.wanted and "   WANTED: " .. heli.wanted or "") or nil
end

-- Which way the pilot has to turn to see the target
local function getSide(vehicle, target)
	local x, y, z = getElementPosition(vehicle)
	local heading = HeliCam.getDirection(x, y, z, getElementPosition(target))
	local _, _, own = getElementRotation(vehicle)
	local side = (heading - own + 180) % 360 - 180
	if math.abs(side) < 20 then
		return "ahead"
	elseif math.abs(side) > 150 then
		return "behind you"
	end
	return side > 0 and "to the left" or "to the right"
end

local function drawCrew()
	local vehicle = getPedOccupiedVehicle(localPlayer)
	local heli = vehicle and helis[vehicle]
	if not heli or not isElement(heli.target) or HeliCam.isOnScreen(vehicle) or isPlayerMapVisible() or isMainMenuActive() or not HeliCam.isOfficer() then
		return
	end
	if isElementStreamedIn(heli.target) then
		HeliCam.drawTarget(heli.target, 200)
	end
	local y = screenHeight * 0.05
	CamView.drawText("TARGET   " .. HeliCam.describe(vehicle, heli) .. "   " .. getSide(vehicle, heli.target), y, 1.3, "center", 255, 215, 215)
	local plate = HeliCam.describePlate(heli)
	if plate then
		CamView.drawText("Plate   " .. plate, y + 22, 1.2, "center", 255, heli.wanted and 90 or 255, heli.wanted and 60 or 255)
	end
end

-- UPDATING

local isUpdating = false

local function update()
	local now = getTickCount()
	local seconds = math.min(0.25, (now - lastTick) / 1000)
	lastTick = now
	local gone = {}
	for vehicle, heli in pairs(helis) do
		if not isElement(vehicle) then
			gone[#gone + 1] = vehicle
		elseif not isElementStreamedIn(vehicle) then
			removeLight(heli)
		else
			local heading, pitch = getWantedDirection(vehicle, heli)
			local part = 1 - math.exp(-FOLLOW * seconds)
			heli.shownHeading = HeliCam.turn(heli.shownHeading, heading, part)
			heli.shownPitch = heli.shownPitch + (pitch - heli.shownPitch) * part
			if HeliCam.isOnScreen(vehicle) then
				heli.shownHeading, heli.shownPitch = HeliCam.getOwnDirection()
			end
			updateLight(vehicle, heli)
		end
	end
	for _, vehicle in ipairs(gone) do
		removeLight(helis[vehicle])
		helis[vehicle] = nil
	end
	updateTracks(now, seconds)
	if not next(helis) and not next(tracks) then
		isUpdating = false
		removeEventHandler("onClientPreRender", root, update)
		removeEventHandler("onClientRender", root, drawCrew)
	end
end

local function startUpdating()
	if not isUpdating then
		isUpdating = true
		lastTick = getTickCount()
		addEventHandler("onClientPreRender", root, update, true, "low") -- after the camera of the operator moved
		addEventHandler("onClientRender", root, drawCrew)
	end
end
addEventHandler("helicam:track", resourceRoot, startUpdating)

-- FOR THE OTHER SCRIPTS

function HeliCam.getState(vehicle)
	return helis[vehicle]
end

-- For officers who watch it live: where the camera is, its front and up, and the zoom. Nothing if nobody uses it.
function HeliCam.getShown(vehicle)
	local heli = helis[vehicle]
	if heli and heli.isLooking and isElementStreamedIn(vehicle) then
		local x, y, z = HeliCam.getLens(vehicle)
		local frontX, frontY, frontZ, upX, upY, upZ = Drones.getView(heli.shownHeading, heli.shownPitch)
		return x, y, z, frontX, frontY, frontZ, upX, upY, upZ, heli.view
	end
end

-- FROM THE SERVER

addEvent("helicam:state", true)
addEventHandler("helicam:state", resourceRoot, function(vehicle, state)
	if not isElement(vehicle) then
		return
	end
	local heli = helis[vehicle]
	if not heli then
		heli = { shownHeading = state.heading, shownPitch = state.pitch }
		helis[vehicle] = heli
	end
	for _, key in ipairs({ "operator", "isLooking", "heading", "pitch", "view", "isLightOn", "target", "name", "plate", "wanted" }) do
		heli[key] = state[key]
	end
	startUpdating()
end)

addEvent("helicam:aim", true)
addEventHandler("helicam:aim", resourceRoot, function(vehicle, heading, pitch, view)
	local heli = helis[vehicle]
	if heli then
		heli.heading, heli.pitch, heli.view = heading, pitch, view
	end
end)

addEvent("helicam:remove", true)
addEventHandler("helicam:remove", resourceRoot, function(vehicle)
	if helis[vehicle] then
		removeLight(helis[vehicle])
		helis[vehicle] = nil
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, heli in pairs(helis) do
		removeLight(heli)
	end
	for _, track in pairs(tracks) do
		destroy(track.blip)
	end
end)
