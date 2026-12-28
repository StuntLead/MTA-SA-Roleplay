--[[
	The microphone in front of the station. Behind the desk E turns it on or off, but only for the LSPD.
	s_microphone.lua sends the words over the plaza.
]]

local KEY = "e"
local SOUND_DISTANCE = 45

local MICROPHONE = Station.MICROPHONE
local text -- what E does right now, nothing when there is nothing to do

local function canInteract()
	return getElementData(localPlayer, "loggedin") == 1 and not isPedDead(localPlayer) and not getPedOccupiedVehicle(localPlayer)
		and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive()
end

local function getText()
	if not Station.isBuilt() or not Station.isOutside(localPlayer) or not canInteract() then
		return nil
	end
	local speaker = getElementData(resourceRoot, "station:speaker")
	if speaker == localPlayer then
		return "Turn the microphone off"
	elseif Station.getDistance(localPlayer, MICROPHONE) > MICROPHONE.reach or isElement(speaker)
		or not exports.factions:isPlayerInFaction(localPlayer, Station.FACTION) then
		return nil
	end
	return "Speak to the plaza"
end

setTimer(function()
	text = getText()
end, 200, 0)

addEventHandler("onClientRender", root, function()
	if not text or isCursorShowing() then
		return
	end
	local screenWidth, screenHeight = guiGetScreenSize()
	local width = dxGetTextWidth(text, 1, "default-bold") + 42
	local left, top = math.floor((screenWidth - width) / 2), math.floor(screenHeight * 0.74)
	dxDrawRectangle(left, top, width, 26, tocolor(12, 24, 52, 215))
	dxDrawRectangle(left + 4, top + 4, 20, 18, tocolor(217, 178, 60, 240))
	dxDrawText(KEY:upper(), left + 4, top + 4, left + 24, top + 22, tocolor(12, 24, 52), 1, "default-bold", "center", "center")
	dxDrawText(text, left + 32, top, left + width, top + 26, tocolor(255, 255, 255), 1, "default-bold", "left", "center")
end)

bindKey(KEY, "down", function()
	if text and getText() then
		triggerServerEvent("station:microphone:use", resourceRoot)
	end
end)

addEvent("station:microphone:sound", true)
addEventHandler("station:microphone:sound", resourceRoot, function()
	for _, place in ipairs(Station.SPEAKERS) do
		local sound = playSound3D("station/microphone.wav", place[1], place[2], place[3])
		if sound then
			setSoundMaxDistance(sound, SOUND_DISTANCE)
			setSoundVolume(sound, 0.6)
		end
	end
end)
