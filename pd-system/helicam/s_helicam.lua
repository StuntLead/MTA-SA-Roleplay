--[[
	The camera of the LSPD helicopters: who controls it, what it follows, and who has to know that.

	/helicam	LSPD on duty, in an LSPD helicopter: opens or closes the camera. The same as the key and the right-click menu.

	The players around a helicopter get its state, for the searchlight. All officers on duty get the place of the target.
]]

local STEP = 1000 -- milliseconds
local NEAR = 380 -- metres, who sees the light
local USE_WAIT = 400
local TELL_WAIT = 60000 -- before the officers hear about the same target again
local LAST_SEEN_TIME = 45000 -- how long the officers keep the place where a target was lost
local PLATE_TIME = 1000 -- a client can't read faster

--[[
	[vehicle] = {
		operator = player, isLooking = through the camera,
		heading, pitch, view = the last direction and zoom, isLightOn,
		target = element, name = what the officers call it, plate, wanted = why, isReading = the plate, lockedAt = ticks,
		viewers = { [player] = true }, told = { [target] = ticks }
	}
]]
local helis = {}
local lastUse = {} -- [player] = ticks

local function tell(player, message, isGood)
	outputChatBox(message, player, 255, isGood and 194 or 0, isGood and 14 or 0)
end

-- WHO HAS TO KNOW

