local STEP = 500 -- milliseconds
local ITEM_STEPS = 4 -- how often to look if the pilot still has the item
local SIGNAL_TIME = 10000 -- without a place from the pilot
local HOME_TIME = 90000 -- the drone must be back by then
local WRECK_TIME = 60000
local MEMORY_TIME = 600000 -- how long the last 3 minutes of a drone that landed can still be watched and saved
local NEAR = 260 -- metres, who sees and hears it
local LAUNCH_WAIT = 3000
local UNFREEZE_DISTANCE = 100 -- farther away the game has to load the area around the pilot first
local SHOT_WAIT, SHOT_DISTANCE = 40, 220

-- What a bullet does to the 100 health points of a drone
local DAMAGE = {
	[22] = 34, [23] = 40, [24] = 50, [25] = 70, [26] = 60, [27] = 60, [28] = 20, [29] = 25, [30] = 35, [31] = 35,
	[32] = 20, [33] = 75, [34] = 100, [38] = 50,
}

--[[
	[element] = {
		status = "flying" (somebody controls it), "returning", "broken" or "landed",
		pilot, item = number of the item in the database, name,
		battery, savedBattery, health, light, x, y, z, heading, pitch,
		viewers = { [player] = true }, lastMove, since = ticks of the last change of the status,
		base = only for a drone on the roof of the command truck: { vehicle, place = { x, y, z }, battery, onEnd(battery, isBroken) }.
			It has no item, starts and lands there, and its range is measured from there.
	}
]]
local drones = {}
local flown = {} -- [player] = the element of their drone in the air
local lastLaunch, lastShot = {}, {} -- [player] = ticks
local stepNumber = 0

local function tell(player, message, isGood)
	outputChatBox(message, player, 255, isGood and 194 or 0, isGood and 14 or 0)
end

local function getDistance(player, drone, isFlat)
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, isFlat and drone.z or z, drone.x, drone.y, drone.z)
end

-- How far a place is from the pilot, or from the truck that the drone belongs to
local function getHomeDistance(drone, place)
	if drone.base then
		if not isElement(drone.base.vehicle) then
			return 0
		end
		return getDistance(drone.base.vehicle, place, true)
	end
	return getDistance(drone.pilot, place, true)
end

-- THE ITEM

local function getSlot(player, item)
	for slot, entry in ipairs(exports["item-system"]:getItems(player) or {}) do
		if tonumber(entry[3]) == item and tonumber(entry[1]) == Drones.ITEM then
			return slot
		end
	end
	return nil
end

local function saveBattery(drone)
	local battery = math.floor(drone.battery)
	local slot = not drone.base and isElement(drone.pilot) and battery ~= drone.savedBattery and getSlot(drone.pilot, drone.item)
	if slot then
		drone.savedBattery = battery
		exports["item-system"]:updateItemValue(drone.pilot, slot, battery)
	end
end

-- Drones charge in their case, as long as somebody carries it.
local function chargeAll()
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 and exports["item-system"]:hasItem(player, Drones.ITEM) then
			local used = flown[player] and drones[flown[player]].item
			for slot, entry in ipairs(exports["item-system"]:getItems(player) or {}) do
				local battery = tonumber(entry[2]) or 0
				if tonumber(entry[1]) == Drones.ITEM and tonumber(entry[3]) ~= used and battery < 100 then
					exports["item-system"]:updateItemValue(player, slot, math.min(100, math.floor(battery) + Drones.CHARGE))
				end
			end
		end
	end
end

-- WHO SEES IT

