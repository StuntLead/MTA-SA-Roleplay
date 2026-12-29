--[[
	What the E key does at the command truck: the door, the work places in the room, and the drawer and the ladder behind the
	trailer. Officers in the truck also hear here that somebody knocks.
]]

local PROMPT_INTERVAL = 100
local KNOCK_TIME = Truck.KNOCK_TIME * 1000

local spot = nil -- { text, action, key } of the nearest place
local knock = nil -- { name, since }
local lastCheck = 0

-- Placing barriers: { kind = number, object, rotation }
local placing = nil

local function ask(...)
	triggerServerEvent("truck:ask", resourceRoot, ...)
end

local function isOfficer()
	return tonumber(exports.factions:getCurrentFactionDuty(localPlayer) or nil) == Truck.FACTION
end

local function isBusy()
	return TruckUI.isOpen() or TruckWall.isSeated() or isPedDead(localPlayer) or getPedOccupiedVehicle(localPlayer) or getElementData(localPlayer, "exclusiveGUI")
		or isCursorShowing() or isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive()
end

---- In the room

local ROOM_SPOTS = {
	{ 1.05, 0, 1.0, "Go out", function() ask("leave") end },
	{ -0.75, 3.75, 0.95, "Sit down at the camera wall", function() ask("sit", 1) end, true },
	{ 0.75, 3.75, 0.95, "Sit down at the drone", function() ask("sit", 2) end, true },
	{ 0.45, 2.1, 1.0, "911 desk", function() TruckWindows.openDesk() end, true },
	{ -0.5, 1.2, 1.35, "Map table", function() TruckMap.open() end, true },
	{ 0.45, -1.9, 1.05, "Red phone", function() TruckWindows.openPhone() end, true },
	{ -0.55, -2.1, 0.95, "Equipment", function() TruckWindows.openRack() end, true },
	{ 1, -2.75, 0.75, "Open or close the interview room", function() ask("interviewDoor") end, true },
	{ 1, -3.85, 0.8, "Open or close the interview room", function() ask("interviewDoor") end, true },
	{ -0.35, -4.45, 1.5, "Start or stop the recorder", function() ask("record") end, true },
}

local function findRoomSpot()
	local x, y = getElementPosition(localPlayer)
	x, y = x - Truck.ROOM[1], y - Truck.ROOM[2]
	local officer = isOfficer()
	local best, distance
	for _, entry in ipairs(ROOM_SPOTS) do
		local away = getDistanceBetweenPoints2D(x, y, entry[1], entry[2]) / entry[3]
		local isSameSide = (y < Truck.INTERVIEW_Y) == (entry[2] < Truck.INTERVIEW_Y)
		if away < 1 and away < (distance or 1) and isSameSide and (officer or not entry[6]) then
			best, distance = { text = entry[4], action = entry[5] }, away
		end
	end
	return best
end

---- On the street

local function findBarrier()
	local x, y, z = getElementPosition(localPlayer)
	local best, distance
	for _, object in ipairs(getElementsByType("object", root, true)) do
		if getElementData(object, "command:barrier") then
			local away = getDistanceBetweenPoints3D(x, y, z, getElementPosition(object))
			if away < (distance or 2) then
				best, distance = object, away
			end
		end
	end
	return best
end

local function stopPlacing()
	if placing then
		if isElement(placing.object) then
			destroyElement(placing.object)
		end
		placing = nil
	end
end

local function choose(number)
	stopPlacing()
	local kind = Truck.BARRIERS[number]
	local x, y, z = getElementPosition(localPlayer)
	local object = createObject(kind.isTape and TruckOutside.getModel("ct_tape") or kind.model, x, y, z)
	setElementCollisionsEnabled(object, false)
	setElementAlpha(object, 160)
	placing = { kind = number, object = object, rotation = 0 }
end