local function getOfficers()
	local list = {}
	for _, player in ipairs(getElementsByType("player")) do
		if Cctv.canWatch(player) then
			list[#list + 1] = player
		end
	end
	return list
end

local function radio(message)
	for _, player in ipairs(getOfficers()) do
		outputChatBox("[AIR UNIT] " .. message, player, 120, 175, 255)
	end
end

-- The place of the target for the maps of the officers. Without a place it goes away.
local function sendTrack(vehicle, officers, x, y, z, lostTime)
	if #officers > 0 then
		triggerClientEvent(officers, "helicam:track", resourceRoot, vehicle, x, y, z, lostTime)
	end
end

local function getShown(heli)
	return {
		operator = heli.operator, isLooking = heli.isLooking, heading = heli.heading, pitch = heli.pitch, view = heli.view,
		isLightOn = heli.isLightOn, target = heli.target, name = heli.name, plate = heli.plate, wanted = heli.wanted,
	}
end

local function getViewers(heli, except)
	local list = {}
	for player in pairs(heli.viewers) do
		if isElement(player) and player ~= except then
			list[#list + 1] = player
		end
	end
	return list
end

local function send(vehicle, heli)
	local list = getViewers(heli)
	if #list > 0 then
		triggerClientEvent(list, "helicam:state", resourceRoot, vehicle, getShown(heli))
	end
end

local function isNear(player, vehicle)
	if getElementData(player, "loggedin") ~= 1 or getElementInterior(player) ~= getElementInterior(vehicle)
		or getElementDimension(player) ~= getElementDimension(vehicle) then
		return false
	end
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, getElementPosition(vehicle)) < NEAR
end

local function findViewers(vehicle, heli)
	for _, player in ipairs(getElementsByType("player")) do
		local isViewer = getPedOccupiedVehicle(player) == vehicle or isNear(player, vehicle) or Cams.isWatching(player, vehicle)
		if isViewer and not heli.viewers[player] then
			heli.viewers[player] = true
			triggerClientEvent(player, "helicam:state", resourceRoot, vehicle, getShown(heli))
		elseif not isViewer and heli.viewers[player] then
			heli.viewers[player] = nil
			triggerClientEvent(player, "helicam:remove", resourceRoot, vehicle)
		end
	end
end

-- THE TARGET

local function getTargetName(target)
	if getElementType(target) ~= "vehicle" then
		return "person on foot"
	end
	return getColorName(getVehicleColor(target)) .. " " .. exports.global:getVehicleName(target)
end

local function getArea(element)
	return exports.global:getElementZoneName(element) or "an unknown place"
end

-- isLost: they didn't let it go, but can't see it anymore
local function clearTarget(vehicle, heli, isLost)
	local target, name = heli.target, heli.name
	if not target then
		return
	end
	heli.target, heli.name, heli.plate, heli.wanted, heli.isReading = nil, nil, nil, nil, false
	local officers = getOfficers()
	if isLost and isElement(target) then
		local x, y, z = getElementPosition(target)
		sendTrack(vehicle, officers, x, y, z, LAST_SEEN_TIME)
		radio("Lost sight of the " .. name .. " at " .. getArea(target) .. ". The last place stays on your map for a moment.")
	else
		sendTrack(vehicle, officers)
	end
end

local function setTarget(player, vehicle, heli, target)
	local now = getTickCount()
	clearTarget(vehicle, heli)
	heli.target, heli.name, heli.lockedAt = target, getTargetName(target), now
	local x, y, z = getElementPosition(target)
	sendTrack(vehicle, getOfficers(), x, y, z)
	if now - (heli.told[target] or -TELL_WAIT) >= TELL_WAIT then
		heli.told[target] = now
		radio("Following a " .. heli.name .. " at " .. getArea(target) .. ". It is on your map.")
		exports.logs:dbLog(player, 4, { player, target }, "HELICOPTER CAMERA FOLLOWED A " .. heli.name)
	end
end

local function canFollow(vehicle, target)
	if not isElement(target) or target == vehicle then
		return false
	end
	local kind = getElementType(target)
	if kind ~= "vehicle" and kind ~= "player" and kind ~= "ped" then
		return false
	elseif getElementInterior(target) ~= getElementInterior(vehicle) or getElementDimension(target) ~= getElementDimension(vehicle) then
		return false
	end
	local x, y, z = getElementPosition(target)
	return getDistanceBetweenPoints3D(x, y, z, getElementPosition(vehicle)) < HeliCam.LOCK_RANGE + 60
end

-- Calls onFound with why the police looks for this car, or nil. The list of plates is in the MDC, only the database
-- knows which cars were reported as stolen.
local function findWantedReason(vehicle, plate, onFound)
	for _, entry in ipairs(exports.mdc:getANPRTable() or {}) do
		if entry[1] == plate then
			return onFound(tostring(entry[2]))
		end
	end
	local id = tonumber(getElementData(vehicle, "dbid"))
	if not id or id <= 0 then
		return onFound(nil)
	end
	dbQuery(function(query)
		local result = dbPoll(query, 0)
		onFound(result and result[1] and tonumber(result[1].stolen) == 1 and "reported as stolen" or nil)
	end, exports.mysql:getConn("mta"), "SELECT `stolen` FROM `vehicles` WHERE `id` = ?", id)
end

-- THE OPERATOR

local function isCrew(player, vehicle)
	return isElement(player) and not isPedDead(player) and getPedOccupiedVehicle(player) == vehicle and Cctv.canWatch(player)
end

local function removeOperator(vehicle, heli)
	local player = heli.operator
	if not player then
		return
	end
	heli.operator, heli.isLooking = nil, false
	if isElement(player) then
		triggerClientEvent(player, "helicam:end", resourceRoot)
	end
end

local function open(player)
	local vehicle = getPedOccupiedVehicle(player)
	if not vehicle or not HeliCam.isIn(vehicle) then
		return "You must sit in a helicopter of the LSPD to use its camera."
	elseif not Cctv.canWatch(player) then
		return "Only on-duty LSPD members can use the helicopter camera."
	elseif isPedDead(player) or isVehicleBlown(vehicle) then
		return "You can't use the camera now."
	end
	local heli = helis[vehicle]
	if heli and heli.isLooking and heli.operator ~= player and isCrew(heli.operator, vehicle) then
		return getPlayerName(heli.operator):gsub("_", " ") .. " is at the camera."
	end

	if not heli then
		local _, _, heading = getElementRotation(vehicle)
		heli = { heading = heading, pitch = -25, view = HeliCam.VIEW, isLightOn = false, viewers = {}, told = {} }
		helis[vehicle] = heli
	end
	if heli.operator ~= player then
		removeOperator(vehicle, heli)
	end
	heli.operator, heli.isLooking = player, true
	findViewers(vehicle, heli)
	send(vehicle, heli)
	triggerClientEvent(player, "helicam:open", resourceRoot, vehicle, heli.heading, heli.pitch, heli.target)
end

local function remove(vehicle)
	local heli = helis[vehicle]
	if not heli then
		return
	end
	removeOperator(vehicle, heli)
	clearTarget(vehicle, heli)
	helis[vehicle] = nil
	local list = getViewers(heli)
	if #list > 0 then
		triggerClientEvent(list, "helicam:remove", resourceRoot, vehicle)
	end
end

-- The helicopter that this player controls the camera of, and its state
local function getOwn(player)
	local vehicle = player and getPedOccupiedVehicle(player)
	local heli = vehicle and helis[vehicle]
	if heli and heli.operator == player then
		return vehicle, heli
	end
end

local function close(player)
	local vehicle, heli = getOwn(player)
	if heli and heli.isLooking then
		heli.isLooking = false
		triggerClientEvent(player, "helicam:close", resourceRoot)
		send(vehicle, heli)
		return true
	end
	return false
end

local function toggle(player)
	if getElementType(player) ~= "player" or getElementData(player, "loggedin") ~= 1 then
		return
	elseif getTickCount() - (lastUse[player] or -USE_WAIT) < USE_WAIT then
		return
	end
	lastUse[player] = getTickCount()
	local problem = not close(player) and open(player)
	if problem then
		tell(player, problem)
	end
end

addCommandHandler("helicam", function(player)
	toggle(player)
end, false, false)

addEvent("helicam:toggle", true)
addEventHandler("helicam:toggle", resourceRoot, function()
	if client then
		toggle(client)
	end
end)

addEvent("helicam:close", true)
addEventHandler("helicam:close", resourceRoot, function()
	close(client)
end)

-- FROM THE OPERATOR

local function isNumber(value)
	return type(value) == "number" and math.abs(value) < 100000 -- false for NaN as well
end

addEvent("helicam:aim", true)
addEventHandler("helicam:aim", resourceRoot, function(heading, pitch, view)
	local vehicle, heli = getOwn(client)
	if not heli or not heli.isLooking or not (isNumber(heading) and isNumber(pitch) and isNumber(view)) then
		return
	end
	heli.heading = heading % 360
	heli.pitch = math.max(HeliCam.MIN_PITCH, math.min(HeliCam.MAX_PITCH, pitch))
	heli.view = math.max(HeliCam.MIN_VIEW, math.min(HeliCam.VIEW, view))
	local list = getViewers(heli, client)
	if #list > 0 then
		triggerClientEvent(list, "helicam:aim", resourceRoot, vehicle, heli.heading, heli.pitch, heli.view)
	end
end)

addEvent("helicam:light", true)
addEventHandler("helicam:light", resourceRoot, function(isOn)
	local vehicle, heli = getOwn(client)
	if heli and heli.isLooking then
		heli.isLightOn = isOn == true
		send(vehicle, heli)
	end
end)

-- A car or a person, or false when the operator lets it go or lost it
addEvent("helicam:lock", true)
addEventHandler("helicam:lock", resourceRoot, function(target, isLost)
	local player = client
	local vehicle, heli = getOwn(player)
	if not heli then
		return
	end
	if not target then
		clearTarget(vehicle, heli, isLost == true)
	elseif not canFollow(vehicle, target) then
		clearTarget(vehicle, heli)
		triggerClientEvent(player, "helicam:unlock", resourceRoot)
	elseif target ~= heli.target then
		setTarget(player, vehicle, heli, target)
	end
	send(vehicle, heli)
end)

addEvent("helicam:plate", true)
addEventHandler("helicam:plate", resourceRoot, function()
	local vehicle, heli = getOwn(client)
	local target = heli and heli.target
	if not target or heli.plate or heli.isReading or not isElement(target) or getElementType(target) ~= "vehicle" or getTickCount() - heli.lockedAt < PLATE_TIME then
		return
	end
	local plate = getElementData(target, "plate")
	if not plate or tonumber(getElementData(target, "show_plate")) ~= 1 or not exports.vehicle:hasVehiclePlates(target) then
		heli.plate = "No plate"
		return send(vehicle, heli)
	end
	local lockedAt = heli.lockedAt
	heli.isReading = true
	findWantedReason(target, plate, function(reason)
		if helis[vehicle] ~= heli or heli.target ~= target or heli.lockedAt ~= lockedAt then
			return -- they follow something else already
		end
		heli.isReading = false
		heli.plate, heli.wanted = tostring(plate), reason
		send(vehicle, heli)
		if reason then
			radio("The plate " .. heli.plate .. " of the " .. heli.name .. " is wanted: " .. reason .. ".")
		else
			radio("The plate of the " .. heli.name .. " is " .. heli.plate .. ".")
		end
	end)
end)

-- WATCHING OVER IT

local function stepHeli(vehicle, heli, officers)
	if heli.operator and not isCrew(heli.operator, vehicle) then
		removeOperator(vehicle, heli)
		clearTarget(vehicle, heli) -- nobody can say anymore if it is in sight
		send(vehicle, heli)
	end
	findViewers(vehicle, heli)
	local target = heli.target
	if not target then
		return
	elseif not canFollow(vehicle, target) then
		clearTarget(vehicle, heli, true) -- it went into a building, or it doesn't exist anymore
		triggerClientEvent(heli.operator, "helicam:unlock", resourceRoot)
		return send(vehicle, heli)
	end
	local x, y, z = getElementPosition(target)
	sendTrack(vehicle, officers, x, y, z)
end

local function step()
	local list = {}
	for vehicle in pairs(helis) do
		list[#list + 1] = vehicle
	end
	if #list == 0 then
		return
	end
	local officers = getOfficers()
	for _, vehicle in ipairs(list) do
		if not isElement(vehicle) or isVehicleBlown(vehicle) or not HeliCam.isIn(vehicle) or not next(getVehicleOccupants(vehicle) or {}) then
			remove(vehicle)
		else
			stepHeli(vehicle, helis[vehicle], officers)
		end
	end
end

-- FOR THE CAMERAS OF THE LSPD

-- Does somebody look through this camera now?
function HeliCam.isInUse(vehicle)
	return helis[vehicle] ~= nil and helis[vehicle].isLooking == true
end

-- LOSING ACCESS AND CLEANING UP

local function leave(player)
	for vehicle, heli in pairs(helis) do
		if heli.operator == player then
			removeOperator(vehicle, heli)
			clearTarget(vehicle, heli)
			send(vehicle, heli)
		end
	end
end

addEventHandler("onPlayerVehicleExit", root, function()
	leave(source)
end)

addEventHandler("onPlayerWasted", root, function()
	leave(source)
end)

addEventHandler("onElementDataChange", root, function(key)
	if (key == "duty" or key == "faction" or key == "loggedin") and getElementType(source) == "player" and not Cctv.canWatch(source) then
		leave(source)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	for _, heli in pairs(helis) do
		heli.viewers[source] = nil
	end
	leave(source)
	lastUse[source] = nil
end)

addEventHandler("onElementDestroy", root, function()
	if helis[source] then
		remove(source)
	end
	for _, heli in pairs(helis) do
		heli.told[source] = nil
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(step, STEP, 0)
end)