local function getViewers(drone, except)
	local list = {}
	for player in pairs(drone.viewers) do
		if isElement(player) and player ~= except then
			list[#list + 1] = player
		end
	end
	return list
end

local function send(drone, except, event, ...)
	local list = getViewers(drone, except)
	if #list > 0 then
		triggerClientEvent(list, event, resourceRoot, ...)
	end
end

local function show(element, drone, player)
	drone.viewers[player] = true
	triggerClientEvent(player, "drones:add", resourceRoot, element, drone.x, drone.y, drone.z, drone.heading, drone.pitch, drone.light)
end

local function findViewers(element, drone)
	for _, player in ipairs(getElementsByType("player")) do
		local isViewer = player == drone.pilot or Cams.isWatching(player, element)
			or getElementData(player, "loggedin") == 1 and getElementInterior(player) == 0 and getElementDimension(player) == 0 and getDistance(player, drone) < NEAR
		if isViewer and not drone.viewers[player] then
			show(element, drone, player)
		elseif not isViewer and drone.viewers[player] then
			drone.viewers[player] = nil
			triggerClientEvent(player, "drones:remove", resourceRoot, element)
		end
	end
end

-- THE END OF A FLIGHT

local function setStatus(drone, status)
	drone.status = status
	drone.since = getTickCount()
end

local function releaseControls(drone, message)
	return drone.status == "flying" and Watching.stop(drone.pilot, message, not drone.base and getDistance(drone.pilot, drone) < UNFREEZE_DISTANCE)
end

-- The drone is back in its case, and its camera can still be watched again for a while.
local function land(element, message)
	local drone = drones[element]
	if not drone or drone.status == "broken" or drone.status == "landed" then
		return
	end
	releaseControls(drone)
	saveBattery(drone)
	flown[drone.pilot] = nil
	send(drone, nil, "drones:remove", element)
	drone.viewers = {}
	setStatus(drone, "landed")
	Cams.refresh() -- it stops recording
	if drone.base then
		drone.base.onEnd(math.max(0, drone.battery), false)
	end
	if message and isElement(drone.pilot) then
		tell(drone.pilot, message, true)
	end
end

local function breakDrone(element)
	local drone = drones[element]
	releaseControls(drone)
	local slot = not drone.base and getSlot(drone.pilot, drone.item)
	if slot then
		exports["item-system"]:takeItemFromSlot(drone.pilot, slot)
	end
	flown[drone.pilot] = nil
	send(drone, nil, "drones:broken", element)
	setStatus(drone, "broken")
	Cams.refresh()
	if drone.base then
		drone.base.onEnd(0, true)
	end
	tell(drone.pilot, "Your drone was shot down.")
	exports.logs:dbLog(drone.pilot, 4, drone.pilot, "DRONE WAS SHOT DOWN")
end

local function forget(element)
	send(drones[element], nil, "drones:remove", element)
	drones[element] = nil
	if isElement(element) then
		destroyElement(element)
	end
end

-- FLYING

-- Gives the controls to the pilot. Returns why it isn't possible, or nil.
local function takeControls(element, isNew)
	local drone = drones[element]
	local player = drone.pilot
	local problem = Watching.getProblem(player, "the drone")
	if problem then
		return problem
	end
	setStatus(drone, "flying")
	if not drone.base then
		setPedWeaponSlot(player, 0)
		setPedAnimation(player, "CAMERA", "camstnd_idleloop", -1, true, false, false) -- both hands in front of the chest
	end
	-- Somebody in the command truck only sees the street when they are moved there.
	local interior, dimension = getElementInterior(drone.base and drone.base.vehicle or player), getElementDimension(drone.base and drone.base.vehicle or player)
	-- However it ends, the drone comes back by itself.
	Watching.start(player, interior, dimension, function()
		if drone.status == "flying" then
			setStatus(drone, "returning")
		end
		if not drone.base then
			setPedAnimation(player)
		end
		triggerClientEvent(player, "drones:release", resourceRoot)
	end)
	local home = drone.base and { vehicle = drone.base.vehicle, place = drone.base.place } or nil
	triggerClientEvent(player, "drones:control", resourceRoot, element, isNew, math.floor(drone.battery), drone.name, home)
end

local function getLaunchProblem(player)
	if not Cctv.canWatch(player) then
		return "Only on-duty LSPD members can use the police drone."
	elseif isPedDead(player) or getPedOccupiedVehicle(player) then
		return "You must be on foot to use the drone."
	elseif getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return "The drone can only fly outside."
	elseif tonumber(getElementData(player, "restrain")) == 1 then
		return "You can't do that with handcuffs on."
	end
end

-- item-system tells when somebody uses the item.
addEvent("drone:use", false)
addEventHandler("drone:use", root, function(item, value)
	local player = source
	item = tonumber(item)
	local problem = getLaunchProblem(player)
	if problem then
		return tell(player, problem)
	end

	local element = flown[player]
	if element then
		if drones[element].item ~= item then
			return tell(player, "Your other drone is still in the air.")
		elseif drones[element].status == "returning" then
			if drones[element].battery <= Drones.RETURN_BATTERY then
				return tell(player, "The battery is almost empty, so the drone comes back.")
			end
			problem = takeControls(element, false)
			return problem and tell(player, problem)
		end
		return
	end

	local battery = math.max(0, math.min(100, tonumber(value) or 0))
	if battery <= Drones.RETURN_BATTERY then
		return tell(player, "The battery of the drone is almost empty (" .. math.floor(battery) .. "%). It charges in its case, " .. Drones.CHARGE .. "% per minute.")
	elseif getTickCount() - (lastLaunch[player] or -LAUNCH_WAIT) < LAUNCH_WAIT then
		return
	end

	local x, y, z = getElementPosition(player)
	local _, _, heading = getElementRotation(player)
	element = createElement("drone")
	setElementPosition(element, x, y, z)
	drones[element] = {
		pilot = player, item = item, name = getPlayerName(player):gsub("_", " "),
		battery = battery, savedBattery = math.floor(battery), health = 100, light = false,
		x = x, y = y, z = z + 1.2, heading = heading, pitch = 0,
		viewers = {}, lastMove = getTickCount(), status = "returning", since = getTickCount(),
	}
	flown[player] = element
	problem = takeControls(element, true)
	if problem then
		flown[player] = nil
		forget(element)
		return tell(player, problem)
	end
	lastLaunch[player] = getTickCount()
	findViewers(element, drones[element])
	Cams.refresh()
	triggerEvent("sendAme", player, "takes a small drone out of its case and lets it fly.")
	exports.logs:dbLog(player, 4, player, "DRONE LAUNCHED")
end)

---- The drone on the roof of the command truck, see truck/s_truck_wall.lua

-- base: see the list at the top. Returns the element of the drone, or nothing and why it isn't possible.
function Drones.launchFromRoof(player, base)
	if not Cctv.canWatch(player) then
		return nil, "Only on-duty LSPD members can use the police drone."
	elseif flown[player] then
		return nil, "Your other drone is still in the air."
	elseif base.battery <= Drones.RETURN_BATTERY then
		return nil, "The battery of the drone is almost empty (" .. math.floor(base.battery) .. "%). It charges on the roof."
	end
	local x, y, z = Truck.toWorld(base.vehicle, unpack(base.place))
	local _, _, heading = getElementRotation(base.vehicle)
	local element = createElement("drone")
	setElementPosition(element, x, y, z)
	drones[element] = {
		pilot = player, base = base, name = "Command truck",
		battery = base.battery, savedBattery = math.floor(base.battery), health = 100, light = false,
		x = x, y = y, z = z + 0.4, heading = heading, pitch = 0,
		viewers = {}, lastMove = getTickCount(), status = "returning", since = getTickCount(),
	}
	flown[player] = element
	local problem = takeControls(element, true)
	if problem then
		flown[player] = nil
		forget(element)
		return nil, problem
	end
	findViewers(element, drones[element])
	Cams.refresh()
	return element
end

-- The controls again, while it flies home. Returns why it isn't possible, or nil.
function Drones.takeBack(player)
	local drone = flown[player] and drones[flown[player]]
	if not drone or drone.status ~= "returning" then
		return
	elseif drone.battery <= Drones.RETURN_BATTERY then
		return "The battery is almost empty, so the drone comes back."
	end
	return takeControls(flown[player], false)
end

function Drones.getPilot(element)
	return drones[element] and drones[element].pilot
end

-- Lands at once
function Drones.callHome(element, message)
	land(element, message)
end

local function isNumber(value)
	return type(value) == "number" and math.abs(value) < 100000 -- false for NaN as well
end

addEvent("drones:move", true)
addEventHandler("drones:move", resourceRoot, function(x, y, z, heading, pitch)
	local player = client
	local element = player and flown[player]
	local drone = element and drones[element]
	if not drone or not (isNumber(x) and isNumber(y) and isNumber(z) and isNumber(heading) and isNumber(pitch)) then
		return
	end
	local now = getTickCount()
	local seconds = math.min(5, (now - drone.lastMove) / 1000)
	if getDistanceBetweenPoints3D(x, y, z, drone.x, drone.y, drone.z) > Drones.FASTEST * 1.6 * seconds + 8 then
		return -- nothing flies that fast
	elseif drone.status == "flying" and getHomeDistance(drone, { x = x, y = y, z = z }) > Drones.RANGE + 40 then
		return
	end
	drone.x, drone.y, drone.z, drone.heading, drone.pitch, drone.lastMove = x, y, z, heading % 360, math.max(-90, math.min(90, pitch)), now
	send(drone, player, "drones:move", element, x, y, z, drone.heading, drone.pitch)
end)

addEvent("drones:light", true)
addEventHandler("drones:light", resourceRoot, function(isOn)
	local element = client and flown[client]
	local drone = element and drones[element]
	if drone and drone.status == "flying" then
		drone.light = isOn == true
		send(drone, nil, "drones:light", element, drone.light)
	end
end)

-- The pilot lets go of the controls
addEvent("drones:home", true)
addEventHandler("drones:home", resourceRoot, function()
	local element = client and flown[client]
	if element then
		releaseControls(drones[element], drones[element].base and "The drone flies back to the roof. You can take the controls again."
			or "The drone flies back to you. Use it again to take the controls.")
	end
end)

-- The drone reached its pilot
addEvent("drones:arrived", true)
addEventHandler("drones:arrived", resourceRoot, function()
	local element = client and flown[client]
	if element and drones[element].status == "returning" and getHomeDistance(drones[element], drones[element]) < 12 then
		if drones[element].base then
			return land(element, "The drone landed on the roof and charges now. Battery: " .. math.floor(drones[element].battery) .. "%.")
		end
		triggerEvent("sendAme", client, "catches the drone and puts it back in its case.")
		land(element, "The drone is back in its case. Battery: " .. math.floor(drones[element].battery) .. "%.")
	end
end)

addEvent("drones:hit", true)
addEventHandler("drones:hit", resourceRoot, function(element)
	local player = client
	local drone = player and isElement(element) and drones[element]
	if not drone or drone.status ~= "flying" and drone.status ~= "returning" then
		return
	end
	local now = getTickCount()
	local damage = DAMAGE[getPedWeapon(player)]
	if not damage or isPedDead(player) or now - (lastShot[player] or -SHOT_WAIT) < SHOT_WAIT or getDistance(player, drone) > SHOT_DISTANCE then
		return
	elseif getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 then
		return
	elseif getPedWeapon(player) == 24 and getElementData(player, "deaglemode") ~= 1 then
		return -- the taser or the radar gun
	end
	lastShot[player] = now
	drone.health = drone.health - damage
	if drone.health <= 0 then
		exports.logs:dbLog(player, 4, { player, drone.pilot }, "SHOT DOWN THE DRONE OF " .. drone.name)
		breakDrone(element)
	else
		send(drone, nil, "drones:damaged", element)
		if drone.status == "flying" then
			tell(drone.pilot, "Somebody shoots at your drone!")
		end
	end
end)

-- Returns a message if the flight has to end now, with nothing to say as an empty text
local function getEnd(drone)
	local player, now, base = drone.pilot, getTickCount(), drone.base
	if not isElement(player) or base and not isElement(base.vehicle) then
		return ""
	elseif isPedDead(player) then
		return ""
	elseif not Cctv.canWatch(player) then
		return "The drone landed, because you are no longer on duty."
	elseif not base and (getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0) then
		return "The drone lost your signal and landed. It is back in its case."
	elseif now - drone.lastMove > SIGNAL_TIME or drone.status == "returning" and now - drone.since > HOME_TIME then
		return base and "The drone is back on the roof." or "The drone is back in its case."
	elseif drone.battery <= 0 then
		return base and "The battery of the drone is empty. It is back on the roof." or "The battery of the drone is empty. It is back in its case."
	elseif not base and stepNumber % ITEM_STEPS == 0 and not getSlot(player, drone.item) then
		return "You don't have the drone anymore."
	end
end

local function stepFlight(element, drone)
	drone.battery = drone.battery - STEP / 1000 * 100 / Drones.FLIGHT_TIME * (drone.light and Drones.LIGHT_USE or 1)
	local message = getEnd(drone)
	if message then
		return land(element, message ~= "" and message or nil)
	end
	if drone.status == "flying" and drone.battery <= Drones.RETURN_BATTERY then
		releaseControls(drone, "The battery of the drone is almost empty, so it flies back" .. (drone.base and "." or " to you."))
	end
	if not drone.base and math.floor(drone.battery) <= drone.savedBattery - 10 then
		saveBattery(drone)
	end
	setElementPosition(element, drone.x, drone.y, drone.z)
	findViewers(element, drone)
end

local function step()
	stepNumber = stepNumber + 1
	local now, list = getTickCount(), {}
	for element in pairs(drones) do
		list[#list + 1] = element
	end
	for _, element in ipairs(list) do
		local drone = drones[element]
		if drone.status == "flying" or drone.status == "returning" then
			stepFlight(element, drone)
		elseif now - drone.since > (drone.status == "broken" and WRECK_TIME or MEMORY_TIME) then
			forget(element)
		end
	end
end

-- FOR THE CAMERAS OF THE LSPD

function Drones.exists(element)
	return drones[element] ~= nil
end

function Drones.isFlying(element)
	local drone = drones[element]
	return drone ~= nil and (drone.status == "flying" or drone.status == "returning")
end

-- All of them, also those that landed a moment ago
function Drones.getAll()
	local list = {}
	for element, drone in pairs(drones) do
		if drone.status ~= "broken" then
			list[#list + 1] = element
		end
	end
	return list
end

function Drones.getName(element)
	return drones[element] and drones[element].name or "Unknown"
end

function Drones.getStatus(element)
	local status = drones[element] and drones[element].status
	return status == "flying" and "Flying" or status == "returning" and "Flying home" or status == "landed" and "Landed" or "Broken"
end

function Drones.getPlace(element)
	local drone = drones[element]
	return drone.x, drone.y, drone.z, drone.heading, drone.pitch
end

-- LOSING ACCESS AND CLEANING UP

-- Somebody attacks the pilot, who has to look around then
addEventHandler("onPlayerDamage", root, function()
	local element = flown[source]
	if element then
		releaseControls(drones[element], "You were hurt, so you let go of the controls. The drone flies back to you.")
	end
end)

addEventHandler("onElementDataChange", root, function(key)
	if (key == "duty" or key == "faction" or key == "loggedin") and flown[source] and not Cctv.canWatch(source) then
		land(flown[source], getElementData(source, "loggedin") == 1 and "The drone landed, because you are no longer on duty." or nil)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	local element = flown[source]
	if element then
		drones[element].savedBattery = math.floor(drones[element].battery) -- their items are gone already
		drones[element].status = "returning"
		land(element)
	end
	for _, drone in pairs(drones) do
		drone.viewers[source] = nil
	end
	flown[source], lastLaunch[source], lastShot[source] = nil, nil, nil
end)

addEventHandler("onResourceStart", resourceRoot, function()
	setTimer(step, STEP, 0)
	setTimer(chargeAll, 60000, 0)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, drone in pairs(drones) do
		if drone.status == "flying" or drone.status == "returning" then
			saveBattery(drone)
		end
	end
end)