local function movePlacing()
	local kind = Truck.BARRIERS[placing.kind]
	local x, y, z = getElementPosition(localPlayer)
	local _, _, heading = getElementRotation(localPlayer)
	local angle = math.rad(heading)
	local away = kind.isTape and 2 or 1.5
	x, y = x - math.sin(angle) * away, y + math.cos(angle) * away
	local ground = getGroundPosition(x, y, z + 1)
	placing.isFine = ground ~= 0 and math.abs(ground - (z - 1)) < 1.5
	placing.x, placing.y, placing.z = x, y, (placing.isFine and ground or z - 1) + (kind.isTape and 0 or kind.height)
	placing.heading = (heading + placing.rotation) % 360
	setElementPosition(placing.object, placing.x, placing.y, placing.z)
	setElementRotation(placing.object, 0, 0, placing.heading)
end

local function findStreetSpot()
	local trailer = TruckOutside.getNear(80)
	if not trailer then
		return stopPlacing()
	end
	local state, officer = Truck.getState(trailer), isOfficer()
	if not state then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local doorX, doorY, doorZ = Truck.getDoor(trailer)
	if getDistanceBetweenPoints3D(x, y, z, doorX, doorY, doorZ) < (state.up and 1.7 or 1.4) then
		return { text = officer and "Go into the command truck" or "Knock on the door", action = function() ask("enter") end }
	elseif not officer then
		return
	end
	local rearX, rearY, rearZ = Truck.toWorld(trailer, unpack(Truck.REAR))
	if getDistanceBetweenPoints3D(x, y, z, rearX, rearY, rearZ) < 2 then
		if next(state.broken) then
			return { text = "Repair the antennas", action = function() ask("repair") end }
		elseif state.up and not placing then
			return { text = "Take barriers out of the drawer", action = function() choose(1) end }
		end
	end
	local barrier = not placing and findBarrier()
	if barrier then
		return { text = "Take it back", action = function() ask("takeBarrier", barrier) end }
	end
end

---- Drawing and keys

addEventHandler("onClientRender", root, function()
	local now = getTickCount()
	if now - lastCheck > PROMPT_INTERVAL then
		lastCheck = now
		spot = nil
		if getElementData(localPlayer, "loggedin") == 1 and not isBusy() then
			if Truck.isInside(localPlayer) then
				stopPlacing()
				spot = findRoomSpot()
			elseif getElementInterior(localPlayer) == 0 and getElementDimension(localPlayer) == 0 then
				spot = findStreetSpot()
			end
		elseif placing and (isPedDead(localPlayer) or getPedOccupiedVehicle(localPlayer)) then
			stopPlacing()
		end
	end
	if placing then
		movePlacing()
		TruckUI.drawPrompt("E", placing.isFine and "Put it here" or "Not here", 0)
		TruckUI.drawPrompt("1", "Cone   2  Barrier   3  Tape   Wheel: turn   Backspace: stop", 1)
	elseif spot then
		TruckUI.drawPrompt("E", spot.text, 0)
	end
	if knock then
		if now - knock.since > KNOCK_TIME then
			knock = nil
		else
			TruckUI.drawPrompt("H", knock.name .. " knocks on the door. Let them in", 2)
		end
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if not isDown or isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() then
		return
	elseif key == "h" and knock then
		cancelEvent()
		knock = nil
		return ask("letIn")
	elseif isBusy() then
		return
	elseif placing then
		if key == "e" then
			if placing.isFine then
				ask("barrier", placing.kind, placing.x, placing.y, placing.z, placing.heading)
			end
		elseif key == "1" or key == "2" or key == "3" then
			choose(tonumber(key))
		elseif key == "mouse_wheel_up" or key == "mouse_wheel_down" then
			placing.rotation = (placing.rotation + (key == "mouse_wheel_up" and 15 or -15)) % 360
		elseif key == "backspace" then
			stopPlacing()
		else
			return
		end
		cancelEvent()
	elseif key == "e" and spot then
		cancelEvent()
		spot.action()
		spot = nil
	end
end)

addEvent("truck:knock", true)
addEventHandler("truck:knock", resourceRoot, function(name)
	knock = { name = name, since = getTickCount() }
	playSoundFrontEnd(5)
end)
