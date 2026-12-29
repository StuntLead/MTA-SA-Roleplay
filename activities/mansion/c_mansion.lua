--[[
	What all parts of the mansion on the client need: the state of the smart home, if the player is near, sounds, and the
	bar while somebody forces a door.
]]

local NEAR = 330
local INTERVAL = 500

local state, open, alarm = Mansion.DEFAULTS, {}, false
local listeners = {}
local isNear = false
local forcing -- { startTick =, time = }

function Mansion.getState()
	return state
end

-- [door], gate and shelf: true if it is open
function Mansion.getOpen()
	return open
end

function Mansion.getAlarm()
	return alarm
end

function Mansion.isNear()
	return isNear
end

-- Calls the function when the smart home changes something, and when the player comes near or leaves
function Mansion.onChange(listener)
	table.insert(listeners, listener)
end

local function notify()
	for _, listener in ipairs(listeners) do
		listener()
	end
end

local function read()
	state = getElementData(resourceRoot, "mansion:state") or Mansion.DEFAULTS
	open = getElementData(resourceRoot, "mansion:open") or {}
	alarm = getElementData(resourceRoot, "mansion:alarm") or false
end

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if source == resourceRoot and (key == "mansion:state" or key == "mansion:open" or key == "mansion:alarm") then
		read()
		notify()
	end
end)

local function checkDistance()
	local x, y = getElementPosition(localPlayer)
	local isThere = Mansion.isInWorld(localPlayer) and getDistanceBetweenPoints2D(x, y, Mansion.CENTER[1], Mansion.CENTER[2]) < NEAR
	if isThere ~= isNear then
		isNear = isThere
		notify()
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	read()
	setTimer(checkDistance, INTERVAL, 0)
end)

function Mansion.send(event, ...)
	triggerServerEvent("mansion:" .. event, resourceRoot, ...)
end

function Mansion.playSound(name, x, y, z, distance, volume)
	local sound = playSound3D("mansion/sounds/" .. name .. ".wav", x, y, z)
	if sound then
		setSoundMaxDistance(sound, distance or 25)
		setSoundMinDistance(sound, (distance or 25) / 6)
		setSoundVolume(sound, volume or 0.8)
	end
	return sound
end

addEvent("mansion:sound", true)
addEventHandler("mansion:sound", resourceRoot, function(name, x, y, z, distance)
	Mansion.playSound(name, x, y, z, distance)
end)

---- Forcing a door

addEvent("mansion:forcing", true)
addEventHandler("mansion:forcing", resourceRoot, function(time)
	forcing = time and { startTick = getTickCount(), time = time } or nil
end)

addEventHandler("onClientRender", root, function()
	if not forcing then
		return
	end
	local progress = (getTickCount() - forcing.startTick) / forcing.time
	if progress > 1.2 then
		forcing = nil
		return
	end
	local width = SportUI.start()
	local x = width / 2 - 170
	SportUI.panel(x, 860, 340, 64)
	SportUI.text("Forcing the lock - don't move", x + 18, 870, 304, 24, SportUI.WHITE, 16)
	SportUI.box(x + 18, 902, 304, 8, SportUI.WHITE, 40)
	SportUI.box(x + 18, 902, 304 * math.min(progress, 1), 8, SportUI.CORAL)
end)
