--[[
	What all parts of the airport on the client need: its state, if the player is near, sounds, and placing things in the
	system of the airport.
]]

local NEAR, INTERVAL = 700, 500
local FOLDER = "mansion/sounds/" -- the same doors, bells and motors
local SOUNDS = { alarm = "beep", bell = "bell", door = "door", gate = "gate" }

local open, hangars, arrivals, isClosed = {}, {}, {}, false
local listeners = {}
local isNear = false

-- [door], gate, and hangar1 to hangar6: true if it is open
function VipAirport.getOpen()
	return open
end

-- [number] = { owner = character ID, ends }, or false if it is free
function VipAirport.getHangars()
	return hangars
end

function VipAirport.getArrivals()
	return arrivals
end

function VipAirport.isRunwayClosed()
	return isClosed
end

function VipAirport.isNearby()
	return isNear
end

-- Calls the function when something in the element data of the airport changes, and when the player comes near or leaves
function VipAirport.onChange(listener)
	table.insert(listeners, listener)
end

local function notify(key)
	for _, listener in ipairs(listeners) do
		listener(key)
	end
end

local function read()
	open = getElementData(resourceRoot, "airport:open") or {}
	hangars = getElementData(resourceRoot, "airport:hangars") or {}
	arrivals = getElementData(resourceRoot, "airport:arrivals") or {}
	isClosed = getElementData(resourceRoot, "airport:closed") or false
end

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if source == resourceRoot and key:sub(1, 8) == "airport:" then
		read()
		notify(key)
	end
end)

local function checkDistance()
	local x, y = getElementPosition(localPlayer)
	local u, v = VipAirport.toLocal(x, y)
	local isThere = VipAirport.isInWorld(localPlayer) and getDistanceBetweenPoints2D(u, v, 0, 0) < NEAR
	if isThere ~= isNear then
		isNear = isThere
		notify("near")
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	read()
	checkDistance()
	setTimer(checkDistance, INTERVAL, 0)
	local x, y = VipAirport.toWorld(-30, -90)
	createBlip(x, y, VipAirport.GROUND, 5, 2, 255, 255, 255, 255, 0, 400)
end)

function VipAirport.now()
	return getRealTime().timestamp
end

function VipAirport.getCharacter()
	return tonumber(getElementData(localPlayer, "dbid"))
end

-- Until when the player has paid, or false
function VipAirport.getMembership()
	local ends = getElementData(localPlayer, "airport:member")
	return ends and ends > VipAirport.now() and ends or false
end

function VipAirport.isOwnHangar(number)
	local rent = hangars[number]
	return rent and rent.owner == VipAirport.getCharacter() or false
end

function VipAirport.send(name, ...)
	triggerServerEvent("airport:" .. name, resourceRoot, ...)
end

function VipAirport.playSound(name, u, v, z, distance, volume)
	local x, y = VipAirport.toWorld(u, v)
	local sound = playSound3D(FOLDER .. (SOUNDS[name] or name) .. ".wav", x, y, z)
	if sound then
		setSoundMaxDistance(sound, distance)
		setSoundMinDistance(sound, distance / 6)
		setSoundVolume(sound, volume or 0.6)
	end
	return sound
end

addEvent("airport:sound", true)
addEventHandler("airport:sound", resourceRoot, function(name, u, v, z, distance)
	VipAirport.playSound(name, u, v, z, distance)
	if name == "alarm" then
		setTimer(VipAirport.playSound, 220, 2, name, u, v, z, distance)
	end
end)

-- 1 at night, 0 by day
VipAirport.getNight = MansionEffects.getNight
